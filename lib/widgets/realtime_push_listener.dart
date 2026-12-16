import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/notification_router.dart';
import '../models/notification_model.dart';
import '../models/service_order_model.dart';
import '../models/user_model.dart';
import '../providers/notifications_provider.dart';
import '../providers/orders_provider.dart';
import '../screens/common/order_detail_screen.dart';
import '../services/app_update_service.dart';
import '../services/fcm_push_service.dart';
import '../services/realtime_push_service.dart';

/// Escucha en tiempo real las notificaciones dirigidas al usuario actual:
/// - Muestra banner Push emergente dentro de la app
/// - Dispara notificación nativa del sistema (Android barra superior / Web OS)
/// - Mantiene sincronizada una notificación fija (constante / ongoing) en Android
///   mientras el cliente o prestador tiene un trabajo en curso.
class RealtimePushListener extends StatefulWidget {
  final String userId;
  final UserRole role;
  final ValueChanged<int> onSelectTab;
  final Widget child;

  const RealtimePushListener({
    super.key,
    required this.userId,
    required this.role,
    required this.onSelectTab,
    required this.child,
  });

  @override
  State<RealtimePushListener> createState() => _RealtimePushListenerState();
}

class _RealtimePushListenerState extends State<RealtimePushListener> {
  StreamSubscription<NotificationModel>? _sub;
  StreamSubscription<String>? _tapSub;
  StreamSubscription<String>? _fcmTapSub;
  OrdersProvider? _ordersProvider;
  NotificationModel? _activeBanner;
  Timer? _hideTimer;
  String? _lastOngoingSignature;

