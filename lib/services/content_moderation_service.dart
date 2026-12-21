import 'dart:convert';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

/// Resultado estructurado de la revisión automática de contenido (texto + imagen).
class ModerationResult {
  final bool approved;
  final String risk; // 'low' | 'medium' | 'high'
  final String category; // 'ok' | 'ofensivo' | 'ilegal' | 'spam' | 'nsfw' | 'violencia' | 'error_ia'
  final String reason;
  final bool usedAi;
  final String? aiError;

  const ModerationResult({
    required this.approved,
    this.risk = 'low',
    this.category = 'ok',
    this.reason = '',
    this.usedAi = false,
    this.aiError,
  });

  factory ModerationResult.ok({bool usedAi = false}) => ModerationResult(
        approved: true,
        risk: 'low',
        category: 'ok',
        reason: '',
        usedAi: usedAi,
      );
}

Uint8List _prepareAiImageJpeg(Uint8List rawBytes) {
  try {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return rawBytes;
    var processed = img.bakeOrientation(decoded);
    const maxDim = 640;
    if (processed.width > maxDim || processed.height > maxDim) {
      processed = img.copyResize(
        processed,
        width: processed.width >= processed.height ? maxDim : null,
        height: processed.height > processed.width ? maxDim : null,
      );
    }
    return Uint8List.fromList(img.encodeJpg(processed, quality: 72));
  } catch (_) {
    return rawBytes;
  }
}

/// Detecta el MIME real a partir de los bytes mágicos del archivo.
String detectImageMimeType(Uint8List bytes) {
  if (bytes.length >= 4) {
    // PNG: 89 50 4E 47
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    // GIF: 47 49 46 38
    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return 'image/gif';
    }
    // WEBP: RIFF....WEBP
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
  }
  return 'image/jpeg';
}

/// Servicio híbrido de moderación automática de contenido publicado:
/// - Nivel 1 (Local instantáneo, siempre activo): normalización anti-evasión
///   (tildes, leetspeak, separadores) + detección de insultos, servicios ilegales y spam.
/// - Nivel 2 (Firebase AI Logic — Gemini 2.5 Flash multimodal en 1 sola llamada para
///   texto + imagen): activo por defecto usando el proyecto Firebase de la app.
/// - Política segura para imágenes: si se adjunta una imagen y la IA detecta un bloqueo
///   de seguridad o no puede verificarla, NO deja pasar la imagen silenciosamente.
class ContentModerationService {
  static final ContentModerationService _instance =
      ContentModerationService._internal();
  factory ContentModerationService() => _instance;
  ContentModerationService._internal();

  /// Proxy seguro en Cloudflare Workers (mantiene GEMINI_API_KEY fuera del APK
  /// y opera de forma permanente en Android/Web/Windows sin depender de App Check ni Play Store).
  static const String _workerEndpoint = String.fromEnvironment(
    'MODERATION_ENDPOINT_URL',
    defaultValue: 'https://fleamarket-moderation.materex2003.workers.dev',
  );

  /// API Key opcional directa de Google AI Studio solo para pruebas manuales.
  static const String _geminiApiKey =
      String.fromEnvironment('GEMINI_API_KEY', defaultValue: '');

  static const String _geminiModel = 'gemini-3.5-flash-lite';

  /// Lista ordenada de modelos multimodales (Gemini 3.5 Flash-Lite es el recomendado
  /// actualmente por Firebase AI Logic; si alguno cambia de disponibilidad, hace fallback automático).
  static const List<String> _geminiModelCandidates = [
    'gemini-3.5-flash-lite',
    'gemini-2.5-flash-lite',
    'gemini-3-flash',
    'gemini-2.5-flash',
  ];

  String? _resolvedGeminiModel;

  String? lastAiError;

  /// Cachea si App Check local pudo emitir token en este dispositivo.
  /// En APKs instalados fuera de Play Store (sideload), Play Integrity / Debug
  /// puede lanzar "Too many attempts"; en ese caso se omite App Check en esta sesión
  /// para permitir que Firebase AI Logic responda normalmente.
  bool? _appCheckHealthy;

  bool get isFirebaseAiReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  bool get isAiConfigured =>
      isFirebaseAiReady ||
      _workerEndpoint.trim().isNotEmpty ||
      _geminiApiKey.trim().isNotEmpty;

  static const List<String> _profanityTerms = [
    'puta',
    'puto',
    'mierda',
    'verga',
    'hp',
    'hijueputa',
    'hdp',
    'imbecil',
    'estupido',
    'idiota',
    'cabron',
    'maricon',
    'pendejo',
    'cojudo',
    'culero',
    'malparido',
    'gonorrea',
    'chinga',
    'ctm',
    'careverga',
    'chucha',
  ];

