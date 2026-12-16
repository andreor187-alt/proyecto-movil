import 'dart:async';
import 'dart:js_interop';
import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

Stream<String> get notificationTapPayloads => const Stream<String>.empty();

Future<void> requestSystemPushPermission() async {
  try {
    if (web.Notification.permission == 'default') {
      await web.Notification.requestPermission().toDart;
    }
  } catch (e) {
    debugPrint('[RealtimePushWeb] Permiso de notificaciones web no disponible: $e');
  }
}

Future<void> showSystemPushNotification({
  required String title,
  required String body,
  String? payload,
}) async {
  try {
    if (web.Notification.permission == 'granted') {
      web.Notification(
        title,
        web.NotificationOptions(
          body: body,
          icon: 'icons/Icon-192.png',
        ),
      );
    }
  } catch (e) {
    debugPrint('[RealtimePushWeb] Error mostrando notificación web: $e');
  }
}

Future<void> showOngoingJobNotification({
  required String title,
  required String body,
  required String orderId,
  bool highlightQr = false,
}) async {
  // En Web el banner fijo superior ActiveJobBanner cubre el indicador permanente.
}

Future<void> cancelOngoingJobNotification() async {}
