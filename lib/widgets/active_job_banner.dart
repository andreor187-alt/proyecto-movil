import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../models/service_order_model.dart';
import '../providers/notifications_provider.dart';
import '../providers/orders_provider.dart';
import '../screens/common/order_detail_screen.dart';
import '../screens/provider/qr_display_dialog.dart';
import '../screens/qr/qr_scanner_screen.dart';
import 'review_order_dialog.dart';

/// Banner en vivo de "Trabajo en Curso" y recordatorio de validación QR
/// visible tanto para el Cliente como para el Prestador mientras haya una orden activa.
class ActiveJobBanner extends StatefulWidget {
  final String userId;
  final bool isProvider;

  const ActiveJobBanner({
    super.key,
    required this.userId,
    required this.isProvider,
  });

  @override
  State<ActiveJobBanner> createState() => _ActiveJobBannerState();
}

class _ActiveJobBannerState extends State<ActiveJobBanner> {
  final Set<String> _scheduledReminders = {};

  void _maybeScheduleClientReminder(ServiceOrder order) {
    if (widget.isProvider) return;
    final needsReminder =
        order.isReadyForQr || order.scheduledDate.isBefore(DateTime.now());
    if (!needsReminder || _scheduledReminders.contains(order.id)) return;
    _scheduledReminders.add(order.id);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<NotificationsProvider>(context, listen: false)
          .sendQrValidationReminderIfNeeded(
        clientId: widget.userId,
        orderId: order.id,
        offerTitle: order.offerTitle,
        providerName: order.providerName,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final ordersProv = Provider.of<OrdersProvider>(context);
    final inProgress = (widget.isProvider
            ? ordersProv.getOrdersByProvider(widget.userId)
            : ordersProv.getOrdersByClient(widget.userId))
        .where((o) => o.status == ServiceOrderStatus.enProgreso)
        .toList();

    if (inProgress.isEmpty) return const SizedBox.shrink();

    // Prioriza las órdenes donde el prestador ya marcó listo para QR
    inProgress.sort((a, b) {
      if (a.isReadyForQr && !b.isReadyForQr) return -1;
      if (!a.isReadyForQr && b.isReadyForQr) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });

    final order = inProgress.first;
    final extraCount = inProgress.length - 1;
    final highlightQr = !widget.isProvider &&
        (order.isReadyForQr || order.scheduledDate.isBefore(DateTime.now()));

    _maybeScheduleClientReminder(order);

    final bgColor = highlightQr
        ? AppColors.secondary
        : (AppColors.isDark(context)
            ? const Color(0xFF0E3947)
            : AppColors.primaryDark);

    final titleText = widget.isProvider
        ? 'Trabajo en curso con ${order.clientName}${extraCount > 0 ? " (+$extraCount)" : ""}'
        : order.isReadyForQr
            ? '¡${order.providerName} terminó! Valida con QR'
            : highlightQr
                ? 'Recuerda validar el trabajo con QR'
                : 'Trabajo en curso con ${order.providerName}${extraCount > 0 ? " (+$extraCount)" : ""}';

    final subtitleText = widget.isProvider
        ? '${order.offerTitle} • \$${order.effectivePrice.toStringAsFixed(order.effectivePrice == order.effectivePrice.roundToDouble() ? 0 : 2)} USD'
        : '${order.offerTitle} • Escanea el Pase QR al terminar';

    return Material(
      color: bgColor,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OrderDetailScreen(initialOrder: order),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  highlightQr
                      ? Icons.qr_code_scanner_rounded
                      : Icons.engineering_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      titleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () async {
                  if (widget.isProvider) {
                    QrDisplayDialog.show(context, order);
                  } else {
                    final scanned = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QrScannerScreen(
                          expectedToken: order.qrVerificationCode,
                          expectedOrderId: order.id,
                          orderTitle: order.offerTitle,
                        ),
                      ),
                    );
                    if (scanned == true && context.mounted) {
                      if (!ordersProv.hasReviewForOrder(order.id)) {
                        await ReviewOrderDialog.show(context, order);
                      }
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: bgColor,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  widget.isProvider ? 'Pase QR' : 'Validar QR',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
