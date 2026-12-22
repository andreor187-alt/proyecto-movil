import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/notification_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/job_requests_provider.dart';
import '../../providers/orders_provider.dart';
import '../../screens/client/client_job_requests_view.dart';
import '../../screens/client/client_request_bids_screen.dart';
import '../../screens/common/order_chat_screen.dart';
import '../../screens/common/order_detail_screen.dart';
import '../../screens/provider/identity_upload_screen.dart';
import '../../widgets/brand_widgets.dart';
import '../constants/app_colors.dart';

/// Enrutador centralizado para dirigir cada notificación exactamente
/// a la pantalla, orden, chat o comunicado que le corresponde.
class NotificationRouter {
  /// Encuentra la orden exacta asociada a una notificación:
  /// 1. Por `relatedId` (exacto).
  /// 2. Respaldo para notificaciones antiguas sin `relatedId`: coincidencia del
  ///    título de la oferta dentro del texto de la notificación (eligiendo la
  ///    más cercana en fecha si hubiera varias iguales).
  /// Nunca devuelve una orden aleatoria si no hay coincidencia real.
  static ServiceOrder? findMatchingOrder({
    required NotificationModel notification,
    required List<ServiceOrder> userOrders,
    required OrdersProvider ordersProvider,
  }) {
    final relId = notification.relatedId?.trim();
    if (relId != null && relId.isNotEmpty) {
      final exact = ordersProvider.getOrderById(relId);
      if (exact != null) return exact;
    }

    final haystack = '${notification.title} ${notification.message}'.toLowerCase();
    final matches = userOrders.where((o) {
      final title = o.offerTitle.trim().toLowerCase();
      return title.length >= 4 && haystack.contains(title);
    }).toList();

    if (matches.isEmpty) return null;
    if (matches.length == 1) return matches.first;

    matches.sort((a, b) {
      final diffA = (a.createdAt.difference(notification.createdAt)).abs();
      final diffB = (b.createdAt.difference(notification.createdAt)).abs();
      return diffA.compareTo(diffB);
    });
    return matches.first;
  }

  /// Navega al destino exacto de la notificación según el rol del usuario y tipo.
  static void handleTap({
    required BuildContext context,
    required NotificationModel notification,
    required UserRole role,
    required String userId,
    required ValueChanged<int> onSelectTab,
  }) {
    final type = notification.type.trim().toLowerCase();
    final lowerTitle = notification.title.toLowerCase();

    // 1. Rol Administrador
    if (role == UserRole.admin) {
      if (type == 'verification' ||
          lowerTitle.contains('cédula') ||
          lowerTitle.contains('cedula')) {
        onSelectTab(1);
        return;
      }
      if (type == 'report' ||
          type == 'suspension' ||
          lowerTitle.contains('denuncia') ||
          lowerTitle.contains('reporte')) {
        onSelectTab(2);
        return;
      }
      if (type == 'category_suggestion' ||
          lowerTitle.contains('sugerencia de oficio')) {
        onSelectTab(3);
        return;
      }
      _showNotificationDetailDialog(context, notification);
      return;
    }

    if (type == 'category_suggestion' && role == UserRole.prestador) {
      onSelectTab(0);
      _showNotificationDetailDialog(context, notification);
      return;
    }

    // 2. Verificación de identidad (Cliente o Prestador)
    if (type == 'verification' ||
        lowerTitle.contains('cédula') ||
        lowerTitle.contains('identidad')) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const IdentityUploadScreen()),
      );
      return;
    }

    final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
    final userOrders = role == UserRole.prestador
        ? ordersProv.getOrdersByProvider(userId)
        : ordersProv.getOrdersByClient(userId);
    final ordersTabIndex = 2; // Cliente: Trabajos (2) • Prestador: Trabajos & QR (2)

    // 2.5 Cotizaciones / Necesidades abiertas en mapa (estilo inDrive)
    // NOTA: si type == 'order' (p.ej. "¡Tu cotización fue aceptada!"), debe ir al paso 4 (OrderDetailScreen).
    final isBidFlow = type == 'bid' ||
        type == 'job_request' ||
        (type != 'order' &&
            (lowerTitle.contains('cotización') ||
                lowerTitle.contains('cotizacion')));
    if (isBidFlow) {
      if (role == UserRole.cliente) {
        final jobReqProv =
            Provider.of<JobRequestsProvider>(context, listen: false);
        final relId = notification.relatedId?.trim();
        final matchedReq =
            relId != null && relId.isNotEmpty ? jobReqProv.getRequestById(relId) : null;

        if (matchedReq != null) {
          // Abre la pantalla dedicada de comparación de ofertas para QUE EL CLIENTE DECIDA
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  ClientRequestBidsScreen(requestId: matchedReq.id),
            ),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const Scaffold(
                appBar: BrandGradientAppBar(
                  title: 'Cotizaciones Recibidas',
                  subtitle: 'Compara ofertas y elige al prestador ideal',
                  showLogo: false,
                ),
                body: ResponsiveContent(
                  maxWidth: 960,
                  child: ClientJobRequestsView(),
                ),
              ),
            ),
          );
        }
      } else {
        // Prestador: abrir la pestaña del mapa de Solicitudes (índice 1)
        onSelectTab(1);
        if (lowerTitle.contains('no fue elegida') ||
            lowerTitle.contains('no seleccionada') ||
            lowerTitle.contains('asignado')) {
          _showNotificationDetailDialog(context, notification);
        }
      }
      return;
    }

    // 3. Mensajes de Chat Interno
    if (type == 'chat' || lowerTitle.contains('nuevo mensaje')) {
      final matched = findMatchingOrder(
        notification: notification,
        userOrders: userOrders,
        ordersProvider: ordersProv,
      );
      if (matched != null) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OrderChatScreen(order: matched)),
        );
      } else {
        onSelectTab(ordersTabIndex);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Abre la orden correspondiente en Trabajos para ver el chat.'),
          ),
        );
      }
      return;
    }

    // 4. Órdenes / Solicitudes / Cancelaciones / Aceptaciones
    if (type == 'order' ||
        type == 'cancellation' ||
        lowerTitle.contains('solicitud') ||
        lowerTitle.contains('pedido') ||
        lowerTitle.contains('cancelado')) {
      final matched = findMatchingOrder(
        notification: notification,
        userOrders: userOrders,
        ordersProvider: ordersProv,
      );
      if (matched != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OrderDetailScreen(initialOrder: matched),
          ),
        );
      } else {
        onSelectTab(ordersTabIndex);
      }
      return;
    }

    // 5. Comunicados del sistema / Reactivaciones / Otros -> Mostrar detalle exacto
    _showNotificationDetailDialog(context, notification);
  }

  static void _showNotificationDetailDialog(
    BuildContext context,
    NotificationModel n,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.notifications_active_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                n.title,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              n.message,
              style: const TextStyle(fontSize: 13.5, height: 1.45),
            ),
            const SizedBox(height: 12),
            Text(
              DateFormat('dd/MM/yyyy • HH:mm').format(n.createdAt),
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }
}
