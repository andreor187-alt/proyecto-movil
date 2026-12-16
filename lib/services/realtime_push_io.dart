import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const String _alertsChannelId = 'fleamarket_alerts_channel';
const String _alertsChannelName = 'Notificaciones FleaMarket';
const String _alertsChannelDesc =
    'Mensajes de chat, cotizaciones, trabajos aceptados y recordatorios QR';

const String _ongoingChannelId = 'fleamarket_ongoing_job_channel';
const String _ongoingChannelName = 'Trabajo en curso';
const String _ongoingChannelDesc =
    'Notificación fija mientras tienes un servicio activo en FleaMarket Riobamba';

const int _ongoingNotificationId = 90001;

final FlutterLocalNotificationsPlugin _plugin =
    FlutterLocalNotificationsPlugin();
final StreamController<String> _tapPayloadController =
    StreamController<String>.broadcast();

bool _initialized = false;
int _nextAlertId = 1000;

Stream<String> get notificationTapPayloads => _tapPayloadController.stream;

bool get _supportsLocalNotifications {
  if (kIsWeb) return false;
  try {
    return Platform.isAndroid || Platform.isIOS;
  } catch (_) {
    return false;
  }
}

Future<bool> _ensureInitialized() async {
  if (!_supportsLocalNotifications) return false;
  if (_initialized) return true;

  try {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          _tapPayloadController.add(payload);
        }
      },
    );

    if (Platform.isAndroid) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _alertsChannelId,
            _alertsChannelName,
            description: _alertsChannelDesc,
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _ongoingChannelId,
            _ongoingChannelName,
            description: _ongoingChannelDesc,
            importance: Importance.defaultImportance,
            playSound: false,
            enableVibration: false,
          ),
        );
      }
    }

    _initialized = true;
    return true;
  } catch (e) {
    debugPrint('[RealtimePushIO] Error inicializando notificaciones nativas: $e');
    return false;
  }
}

Future<void> requestSystemPushPermission() async {
  final ready = await _ensureInitialized();
  if (!ready) return;

  try {
    if (Platform.isAndroid) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    }
  } catch (e) {
    debugPrint('[RealtimePushIO] Error solicitando permiso Android: $e');
  }
}

Future<void> showSystemPushNotification({
  required String title,
  required String body,
  String? payload,
}) async {
  final ready = await _ensureInitialized();
  if (!ready) return;

  try {
    final id = _nextAlertId++;
    if (_nextAlertId > 89000) _nextAlertId = 1000;

    final androidDetails = AndroidNotificationDetails(
      _alertsChannelId,
      _alertsChannelName,
      channelDescription: _alertsChannelDesc,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      color: const Color(0xFF0D5C63),
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
      ),
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _plugin.show(
      id,
      title,
      body,
      NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      ),
      payload: payload,
    );
  } catch (e) {
    debugPrint('[RealtimePushIO] Error mostrando push del sistema: $e');
  }
}

/// Muestra o actualiza la notificación constante (fija / ongoing) en la barra de Android
/// mientras existe un trabajo en curso.
Future<void> showOngoingJobNotification({
  required String title,
  required String body,
  required String orderId,
  bool highlightQr = false,
}) async {
  final ready = await _ensureInitialized();
  if (!ready) return;

  try {
    final androidDetails = AndroidNotificationDetails(
      _ongoingChannelId,
      _ongoingChannelName,
      channelDescription: _ongoingChannelDesc,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      playSound: false,
      enableVibration: false,
      showWhen: true,
      color: highlightQr ? const Color(0xFFD96B27) : const Color(0xFF0D5C63),
      category: AndroidNotificationCategory.progress,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
      ),
    );

    await _plugin.show(
      _ongoingNotificationId,
      title,
      body,
      NotificationDetails(android: androidDetails),
      payload: 'order:$orderId',
    );
  } catch (e) {
    debugPrint('[RealtimePushIO] Error mostrando notificación constante: $e');
  }
}

/// Retira la notificación constante cuando ya no quedan trabajos en curso o al cerrar sesión.
Future<void> cancelOngoingJobNotification() async {
  if (!_supportsLocalNotifications || !_initialized) return;
  try {
    await _plugin.cancel(_ongoingNotificationId);
  } catch (e) {
    debugPrint('[RealtimePushIO] Error cancelando notificación constante: $e');
  }
}
