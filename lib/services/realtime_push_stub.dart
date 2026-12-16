import 'dart:async';

Stream<String> get notificationTapPayloads => const Stream<String>.empty();

Future<void> requestSystemPushPermission() async {}

Future<void> showSystemPushNotification({
  required String title,
  required String body,
  String? payload,
}) async {}

Future<void> showOngoingJobNotification({
  required String title,
  required String body,
  required String orderId,
  bool highlightQr = false,
}) async {}

Future<void> cancelOngoingJobNotification() async {}