  @override
  void initState() {
    super.initState();
    RealtimePushService.ensurePermission();
    _tapSub = RealtimePushService.onTapPayload.listen(_onSystemNotificationTap);
    _fcmTapSub =
        FcmPushService().onOpenedPayload.listen(_onSystemNotificationTap);
    if (widget.userId.isNotEmpty) {
      FcmPushService().initializeForUser(widget.userId);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifProv =
          Provider.of<NotificationsProvider>(context, listen: false);
      _sub = notifProv.incomingPushStream.listen(_onIncomingPush);

      _ordersProvider = Provider.of<OrdersProvider>(context, listen: false);
      _ordersProvider?.addListener(_syncOngoingJobNotification);
      _syncOngoingJobNotification();

      // Verifica en segundo plano si existe una nueva versión APK publicada en Firestore
      AppUpdateService().checkAndPromptUpdate(context);
    });
  }

  @override
  void didUpdateWidget(covariant RealtimePushListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId || oldWidget.role != widget.role) {
      _lastOngoingSignature = null;
      _syncOngoingJobNotification();
      if (widget.userId.isNotEmpty && oldWidget.userId != widget.userId) {
        FcmPushService().initializeForUser(widget.userId);
      }
    }
  }

  void _syncOngoingJobNotification() {
    if (!mounted) return;
    if (widget.userId.isEmpty || widget.role == UserRole.admin) {
      if (_lastOngoingSignature != '') {
        _lastOngoingSignature = '';
        RealtimePushService.cancelOngoingJob();
      }
      return;
    }

    final ordersProv = _ordersProvider;
    if (ordersProv == null) return;

    final isProvider = widget.role == UserRole.prestador;
    final inProgress = (isProvider
            ? ordersProv.getOrdersByProvider(widget.userId)
            : ordersProv.getOrdersByClient(widget.userId))
        .where((o) => o.status == ServiceOrderStatus.enProgreso)
        .toList();

    if (inProgress.isEmpty) {
      if (_lastOngoingSignature != '') {
        _lastOngoingSignature = '';
        RealtimePushService.cancelOngoingJob();
      }
      return;
    }

    // Prioriza las órdenes donde el prestador ya marcó listo para validar con QR
    inProgress.sort((a, b) {
      if (a.isReadyForQr && !b.isReadyForQr) return -1;
      if (!a.isReadyForQr && b.isReadyForQr) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });

    final order = inProgress.first;
    final extraCount = inProgress.length - 1;
    final extraSuffix = extraCount > 0 ? ' (+$extraCount)' : '';
    final highlightQr = !isProvider &&
        (order.isReadyForQr || order.scheduledDate.isBefore(DateTime.now()));

    final title = isProvider
        ? 'Trabajo en curso · ${order.clientName}$extraSuffix'
        : order.isReadyForQr
            ? '¡${order.providerName} terminó! Valida con QR'
            : 'Trabajo en curso · ${order.providerName}$extraSuffix';

    final priceText = order.effectivePrice.toStringAsFixed(
      order.effectivePrice == order.effectivePrice.roundToDouble() ? 0 : 2,
    );
    final body = isProvider
        ? (order.isReadyForQr
            ? '${order.offerTitle} • \$$priceText USD · Esperando validación QR'
            : '${order.offerTitle} • \$$priceText USD · Toca para abrir chat y QR')
        : (order.isReadyForQr
            ? '${order.offerTitle} • Toca para escanear el Pase QR y finalizar'
            : '${order.offerTitle} • \$$priceText USD · Toca para abrir chat y QR');

    final signature = '${order.id}|$title|$body|$highlightQr';
    if (signature == _lastOngoingSignature) return;
    _lastOngoingSignature = signature;

    RealtimePushService.showOngoingJob(
      title: title,
      body: body,
      orderId: order.id,
      highlightQr: highlightQr,
    );
  }

  void _onSystemNotificationTap(String payload) {
    if (!mounted) return;
    if (payload.startsWith('order:')) {
      final orderId = payload.substring('order:'.length);
      final ordersProv = _ordersProvider ??
          Provider.of<OrdersProvider>(context, listen: false);
      final match = ordersProv.orders.where((o) => o.id == orderId).firstOrNull;
      if (match != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OrderDetailScreen(initialOrder: match),
          ),
        );
      }
      return;
    }

    if (payload.startsWith('notif:')) {
      final notifId = payload.substring('notif:'.length);
      final notifProv =
          Provider.of<NotificationsProvider>(context, listen: false);
      final notif =
          notifProv.notifications.where((n) => n.id == notifId).firstOrNull;
      if (notif != null) {
        _tapBanner(notif);
      }
    }
  }

  void _onIncomingPush(NotificationModel notif) {
    if (!mounted) return;
    if (widget.userId.isEmpty) return;
    if (notif.targetUserId != 'all' && notif.targetUserId != widget.userId) {
      return;
    }

    // Dispara notificación nativa del sistema (Android barra superior / navegador en Web)
    RealtimePushService.showSystemPush(
      title: notif.title,
      body: notif.message,
      payload: 'notif:${notif.id}',
    );

    _hideTimer?.cancel();
    setState(() => _activeBanner = notif);
    _hideTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _activeBanner = null);
    });
  }

  void _dismissBanner() {
    _hideTimer?.cancel();
    if (mounted) setState(() => _activeBanner = null);
  }

  void _tapBanner(NotificationModel notif) {
    final notifProv =
        Provider.of<NotificationsProvider>(context, listen: false);
    notifProv.markAsRead(notif.id);
    _dismissBanner();
    NotificationRouter.handleTap(
      context: context,
      notification: notif,
      role: widget.role,
      userId: widget.userId,
      onSelectTab: widget.onSelectTab,
    );
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _sub?.cancel();
    _tapSub?.cancel();
    _fcmTapSub?.cancel();
    _ordersProvider?.removeListener(_syncOngoingJobNotification);
    RealtimePushService.cancelOngoingJob();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notif = _activeBanner;

    return Stack(
      children: [
        widget.child,
        if (notif != null)
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 14,
            right: 14,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Dismissible(
                  key: ValueKey('push_${notif.id}'),
                  direction: DismissDirection.up,
                  onDismissed: (_) => _dismissBanner(),
                  child: Material(
                    elevation: 10,
                    borderRadius: BorderRadius.circular(18),
                    color: AppColors.isDark(context)
                        ? const Color(0xFF103340)
                        : AppColors.primaryDark,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _tapBanner(notif),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.secondary.withValues(alpha: 0.65),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.secondary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                notif.type == 'chat'
                                    ? Icons.forum_rounded
                                    : notif.type == 'bid'
                                        ? Icons.local_offer_rounded
                                        : Icons.notifications_active_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    notif.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    notif.message,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.86),
                                      fontSize: 11.5,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: _dismissBanner,
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white70,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
