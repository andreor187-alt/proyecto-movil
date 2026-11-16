import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../services/firestore_service.dart';

class NotificationsProvider extends ChangeNotifier {
  final List<NotificationModel> _notifications = [];

  NotificationsProvider() {
    _initFirestoreStream();
  }

  void _initFirestoreStream() {
    try {
      FirestoreService().streamNotifications().listen((notifsFromDb) {
        if (notifsFromDb.isNotEmpty) {
          _notifications.clear();
          _notifications.addAll(notifsFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[NotificationsProvider] Error en stream de notificaciones: $e');
      });
    } catch (e) {
      debugPrint('[NotificationsProvider] Firestore no disponible: $e');
    }
  }

  List<NotificationModel> get notifications => List.unmodifiable(_notifications);

  List<NotificationModel> getNotificationsForUser(String userId) {
    return _notifications
        .where((n) => n.targetUserId == 'all' || n.targetUserId == userId)
        .toList();
  }

  int getUnreadCount(String userId) {
    return getNotificationsForUser(userId).where((n) => !n.isRead).length;
  }

  void markAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();
      try {
        FirestoreService().markNotificationAsRead(id);
      } catch (e) {
        debugPrint('[NotificationsProvider] Error al marcar leída en Firestore: $e');
      }
    }
  }

  void markAllAsRead(String userId) {
    for (int i = 0; i < _notifications.length; i++) {
      if (_notifications[i].targetUserId == 'all' || _notifications[i].targetUserId == userId) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
    notifyListeners();
    try {
      FirestoreService().markAllNotificationsAsRead(userId);
    } catch (e) {
      debugPrint('[NotificationsProvider] Error al marcar todas en Firestore: $e');
    }
  }

  void addNotification({
    required String title,
    required String message,
    String targetUserId = 'all',
    String type = 'system',
  }) {
    final newNotif = NotificationModel(
      id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      message: message,
      targetUserId: targetUserId,
      type: type,
      isRead: false,
      createdAt: DateTime.now(),
    );
    _notifications.insert(0, newNotif);
    notifyListeners();
    try {
      FirestoreService().saveNotification(newNotif);
    } catch (e) {
      debugPrint('[NotificationsProvider] Error al guardar notificación en Firestore: $e');
    }
  }
}
