import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/direct_launcher.dart';
import '../../core/utils/image_helper.dart';
import '../../models/report_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/orders_provider.dart';
import '../../services/qr_receipt_pdf_service.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/review_order_dialog.dart';
import '../client/provider_profile_screen.dart';
import '../client/report_modal_sheet.dart';
import '../provider/qr_display_dialog.dart';
import '../qr/qr_scanner_screen.dart';
import 'order_chat_screen.dart';

/// Pantalla interactiva de detalle y gestión de una orden de servicio.
/// Permite al Prestador revisar el resumen y Aceptar/Rechazar la solicitud,
/// abrir el Chat interno o mostrar su Credencial QR; y al Cliente seguir el avance,
/// chatear, escanear el QR o descargar el Comprobante PDF.
class OrderDetailScreen extends StatefulWidget {
  final ServiceOrder initialOrder;

  const OrderDetailScreen({super.key, required this.initialOrder});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  bool _isWorking = false;

  Future<void> _acceptOrder(ServiceOrder order, UserModel user) async {
    setState(() => _isWorking = true);
    final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);

    await ordersProv.acceptOrder(
      orderId: order.id,
      providerName: user.name,
    );

    // Notificar en tiempo real a Cliente y Prestador que el trabajo está en curso
    notifProv.addNotification(
      targetUserId: order.clientId,
      title: '¡Trabajo en curso! Solicitud aceptada',
      message:
          '${user.name} aceptó tu servicio "${order.offerTitle}". Recuerda validar el Pase QR al finalizar.',
      type: 'order',
      relatedId: order.id,
    );
    notifProv.addNotification(
      targetUserId: order.providerId,
      title: 'Trabajo en curso con ${order.clientName}',
      message:
          'Iniciaste "${order.offerTitle}". Al concluir, avisa al cliente para que escanee tu Pase QR.',
      type: 'order',
      relatedId: order.id,
    );

