import 'realtime_push_stub.dart'
    if (dart.library.io) 'realtime_push_io.dart'
    if (dart.library.js_interop) 'realtime_push_web.dart' as impl;

/// Servicio multiplataforma para disparar notificaciones Push del sistema
/// (barra de estado de Android con sonido + notificación fija de trabajo en curso,
/// y notificaciones nativas del navegador en Web).
class RealtimePushService {
  static Stream<String> get onTapPayload => impl.notificationTapPayloads;

  static Future<void> ensurePermission() => impl.requestSystemPushPermission();

  static Future<void> showSystemPush({
    required String title,
    required String body,
    String? payload,
  }) {
    return impl.showSystemPushNotification(
      title: title,
      body: body,
      payload: payload,
    );
  }

  static Future<void> showOngoingJob({
    required String title,
    required String body,
    required String orderId,
    bool highlightQr = false,
  }) {
    return impl.showOngoingJobNotification(
      title: title,
      body: body,
      orderId: orderId,
      highlightQr: highlightQr,
    );
  }

  static Future<void> cancelOngoingJob() =>
      impl.cancelOngoingJobNotification();
}
