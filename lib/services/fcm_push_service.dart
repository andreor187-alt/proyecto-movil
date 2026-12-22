import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../firebase_options.dart';
import 'firestore_service.dart';
import 'realtime_push_service.dart';

/// Manejador de mensajes FCM cuando la app Android está en segundo plano o cerrada.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    final title =
        message.notification?.title ?? message.data['title']?.toString() ?? '';
    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    // Si es un mensaje solo de datos (sin bloque `notification`), lo mostramos localmente
    if (message.notification == null && title.isNotEmpty) {
      await RealtimePushService.showSystemPush(
        title: title,
        body: body,
        payload: message.data['payload']?.toString(),
      );
    }
  } catch (e) {
    debugPrint('[FCM Background] Error procesando mensaje: $e');
  }
}

/// Servicio completo de Firebase Cloud Messaging (FCM) para Android, iOS y Web:
/// - Solicita permisos y registra el token del dispositivo en Firestore (`users/{uid}.fcmToken`)
/// - Escucha mensajes en primer plano, segundo plano y apertura desde notificación
/// - Despacha opcionalmente vía Cloudflare Worker gratuito (FCM HTTP v1) si se configura `FCM_DISPATCH_URL`
class FcmPushService {
  static final FcmPushService _instance = FcmPushService._internal();
  factory FcmPushService() => _instance;
  FcmPushService._internal();

  /// URL del Cloudflare Worker gratuito para envío FCM HTTP v1 con la app cerrada.
  static const String _fcmDispatchUrl = String.fromEnvironment(
    'FCM_DISPATCH_URL',
    defaultValue: 'https://fleamarket-fcm-push.materex2003.workers.dev',
  );

  /// Clave VAPID opcional para Web Push FCM (Firebase Console -> Cloud Messaging -> Web Push certificates).
  static const String _webVapidKey =
      String.fromEnvironment('FCM_WEB_VAPID_KEY', defaultValue: '');

  final StreamController<String> _openedPayloadController =
      StreamController<String>.broadcast();

  Stream<String> get onOpenedPayload => _openedPayloadController.stream;

  String? _currentToken;
  String? _registeredUserId;
  bool _listenersBound = false;

  String? get currentToken => _currentToken;

  bool get _isSupportedPlatform {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Registra el manejador de segundo plano (llamar en `main()` después de `Firebase.initializeApp`).
  static void registerBackgroundHandler() {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    } catch (e) {
      debugPrint('[FCM] Aviso registrando background handler: $e');
    }
  }

  /// Inicializa FCM para el usuario autenticado y sincroniza su `fcmToken` en Firestore.
  Future<String?> initializeForUser(String userId) async {
    if (userId.isEmpty || !_isSupportedPlatform) return null;
    try {
      if (Firebase.apps.isEmpty) return null;
    } catch (_) {
      return null;
    }

    if (_registeredUserId == userId && _currentToken != null) {
      return _currentToken;
    }
    _registeredUserId = userId;

    try {
      final messaging = FirebaseMessaging.instance;

      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (!_listenersBound) {
        _listenersBound = true;

        // Mensajes recibidos mientras la app está abierta (foreground)
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          final title = message.notification?.title ??
              message.data['title']?.toString() ??
              'FleaMarket Riobamba';
          final body = message.notification?.body ??
              message.data['body']?.toString() ??
              '';
          final payload = message.data['payload']?.toString();
          if (title.isNotEmpty || body.isNotEmpty) {
            RealtimePushService.showSystemPush(
              title: title,
              body: body,
              payload: payload,
            );
          }
        });

        // Cuando el usuario toca la notificación FCM y abre la app desde segundo plano
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          final payload = message.data['payload']?.toString();
          if (payload != null && payload.isNotEmpty) {
            _openedPayloadController.add(payload);
          }
        });

        // Cuando la app se abrió desde cerrada al tocar una notificación FCM
        final initialMsg = await messaging.getInitialMessage();
        final initialPayload = initialMsg?.data['payload']?.toString();
        if (initialPayload != null && initialPayload.isNotEmpty) {
          _openedPayloadController.add(initialPayload);
        }

        // Actualización automática si el token FCM rota
        messaging.onTokenRefresh.listen((newToken) {
          _currentToken = newToken;
          if (_registeredUserId != null && _registeredUserId!.isNotEmpty) {
            FirestoreService()
                .updateUserFcmToken(_registeredUserId!, newToken)
                .catchError((_) {});
          }
        });
      }

      final token = kIsWeb
          ? (_webVapidKey.trim().isNotEmpty
              ? await messaging.getToken(vapidKey: _webVapidKey.trim())
              : await messaging.getToken())
          : await messaging.getToken();

      if (token != null && token.trim().isNotEmpty) {
        _currentToken = token.trim();
        await FirestoreService().updateUserFcmToken(userId, _currentToken!);
        debugPrint('[FCM] Token registrado en Firestore para $userId.');
      }
      return _currentToken;
    } catch (e) {
      debugPrint('[FCM] Aviso inicializando token FCM: $e');
      return null;
    }
  }

  /// Dispara el envío real de FCM HTTP v1 vía Cloudflare Worker gratuito si `FCM_DISPATCH_URL` está configurado.
  Future<void> dispatchRemotePush({
    required String targetUserId,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (_fcmDispatchUrl.trim().isEmpty) return;
    if (targetUserId.isEmpty || targetUserId == 'all') return;

    try {
      final targetUser = await FirestoreService().getUser(targetUserId);
      final token = targetUser?.fcmToken?.trim();
      if (token == null || token.isEmpty) return;

      await http
          .post(
            Uri.parse(_fcmDispatchUrl.trim()),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'token': token,
              'title': title,
              'body': body,
              'payload': payload ?? '',
            }),
          )
          .timeout(const Duration(seconds: 6));
    } catch (e) {
      debugPrint('[FCM] Aviso despachando push remoto: $e');
    }
  }
}
