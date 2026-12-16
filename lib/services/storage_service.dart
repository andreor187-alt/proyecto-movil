import 'dart:convert';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'data_encryption_service.dart';

class _CompressParams {
  final Uint8List bytes;
  final int maxDimension;
  final int quality;

  const _CompressParams({
    required this.bytes,
    required this.maxDimension,
    required this.quality,
  });
}

Uint8List _compressJpegIsolate(_CompressParams params) {
  try {
    final decoded = img.decodeImage(params.bytes);
    if (decoded == null) return params.bytes;

    img.Image processed = img.bakeOrientation(decoded);
    if (processed.width > params.maxDimension ||
        processed.height > params.maxDimension) {
      processed = img.copyResize(
        processed,
        width: processed.width >= processed.height ? params.maxDimension : null,
        height: processed.height > processed.width ? params.maxDimension : null,
      );
    }

    return Uint8List.fromList(
      img.encodeJpg(processed, quality: params.quality),
    );
  } catch (_) {
    return params.bytes;
  }
}

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal() {
    try {
      _storage.setMaxUploadRetryTime(const Duration(seconds: 4));
    } catch (_) {}
  }

  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _picker = ImagePicker();

  /// Si Firebase Storage falla por falta de bucket/reglas/red, evitamos esperar
  /// timeouts en cada foto consecutiva y usamos respaldo comprimido al instante.
  bool _storageUnavailable = false;

  /// Huella criptográfica SHA-256 de la última imagen de cédula comprimida y subida.
  String? lastUploadedCedulaSha256;

  bool get _isDesktop {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  /// Captura una foto desde la cámara o galería.
  /// En escritorio (Windows/macOS/Linux) redirige cámara a selector de archivos.
  Future<XFile?> pickImage({required ImageSource source}) async {
    final effectiveSource =
        (_isDesktop && source == ImageSource.camera) ? ImageSource.gallery : source;

    try {
      final XFile? image = await _picker.pickImage(
        source: effectiveSource,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );
      return image;
    } catch (e) {
      debugPrint('[StorageService] Error al seleccionar imagen: $e');
      if (effectiveSource == ImageSource.camera) {
        try {
          return await _picker.pickImage(
            source: ImageSource.gallery,
            maxWidth: 1280,
            maxHeight: 1280,
            imageQuality: 80,
          );
        } catch (fallbackErr) {
          debugPrint('[StorageService] Error en fallback galería: $fallbackErr');
          rethrow;
        }
      }
      rethrow;
    }
  }

  Future<Uint8List> _compressBytes(
    Uint8List rawBytes, {
    int maxDimension = 1000,
    int quality = 74,
  }) async {
    if (rawBytes.isEmpty) {
      throw Exception('El archivo de imagen seleccionado está vacío.');
    }
    return compute(
      _compressJpegIsolate,
      _CompressParams(
        bytes: rawBytes,
        maxDimension: maxDimension,
        quality: quality,
      ),
    );
  }

  Future<String> _encodeSafeDataUriFromBytes(Uint8List alreadyCompressed) async {
    var compact = alreadyCompressed;
    if (compact.length > 210 * 1024) {
      compact = await compute(
        _compressJpegIsolate,
        _CompressParams(
          bytes: compact,
          maxDimension: 720,
          quality: 58,
        ),
      );
    }
    if (compact.length > 260 * 1024) {
      compact = await compute(
        _compressJpegIsolate,
        _CompressParams(
          bytes: compact,
          maxDimension: 520,
          quality: 45,
        ),
      );
    }
    if (compact.length > 520 * 1024) {
      throw Exception(
        'La imagen es demasiado pesada para almacenarse sin Firebase Storage.',
      );
    }
    return 'data:image/jpeg;base64,${base64Encode(compact)}';
  }

  /// Intenta subir a Firebase Storage con timeout corto (4 s) y cae inmediatamente
  /// a Data URI comprimido si Storage no responde, evitando esperas largas.
  Future<String> _uploadWithFastFallback({
    required Reference storageRef,
    required Uint8List compressedBytes,
    required SettableMetadata metadata,
    required String label,
  }) async {
    if (_storageUnavailable) {
      return _encodeSafeDataUriFromBytes(compressedBytes);
    }

    try {
      final uploadTask = storageRef.putData(compressedBytes, metadata);
      final snapshot = await uploadTask.timeout(const Duration(seconds: 4));
      final downloadUrl = await snapshot.ref
          .getDownloadURL()
          .timeout(const Duration(seconds: 4));
      debugPrint('[StorageService] $label subida exitosamente: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      debugPrint(
        '[StorageService] Storage no disponible para $label ($e). Usando respaldo comprimido rápido.',
      );
      _storageUnavailable = true;
      return _encodeSafeDataUriFromBytes(compressedBytes);
    }
  }

  /// Sube la foto frontal de la cédula comprimida a Firebase Storage con metadatos
  /// cifrados (`CTR-HMAC-SHA256`) y huella criptográfica de integridad `SHA-256`.
  Future<String> uploadCedulaFront({
    required String userId,
    required String cedulaNumber,
    required XFile file,
  }) async {
    final raw = await file.readAsBytes();
    final compressedBytes = await _compressBytes(
      raw,
      maxDimension: 1000,
      quality: 75,
    );
    final cryptoSvc = DataEncryptionService();
    final sha256Hex = cryptoSvc.computeSha256Hex(compressedBytes);
    final encryptedCedula = cryptoSvc.encryptText(cedulaNumber.trim());
    lastUploadedCedulaSha256 = sha256Hex;

    // Nombre anonimizado con prefijo del hash SHA-256 (no expone el número de cédula en la URL)
    final fileName =
        'cedula_${sha256Hex.substring(0, 12)}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    return _uploadWithFastFallback(
      storageRef: _storage.ref().child('cedulas').child(userId).child(fileName),
      compressedBytes: compressedBytes,
      metadata: SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'userId': userId,
          'cedulaEncrypted': encryptedCedula,
          'sha256': sha256Hex,
          'encryptionScheme': 'CTR-HMAC-SHA256',
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      ),
      label: 'Cédula',
    );
  }

  /// Sube una foto representativa para una oferta de servicio
  Future<String?> uploadOfferImage({
    required String offerId,
    required XFile file,
  }) async {
    try {
      final raw = await file.readAsBytes();
      final compressedBytes = await _compressBytes(
        raw,
        maxDimension: 960,
        quality: 72,
      );
      final fileName =
          'offer_${offerId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      return await _uploadWithFastFallback(
        storageRef: _storage.ref().child('offers').child(fileName),
        compressedBytes: compressedBytes,
        metadata: SettableMetadata(contentType: 'image/jpeg'),
        label: 'Oferta',
      );
    } catch (e) {
      debugPrint('[StorageService] Error al subir foto de oferta: $e');
      return null;
    }
  }

  /// Sube la foto de perfil del usuario a Firebase Storage (con respaldo Base64)
  Future<String?> uploadProfilePicture({
    required String userId,
    required XFile file,
  }) async {
    final raw = await file.readAsBytes();
    final compressedBytes = await _compressBytes(
      raw,
      maxDimension: 800,
      quality: 72,
    );
    final fileName = 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
    return _uploadWithFastFallback(
      storageRef: _storage.ref().child('profiles').child(userId).child(fileName),
      compressedBytes: compressedBytes,
      metadata: SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'userId': userId,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      ),
      label: 'Avatar',
    );
  }

  /// Sube una foto de trabajo terminado para la galería del portafolio del prestador.
  Future<String> uploadPortfolioPhoto({
    required String userId,
    required XFile file,
  }) async {
    final raw = await file.readAsBytes();
    final compressedBytes = await _compressBytes(
      raw,
      maxDimension: 960,
      quality: 72,
    );
    final fileName = 'work_${DateTime.now().millisecondsSinceEpoch}.jpg';
    return _uploadWithFastFallback(
      storageRef:
          _storage.ref().child('portfolios').child(userId).child(fileName),
      compressedBytes: compressedBytes,
      metadata: SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {'userId': userId},
      ),
      label: 'Portafolio',
    );
  }

  /// Sube una foto del problema o evidencia de una orden / chat
  /// (rápido y con respaldo comprimido seguro para Firestore).
  Future<String> uploadOrderPhoto({
    required String userId,
    required XFile file,
  }) async {
    final raw = await file.readAsBytes();
    final compressedBytes = await _compressBytes(
      raw,
      maxDimension: 860,
      quality: 68,
    );
    final fileName = 'order_${DateTime.now().microsecondsSinceEpoch}.jpg';
    return _uploadWithFastFallback(
      storageRef:
          _storage.ref().child('orders_photos').child(userId).child(fileName),
      compressedBytes: compressedBytes,
      metadata: SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {'userId': userId},
      ),
      label: 'Foto de orden/chat',
    );
  }
}