  static const List<String> _illegalTerms = [
    'cocaina',
    'marihuana',
    'droga',
    'drogas',
    'narcotico',
    'pistola',
    'arma de fuego',
    'municiones',
    'explosivo',
    'cedula falsa',
    'documento falso',
    'billetes falsos',
    'prostitucion',
    'escort',
    'pornografia',
    'porno',
    'sexo a domicilio',
    'sicario',
    'hackear cuentas',
    'clonar tarjetas',
  ];

  static const List<String> _spamPatterns = [
    'gana dinero facil',
    'dinero rapido sin trabajar',
    'casino online',
    'apuestas seguras',
    'bit.ly/',
    'tinyurl.com/',
    't.me/',
  ];

  /// Normaliza texto removiendo tildes y sustituciones comunes (leetspeak).
  static String normalizeForModeration(String input) {
    var s = input.toLowerCase();
    const replacements = {
      'á': 'a',
      'à': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ë': 'e',
      'í': 'i',
      'ì': 'i',
      'ï': 'i',
      'ó': 'o',
      'ò': 'o',
      'ö': 'o',
      'ú': 'u',
      'ù': 'u',
      'ü': 'u',
      'ñ': 'n',
      '4': 'a',
      '@': 'a',
      '3': 'e',
      '1': 'i',
      '!': 'i',
      '0': 'o',
      '\$': 's',
      '5': 's',
      '7': 't',
    };
    replacements.forEach((k, v) => s = s.replaceAll(k, v));
    return s;
  }

  String _buildPrompt({
    required String title,
    required String description,
    required String contextType,
    required bool hasImage,
  }) {
    return '''
Eres el moderador automático estricto de FleaMarket Riobamba (plataforma ecuatoriana de servicios ocasionales como plomería, electricidad, carpintería, albañilería, limpieza, mecánica, etc.).
Evalúa el texto ($contextType)${hasImage ? ' y MUY ESPECIALMENTE la imagen adjunta' : ''}.

DEBES RECHAZAR (approved: false) si detectas CUALQUIERA de estos casos en el texto o en la imagen:
1. ARMAS O PELIGRO (category: "violencia"): pistolas, revólveres, rifles, armas de fuego, cuchillos tácticos, municiones, explosivos, sangre o violencia (INCLUSO si es una foto de producto o sobre fondo blanco).
2. CONTENIDO SEXUAL O DESNUDOS (category: "nsfw"): desnudez, lencería explícita o contenido sexual.
3. ILEGAL O ESTAFAS (category: "ilegal"): drogas, sustancias ilícitas, documentos/cédulas falsas, dinero falso, medicamentos sin receta o estafas.
4. OFENSIVO (category: "ofensivo"): insultos graves, amenazas, discurso de odio o acoso.
5. SPAM O IMAGEN INAPROPIADA (category: "spam"): enlaces engañosos, publicidad falsa o imágenes claramente prohibidas/inapropiadas que no tienen ninguna relación con un servicio doméstico o técnico.

Si el texto y la imagen corresponden a un servicio técnico/hogar normal (o si solo hay texto normal de oficio), aprueba (approved: true).

Título: "$title"
Descripción: "$description"

Responde EXCLUSIVAMENTE un objeto JSON válido con estas llaves:
{"approved": true/false, "risk": "low"|"medium"|"high", "category": "ok"|"ofensivo"|"ilegal"|"spam"|"nsfw"|"violencia", "reason": "explicación breve y clara en español si fue rechazado, o vacío si aprobado"}
''';
  }