    if (!mounted) return;
    setState(() => _isWorking = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('¡Trabajo aceptado! Ya puedes coordinar en el chat y usar tu Pase QR.'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _showCancelDialog(ServiceOrder order, bool isProvider, String actorName) {
    final reasonCtrl = TextEditingController();
    bool submitting = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(
            isProvider ? 'Rechazar / Cancelar Trabajo' : 'Cancelar Solicitud',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Indica brevemente el motivo para notificar a ${isProvider ? order.clientName : order.providerName}:',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motivo *',
                  hintText: 'Ej. No tengo disponibilidad en ese horario...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Volver'),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final reason = reasonCtrl.text.trim();
                      if (reason.isEmpty) return;
                      setDlgState(() => submitting = true);
                      final ordersProv =
                          Provider.of<OrdersProvider>(context, listen: false);

                      await ordersProv.cancelOrder(
                        orderId: order.id,
                        reason: reason,
                        cancelledByName: actorName,
                        isCancelledByClient: !isProvider,
                      );
                      if (!mounted) return;
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Orden actualizada y contraparte notificada.'),
                          backgroundColor: AppColors.warning,
                        ),
                      );
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showProblemPhotoZoom(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.primaryDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Text(
                      'Foto del problema',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: buildSmartImage(
                    url,
                    height: 340,
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _downloadReceipt(ServiceOrder order) async {
    try {
      final review = Provider.of<OrdersProvider>(context, listen: false)
          .getReviewForOrder(order.id);
      final path = await QrReceiptPdfService().exportReceiptPdf(
        order,
        review: review,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Comprobante PDF QR guardado en: $path'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al generar PDF: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordersProv = Provider.of<OrdersProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final order =
        ordersProv.getOrderById(widget.initialOrder.id) ?? widget.initialOrder;

    final isProvider = user?.id == order.providerId ||
        user?.role == UserRole.prestador;
    final isPending = order.status == ServiceOrderStatus.pendiente;
    final isInProgress = order.status == ServiceOrderStatus.enProgreso;
    final isCompleted = order.status == ServiceOrderStatus.completado;
    final isCancelled = order.status == ServiceOrderStatus.cancelado;

    return Scaffold(
      appBar: BrandGradientAppBar(
        title: 'Detalle del Servicio',
        subtitle: 'Orden #${order.id}',
        showLogo: false,
        actions: [
          IconButton(
            tooltip: 'Reportar incidente o usuario',
            icon: const Icon(Icons.flag_outlined, color: Colors.white),
            onPressed: () {
              final targetId = isProvider ? order.clientId : order.providerId;
              final targetName =
                  isProvider ? order.clientName : order.providerName;
              ReportModalSheet.show(
                context,
                targetType: ReportTargetType.usuario,
                targetId: order.id,
                targetTitle: '$targetName (${order.offerTitle})',
                targetUserId: targetId,
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ResponsiveContent(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Línea de tiempo de progreso
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildStatusChip(order.status),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                order.hasFinalSettlement
                                    ? 'Valor final'
                                    : 'Tarifa mín. ref.',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textMutedOf(context),
                                ),
                              ),
                              Text(
                                '\$${order.effectivePrice.toStringAsFixed(order.effectivePrice == order.effectivePrice.roundToDouble() ? 0 : 2)} USD',
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.secondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (order.materialsMode != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoftOf(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.primaryOf(context)
                                  .withValues(alpha: 0.25),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.materialsMode!.label +
                                    (order.effectiveMaterialsCost > 0
                                        ? ' • Mano obra \$${order.effectiveLaborPrice.toStringAsFixed(2)} + Mat. \$${order.effectiveMaterialsCost.toStringAsFixed(2)}'
                                        : ''),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryInkOf(context),
                                ),
                              ),
                              if (order.materialsDetail != null &&
                                  order.materialsDetail!.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    'Detalle: ${order.materialsDetail!.trim()}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondaryOf(context),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        order.offerTitle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${order.categoryName} • Fecha estimada: ${DateFormat('dd/MM/yyyy').format(order.scheduledDate)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (!isCancelled) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _buildStepNode('1. Solicitado', true),
                            Expanded(
                              child: Container(
                                height: 2.5,
                                color: (isInProgress || isCompleted)
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                            ),
                            _buildStepNode(
                              '2. Aceptado',
                              isInProgress || isCompleted,
                            ),
                            Expanded(
                              child: Container(
                                height: 2.5,
                                color: isCompleted
                                    ? AppColors.success
                                    : AppColors.border,
                              ),
                            ),
                            _buildStepNode('3. QR Validado', isCompleted),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Resumen de lo que requiere el cliente
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.assignment_outlined,
                              size: 18, color: AppColors.secondary),
                          SizedBox(width: 8),
                          Text(
                            'RESUMEN DEL TRABAJO REQUERIDO',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        (order.serviceSummary != null &&
                                order.serviceSummary!.trim().isNotEmpty)
                            ? order.serviceSummary!
                            : 'El cliente solicitó este servicio según las condiciones descritas en la oferta.',
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                      if (order.problemPhotoUrl != null &&
                          order.problemPhotoUrl!.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SmartPhotoPreview(
                          source: order.problemPhotoUrl!,
                          height: 215,
                          borderRadius: 14,
                          onTap: () =>
                              _showProblemPhotoZoom(order.problemPhotoUrl!),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Ubicación compartida del trabajo (si fue enviada por el cliente)
              if (order.hasWorkLocation) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 18,
                              color: AppColors.secondaryOf(context),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'UBICACIÓN DEL TRABAJO',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color: AppColors.secondaryOf(context),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          order.workAddressReference != null &&
                                  order.workAddressReference!.isNotEmpty
                              ? order.workAddressReference!
                              : 'Punto exacto compartido por el cliente',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Coordenadas: ${order.workLatitude!.toStringAsFixed(5)}, ${order.workLongitude!.toStringAsFixed(5)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => DirectLauncher.openMapsDirections(
                              context: context,
                              latitude: order.workLatitude!,
                              longitude: order.workLongitude!,
                              label: order.workAddressReference,
                            ),
                            icon: const Icon(Icons.directions_rounded, size: 18),
                            label: const Text(
                              'Cómo llegar en Google Maps',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Contraparte + acceso al Chat interno y llamada
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primaryDark,
                          child: Text(
                            (isProvider ? order.clientName : order.providerName)
                                    .isNotEmpty
                                ? (isProvider
                                        ? order.clientName
                                        : order.providerName)[0]
                                    .toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        title: Text(
                          isProvider ? order.clientName : order.providerName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          isProvider
                              ? 'Cliente solicitante • Riobamba'
                              : 'Técnico asignado • Ver portafolio',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: isProvider
                            ? null
                            : const Icon(Icons.chevron_right_rounded),
                        onTap: isProvider
                            ? null
                            : () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProviderProfileScreen(
                                      providerId: order.providerId,
                                      providerName: order.providerName,
                                      providerPhone: order.providerPhone,
                                    ),
                                  ),
                                );
                              },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => OrderChatScreen(order: order),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.forum_rounded, size: 18),
                              label: Text(
                                isProvider
                                    ? 'Chatear con Cliente'
                                    : 'Chatear con Técnico',
                              ),
                            ),
                          ),
                          if (!isProvider && order.providerPhone.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () => DirectLauncher.makePhoneCall(
                                context: context,
                                phoneNumber: order.providerPhone,
                              ),
                              icon: const Icon(Icons.phone_in_talk_rounded, size: 17),
                              label: const Text('Llamar'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Acciones principales según Rol + Estado
              if (isProvider && isPending && user != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppColors.brandGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _isWorking ? null : () => _acceptOrder(order, user),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: _isWorking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_rounded, color: Colors.white),
                    label: const Text(
                      'Aceptar Solicitud de Trabajo',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _showCancelDialog(order, true, user.name),
                  icon: const Icon(Icons.close_rounded, color: AppColors.error),
                  label: const Text(
                    'Rechazar Solicitud',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ] else if (isProvider && isInProgress && user != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppColors.terracottaGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () => QrDisplayDialog.show(context, order),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(Icons.qr_code_2_rounded, color: Colors.white),
                    label: const Text(
                      'Mostrar Credencial QR al Cliente',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final notifProv = Provider.of<NotificationsProvider>(
                      context,
                      listen: false,
                    );
                    final messenger = ScaffoldMessenger.of(context);
                    await ordersProv.markOrderReadyForQr(order.id);
                    notifProv.addNotification(
                      targetUserId: order.clientId,
                      title: '¡Trabajo terminado! Valida con QR',
                      message:
                          '${user.name} marcó "${order.offerTitle}" como terminado. Escanea su Pase QR para confirmar la obra.',
                      type: 'order',
                      relatedId: order.id,
                    );
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Se envió recordatorio Push al cliente para validar con QR.',
                        ),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  },
                  icon: Icon(
                    order.isReadyForQr
                        ? Icons.notifications_active_rounded
                        : Icons.task_alt_rounded,
                    color: AppColors.primaryOf(context),
                  ),
                  label: Text(
                    order.isReadyForQr
                        ? 'Enviar otro recordatorio de validación QR'
                        : 'Marcar trabajo terminado (Avisar QR al cliente)',
                    style: TextStyle(
                      color: AppColors.primaryOf(context),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _showCancelDialog(order, true, user.name),
                  icon: const Icon(Icons.cancel_outlined, color: AppColors.error),
                  label: const Text(
                    'Cancelar Trabajo',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                  ),
                ),
              ] else if (!isProvider && isPending && user != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySoftOf(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.secondaryOf(context).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.hourglass_top_rounded,
                          color: AppColors.secondaryOf(context)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Esperando que el prestador acepte tu solicitud. Mientras tanto puedes coordinar detalles por el chat interno.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _showCancelDialog(order, false, user.name),
                  icon: const Icon(Icons.close_rounded, color: AppColors.error),
                  label: const Text(
                    'Cancelar Solicitud',
                    style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                  ),
                ),
              ] else if (!isProvider && isInProgress && user != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppColors.terracottaGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () async {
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
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white),
                    label: const Text(
                      'Escanear QR para Validar Conformidad',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ] else if (isCompleted) ...[
                if (!isProvider && !ordersProv.hasReviewForOrder(order.id)) ...[
                  ElevatedButton.icon(
                    onPressed: () => ReviewOrderDialog.show(context, order),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.star_rounded, color: Color(0xFFF7B27A)),
                    label: const Text('Calificar experiencia (1 a 5 estrellas)'),
                  ),
                  const SizedBox(height: 10),
                ] else if (ordersProv.hasReviewForOrder(order.id)) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: AppColors.successSoftOf(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 17,
                          color: AppColors.successOf(context),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Calificación registrada en el comprobante y perfil',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.successOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                ElevatedButton.icon(
                  onPressed: () => _downloadReceipt(order),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('Descargar Comprobante Oficial PDF QR'),
                ),
              ] else if (isCancelled) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.errorSoftOf(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: AppColors.errorOf(context).withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    order.cancellationReason?.isNotEmpty == true
                        ? 'Motivo de cancelación: "${order.cancellationReason}"'
                        : 'Esta orden fue cancelada.',
                    style: TextStyle(
                      color: AppColors.errorOf(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(ServiceOrderStatus status) {
    Color bg;
    Color fg;
    String text;
    switch (status) {
      case ServiceOrderStatus.pendiente:
        bg = AppColors.secondarySoftOf(context);
        fg = AppColors.secondaryOf(context);
        text = '⏳ Pendiente de Aceptación';
        break;
      case ServiceOrderStatus.enProgreso:
        bg = AppColors.primarySoftOf(context);
        fg = AppColors.primaryOf(context);
        text = '🔧 En Progreso';
        break;
      case ServiceOrderStatus.completado:
        bg = AppColors.successSoftOf(context);
        fg = AppColors.successOf(context);
        text = '✓ Validado QR';
        break;
      case ServiceOrderStatus.cancelado:
        bg = AppColors.errorSoftOf(context);
        fg = AppColors.errorOf(context);
        text = '✕ Cancelado';
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  Widget _buildStepNode(String label, bool active) {
    final primaryCol = AppColors.primaryOf(context);
    return Column(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: active ? primaryCol : AppColors.elevatedOf(context),
            shape: BoxShape.circle,
            border: Border.all(
              color: active ? primaryCol : AppColors.borderOf(context),
              width: 2,
            ),
          ),
          child: Icon(
            active ? Icons.check_rounded : Icons.circle,
            size: active ? 14 : 7,
            color: active
                ? (AppColors.isDark(context) ? const Color(0xFF05181F) : Colors.white)
                : AppColors.textMutedOf(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: active
                ? AppColors.primaryInkOf(context)
                : AppColors.textMutedOf(context),
          ),
        ),
      ],
    );
  }
}
