import 'dart:async';
import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../services/fcm_push_service.dart';
import '../services/firestore_service.dart';

class NotificationsProvider extends ChangeNotifier {
  final List<NotificationModel> _notifications = [];
  final Set<String> _knownNotificationIds = {};
  final Set<String> _remindedOrderIdsToday = {};
  bool _initialSnapshotLoaded = false;

  final StreamController<NotificationModel> _incomingPushController =
      StreamController<NotificationModel>.broadcast();
  StreamSubscription<List<NotificationModel>>? _notificationsSub;

  /// Chat actualmente abierto por el usuario para suprimir notificaciones de
  /// "Nuevo mensaje" de esa misma conversación mientras está dentro del chat.
  String? _activeChatOrderId;
  String? _activeChatUserId;

  NotificationsProvider() {
    _initFirestoreStream();
  }

  /// Stream en tiempo real de notificaciones nuevas para mostrar banners Push
  /// emergentes y notificaciones nativas del navegador/sistema.
  Stream<NotificationModel> get incomingPushStream =>
      _incomingPushController.stream;

  String? get activeChatOrderId => _activeChatOrderId;

  bool isChatActiveFor(String orderId, String userId) {
    return _activeChatOrderId == orderId &&
        (_activeChatUserId == null || _activeChatUserId == userId);
  }

  /// Registra el chat activo actual y limpia/marca como leídas las notificaciones
  /// de chat pendientes de esa orden.
  void setActiveChatOrder({
    required String orderId,
    required String userId,
  }) {
    _activeChatOrderId = orderId;
    _activeChatUserId = userId;

    bool changed = false;
    for (int i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (n.type == 'chat' &&
          n.relatedId == orderId &&
          !n.isRead &&
          (n.targetUserId == userId || n.targetUserId == 'all')) {
        _notifications[i] = n.copyWith(isRead: true);
        changed = true;
        try {
          FirestoreService().markNotificationAsRead(n.id).catchError((Object e) {
            debugPrint('[NotificationsProvider] Error asíncrono limpiando notif: $e');
          });
        } catch (e) {
          debugPrint('[NotificationsProvider] Error al limpiar notif de chat: $e');
        }
      }
    }
    if (changed) notifyListeners();
  }

  /// Libera el chat activo al salir de `OrderChatScreen`.
  void clearActiveChatOrder(String orderId) {
    if (_activeChatOrderId == orderId) {
      _activeChatOrderId = null;
      _activeChatUserId = null;
    }
  }

  bool _shouldSuppressChatNotification(NotificationModel n) {
    if (_activeChatOrderId == null) return false;
    if (n.type != 'chat') return false;
    if (n.relatedId != _activeChatOrderId) return false;
    if (_activeChatUserId != null &&
        _activeChatUserId!.isNotEmpty &&
        n.targetUserId != _activeChatUserId) {
      return false;
    }
    return !n.isRead;
  }

  void _initFirestoreStream() {
    try {
      _notificationsSub = FirestoreService().streamNotifications().listen((notifsFromDb) {
        final filtered = <NotificationModel>[];
        final newlyArrived = <NotificationModel>[];

        for (final n in notifsFromDb) {
          if (_shouldSuppressChatNotification(n)) {
            _knownNotificationIds.add(n.id);
            try {
              FirestoreService().deleteNotification(n.id).catchError((Object e) {
                debugPrint('[NotificationsProvider] Error eliminando notif suprimida: $e');
              });
            } catch (_) {}
            continue;
          }
          filtered.add(n);

          if (_initialSnapshotLoaded &&
              !_knownNotificationIds.contains(n.id) &&
              !n.isRead) {
            newlyArrived.add(n);
          }
          _knownNotificationIds.add(n.id);
        }

        _initialSnapshotLoaded = true;
        _notifications
          ..clear()
          ..addAll(filtered);
        notifyListeners();

        for (final fresh in newlyArrived) {
          if (!_incomingPushController.isClosed) {
            _incomingPushController.add(fresh);
          }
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

  /// Envía un recordatorio de validación QR al cliente como máximo 1 vez al día por orden.
  void sendQrValidationReminderIfNeeded({
    required String clientId,
    required String orderId,
    required String offerTitle,
    required String providerName,
  }) {
    final now = DateTime.now();
    final dayKey = '${orderId}_${now.year}-${now.month}-${now.day}';
    if (_remindedOrderIdsToday.contains(dayKey)) return;

    final alreadyNotifiedRecently = _notifications.any(
      (n) =>
          n.targetUserId == clientId &&
          n.relatedId == orderId &&
          n.title.toLowerCase().contains('recuerda validar') &&
          now.difference(n.createdAt).inHours < 24,
    );
    _remindedOrderIdsToday.add(dayKey);
    if (alreadyNotifiedRecently) return;

    addNotification(
      targetUserId: clientId,
      title: 'Recuerda validar el trabajo con QR',
      message:
          'Tienes pendiente validar la conformidad de "$offerTitle" con $providerName. Escanea su Pase QR al finalizar.',
      type: 'order',
      relatedId: orderId,
    );
  }

  void markAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();
      try {
        FirestoreService().markNotificationAsRead(id).catchError((Object e) {
          debugPrint('[NotificationsProvider] Error asíncrono al marcar leída: $e');
        });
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
      FirestoreService().markAllNotificationsAsRead(userId).catchError((Object e) {
        debugPrint('[NotificationsProvider] Error asíncrono al marcar todas: $e');
      });
    } catch (e) {
      debugPrint('[NotificationsProvider] Error al marcar todas en Firestore: $e');
    }
  }

  void addNotification({
    required String title,
    required String message,
    String targetUserId = 'all',
    String type = 'system',
    String? relatedId,
  }) {
    final newNotif = NotificationModel(
      id: 'notif_${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      message: message,
      targetUserId: targetUserId,
      type: type,
      relatedId: relatedId,
      isRead: false,
      createdAt: DateTime.now(),
    );

    if (_shouldSuppressChatNotification(newNotif)) {
      return;
    }

    _knownNotificationIds.add(newNotif.id);
    _notifications.insert(0, newNotif);
    notifyListeners();
    if (!_incomingPushController.isClosed) {
      _incomingPushController.add(newNotif);
    }
    try {
      FirestoreService().saveNotification(newNotif).catchError((Object e) {
        debugPrint('[NotificationsProvider] Error asíncrono al guardar notificación: $e');
      });
      FcmPushService().dispatchRemotePush(
        targetUserId: targetUserId,
        title: title,
        body: message,
        payload: 'notif:${newNotif.id}',
      );
    } catch (e) {
      debugPrint('[NotificationsProvider] Error al guardar notificación en Firestore: $e');
    }
  }

  @override
  void dispose() {
    _notificationsSub?.cancel();
    _incomingPushController.close();
    super.dispose();
  }
}