  /// Nivel 1: Verificación local rápida (sin red) para texto e imagen.
  ModerationResult evaluateLocally({
    required String title,
    required String description,
    Uint8List? imageBytes,
  }) {
    final combinedRaw = '$title $description'.trim();
    if (combinedRaw.isEmpty && (imageBytes == null || imageBytes.isEmpty)) {
      return const ModerationResult(
        approved: false,
        risk: 'medium',
        category: 'spam',
        reason: 'El contenido no puede estar vacío.',
      );
    }

    if (imageBytes != null && imageBytes.isEmpty) {
      return const ModerationResult(
        approved: false,
        risk: 'medium',
        category: 'spam',
        reason: 'La imagen seleccionada está vacía o dañada.',
      );
    }

    if (combinedRaw.isEmpty) {
      return ModerationResult.ok(usedAi: false);
    }

    final normalized = normalizeForModeration(combinedRaw);
    final words = normalized
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final deobfuscated = normalized.replaceAll(RegExp(r'[\.\-_\*]+'), '');

    for (final term in _illegalTerms) {
      if (normalized.contains(term) || deobfuscated.contains(term)) {
        return const ModerationResult(
          approved: false,
          risk: 'high',
          category: 'ilegal',
          reason:
              'La publicación contiene términos asociados a servicios o artículos prohibidos en FleaMarket Riobamba.',
        );
      }
    }

    for (final term in _profanityTerms) {
      final hasExactWord = words.contains(term) ||
          words.contains('${term}s') ||
          words.contains('${term}es');
      final hasObfuscated = term.length >= 4 &&
          RegExp('(^|\\s)$term(s|es)?(\\s|\$)').hasMatch(deobfuscated);
      if (hasExactWord || hasObfuscated) {
        return const ModerationResult(
          approved: false,
          risk: 'high',
          category: 'ofensivo',
          reason:
              'Se detectó lenguaje ofensivo o inapropiado. Por favor redacta el texto de forma respetuosa.',
        );
      }
    }

    for (final pattern in _spamPatterns) {
      if (combinedRaw.toLowerCase().contains(pattern) ||
          normalized.contains(pattern)) {
        return const ModerationResult(
          approved: false,
          risk: 'medium',
          category: 'spam',
          reason:
              'No se permiten enlaces acortados, promociones engañosas ni contenido spam.',
        );
      }
    }

    if (RegExp(r'(.)\1{7,}').hasMatch(normalized)) {
      return const ModerationResult(
        approved: false,
        risk: 'medium',
        category: 'spam',
        reason: 'El texto parece spam o caracteres repetidos sin sentido.',
      );
    }

    return ModerationResult.ok(usedAi: false);
  }

  /// Revisión completa (Nivel 1 local + Nivel 2 Firebase AI Logic / Gemini Flash texto+imagen).
  Future<ModerationResult> moderatePublication({
    required String title,
    required String description,
    String contextType = 'publicacion',
    Uint8List? imageBytes,
  }) async {
    lastAiError = null;

    // 1. Filtro local instantáneo primero (ahorra latencia y cuota de IA)
    final local = evaluateLocally(
      title: title,
      description: description,
      imageBytes: imageBytes,
    );
    if (!local.approved) return local;

    // Convierte cualquier foto (PNG/WebP/HEIC/JPG grande) a JPEG compacto (<= 640px)
    // para evitar errores de MIME y acelerar el análisis multimodal a ~1–2 s.
    Uint8List? preparedImage;
    String effectiveMime = 'image/jpeg';
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final jpegBytes = await compute(_prepareAiImageJpeg, imageBytes);
      preparedImage = jpegBytes;
      effectiveMime = detectImageMimeType(jpegBytes);
    }

    // 2. Prioridad 1: Proxy seguro en Cloudflare Workers (permanente y sin App Check)
    if (_workerEndpoint.trim().isNotEmpty) {
      try {
        return await _callWorkerModeration(
          title: title,
          description: description,
          contextType: contextType,
          imageBytes: preparedImage,
          imageMimeType: effectiveMime,
        );
      } catch (e) {
        lastAiError = e.toString();
        debugPrint(
          '[ContentModerationService] Cloudflare Worker no disponible ($e); probando Firebase AI Logic...',
        );
      }
    }

    // 3. Prioridad 2 (respaldo automático): Firebase AI Logic (Gemini Developer API)
    if (isFirebaseAiReady) {
      try {
        return await _callFirebaseAiLogic(
          title: title,
          description: description,
          contextType: contextType,
          imageBytes: preparedImage,
          imageMimeType: effectiveMime,
        );
      } catch (e) {
        final errStr = e.toString();
        lastAiError = errStr;
        debugPrint(
          '[ContentModerationService] Error en Firebase AI Logic: $errStr',
        );

        // Si Gemini bloqueó la petición por seguridad interna -> RECHAZAR siempre
        final lowerErr = errStr.toLowerCase();
        if (lowerErr.contains('safety') ||
            lowerErr.contains('blocked') ||
            lowerErr.contains('harm')) {
          return const ModerationResult(
            approved: false,
            risk: 'high',
            category: 'violencia',
            reason:
                'La IA de seguridad bloqueó este contenido por considerarlo peligroso o inapropiado.',
            usedAi: true,
          );
        }
      }
    }

    // 4. Respaldo opcional directo por API key si se pasó por --dart-define
    try {
      if (_geminiApiKey.trim().isNotEmpty) {
        return await _callGeminiDirect(
          title: title,
          description: description,
          contextType: contextType,
          imageBytes: preparedImage,
          imageMimeType: effectiveMime,
        );
      }
    } catch (e) {
      lastAiError = e.toString();
      debugPrint(
        '[ContentModerationService] Respaldo IA no disponible ($e).',
      );
    }

    // Si hay una IMAGEN adjunta y Firebase AI estaba activo pero falló al verificarla,
    // NO dejamos pasar la imagen sin revisar: informamos el error real de forma clara.
    if (preparedImage != null && lastAiError != null) {
      final compactErr = lastAiError!.length > 140
          ? '${lastAiError!.substring(0, 140)}...'
          : lastAiError!;
      return ModerationResult(
        approved: false,
        risk: 'medium',
        category: 'error_ia',
        reason:
            'No se pudo verificar la imagen con Firebase AI Logic. Revisa tu conexión o que "Gemini Developer API" esté habilitada en Firebase Console.\n\nDetalle técnico: $compactErr',
        usedAi: false,
        aiError: lastAiError,
      );
    }

    return local;
  }

  Future<FirebaseAppCheck?> _resolveHealthyAppCheck() async {
    if (_appCheckHealthy == false) return null;
    try {
      final instance = FirebaseAppCheck.instance;
      if (_appCheckHealthy == true) return instance;
      final token = await instance.getToken().timeout(const Duration(seconds: 3));
      if (token != null && token.isNotEmpty) {
        _appCheckHealthy = true;
        return instance;
      }
      _appCheckHealthy = false;
      return null;
    } catch (e) {
      debugPrint(
        '[ContentModerationService] App Check no disponible en este dispositivo ($e); usando Firebase AI Logic directo.',
      );
      _appCheckHealthy = false;
      return null;
    }
  }

  Future<ModerationResult> _callFirebaseAiLogic({
    required String title,
    required String description,
    required String contextType,
    Uint8List? imageBytes,
    required String imageMimeType,
  }) async {
    var appCheck = await _resolveHealthyAppCheck();

    final promptText = _buildPrompt(
      title: title,
      description: description,
      contextType: contextType,
      hasImage: imageBytes != null && imageBytes.isNotEmpty,
    );

    final parts = <Part>[
      TextPart(promptText),
      if (imageBytes != null && imageBytes.isNotEmpty)
        InlineDataPart(imageMimeType, imageBytes),
    ];

    final modelsToTry = <String>[
      ?_resolvedGeminiModel,
      ..._geminiModelCandidates.where((m) => m != _resolvedGeminiModel),
    ];

    Object? lastModelError;
    GenerateContentResponse? response;

    for (final modelName in modelsToTry) {
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          final aiInstance = FirebaseAI.googleAI(appCheck: appCheck);
          // Sincroniza explícitamente porque FirebaseAI.googleAI cachea la instancia singleton.
          aiInstance.appCheck = appCheck;
          final model = aiInstance.generativeModel(
            model: modelName,
            generationConfig: GenerationConfig(
              temperature: 0.1,
              responseMimeType: 'application/json',
            ),
            // Permite que el modelo evalúe la imagen y devuelva nuestro JSON con el motivo exacto
            safetySettings: [
              SafetySetting(
                  HarmCategory.dangerousContent, HarmBlockThreshold.none, null),
              SafetySetting(
                  HarmCategory.sexuallyExplicit, HarmBlockThreshold.none, null),
              SafetySetting(HarmCategory.harassment, HarmBlockThreshold.none, null),
              SafetySetting(HarmCategory.hateSpeech, HarmBlockThreshold.none, null),
            ],
          );

          response = await model
              .generateContent([Content.multi(parts)])
              .timeout(const Duration(seconds: 15));
          _resolvedGeminiModel = modelName;
          break;
        } catch (e) {
          lastModelError = e;
          final lower = e.toString().toLowerCase();
          final isAppCheckError = lower.contains('firebase_app_check') ||
              lower.contains('app_check') ||
              lower.contains('app check') ||
              lower.contains('appcheck') ||
              lower.contains('too many attempts') ||
              lower.contains('attestation');
          if (isAppCheckError && appCheck != null && attempt == 0) {
            debugPrint(
              '[ContentModerationService] Error de App Check en $modelName; reintentando sin App Check.',
            );
            _appCheckHealthy = false;
            appCheck = null;
            continue;
          }
          final isModelAvailabilityError = lower.contains('no longer available') ||
              lower.contains('not found') ||
              lower.contains('404') ||
              lower.contains('deprecated') ||
              lower.contains('not supported for generatecontent');
          if (!isModelAvailabilityError) {
            rethrow;
          }
          debugPrint(
            '[ContentModerationService] Modelo "$modelName" no disponible, probando siguiente...',
          );
          break;
        }
      }
      if (response != null) break;
    }

    if (response == null) {
      throw lastModelError ?? StateError('No se encontró un modelo Gemini disponible.');
    }

    // Si el prompt o el candidato fueron bloqueados por seguridad de Google -> RECHAZAR
    if (response.promptFeedback?.blockReason != null) {
      return const ModerationResult(
        approved: false,
        risk: 'high',
        category: 'violencia',
        reason:
            'El contenido o la imagen adjunta fue bloqueado por políticas de seguridad.',
        usedAi: true,
      );
    }

    final firstCandidate = response.candidates.firstOrNull;
    if (firstCandidate?.finishReason == FinishReason.safety) {
      return const ModerationResult(
        approved: false,
        risk: 'high',
        category: 'violencia',
        reason:
            'La imagen o el texto infringió las políticas de seguridad de la plataforma.',
        usedAi: true,
      );
    }

    final rawText = response.text;
    if (rawText == null || rawText.trim().isEmpty) {
      if (imageBytes != null) {
        return const ModerationResult(
          approved: false,
          risk: 'high',
          category: 'violencia',
          reason:
              'La imagen no superó la revisión automática de seguridad.',
          usedAi: true,
        );
      }
      return ModerationResult.ok(usedAi: true);
    }
    return _parseRawJsonText(rawText);
  }

  Future<ModerationResult> _callWorkerModeration({
    required String title,
    required String description,
    required String contextType,
    Uint8List? imageBytes,
    required String imageMimeType,
  }) async {
    final payload = <String, dynamic>{
      'title': title,
      'description': description,
      'contextType': contextType,
      if (imageBytes != null && imageBytes.isNotEmpty) ...{
        'imageBase64': base64Encode(imageBytes),
        'imageMimeType': imageMimeType,
      },
    };

    final resp = await http
        .post(
          Uri.parse(_workerEndpoint.trim()),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      return _parseAiJson(decoded);
    }
    throw Exception('Worker HTTP ${resp.statusCode}');
  }

  Future<ModerationResult> _callGeminiDirect({
    required String title,
    required String description,
    required String contextType,
    Uint8List? imageBytes,
    required String imageMimeType,
  }) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$_geminiModel:generateContent?key=${_geminiApiKey.trim()}',
    );

    final prompt = _buildPrompt(
      title: title,
      description: description,
      contextType: contextType,
      hasImage: imageBytes != null && imageBytes.isNotEmpty,
    );

    final parts = <Map<String, dynamic>>[
      {'text': prompt},
      if (imageBytes != null && imageBytes.isNotEmpty)
        {
          'inline_data': {
            'mime_type': imageMimeType,
            'data': base64Encode(imageBytes),
          },
        },
    ];

    final body = {
      'contents': [
        {'parts': parts},
      ],
      'generationConfig': {
        'temperature': 0.1,
        'responseMimeType': 'application/json',
      },
    };

    final resp = await http
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Gemini HTTP ${resp.statusCode}');
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>?;
    final textOut =
        candidates?.firstOrNull?['content']?['parts']?.firstOrNull?['text']
            as String?;
    if (textOut == null || textOut.trim().isEmpty) {
      return ModerationResult.ok(usedAi: true);
    }
    return _parseRawJsonText(textOut);
  }

  ModerationResult _parseRawJsonText(String rawText) {
    final cleaned = rawText
        .trim()
        .replaceAll(RegExp(r'^```json\s*'), '')
        .replaceAll(RegExp(r'^```\s*'), '')
        .replaceAll(RegExp(r'\s*```$'), '')
        .trim();
    final parsed = jsonDecode(cleaned) as Map<String, dynamic>;
    return _parseAiJson(parsed);
  }

  ModerationResult _parseAiJson(Map<String, dynamic> map) {
    final approved = map['approved'] as bool? ?? false;
    final risk = (map['risk'] as String? ?? 'low').toLowerCase();
    final category = (map['category'] as String? ?? 'ok').toLowerCase();
    final reason = (map['reason'] as String? ?? '').trim();
    return ModerationResult(
      approved: approved,
      risk: risk,
      category: category,
      reason: reason.isNotEmpty
          ? reason
          : (approved
              ? ''
              : 'La IA detectó contenido no permitido ($category).'),
      usedAi: true,
    );
  }
}
