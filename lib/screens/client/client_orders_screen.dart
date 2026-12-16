import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/direct_launcher.dart';
import '../../core/utils/image_helper.dart';
import '../../models/job_request_model.dart';
import '../../models/service_order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/job_requests_provider.dart';
import '../../providers/orders_provider.dart';
import '../../services/qr_receipt_pdf_service.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/review_order_dialog.dart';
import '../common/order_chat_screen.dart';
import '../common/order_detail_screen.dart';
import '../qr/qr_scanner_screen.dart';
import 'client_job_requests_view.dart';
import 'provider_profile_screen.dart';

class ClientOrdersScreen extends StatefulWidget {
  final ValueNotifier<int>? tabSelectionNotifier;

  const ClientOrdersScreen({
    super.key,
    this.tabSelectionNotifier,
  });

  @override
  State<ClientOrdersScreen> createState() => _ClientOrdersScreenState();
}

class _ClientOrdersScreenState extends State<ClientOrdersScreen> {
  // 0 = En Curso (pendiente + enProgreso), 1 = Validados QR (completado), 2 = Cancelados, 3 = Cotizaciones
  int _selectedFilterTab = 0;

  @override
  void initState() {
    super.initState();
    widget.tabSelectionNotifier?.addListener(_onExternalTabChange);
  }

  @override
  void didUpdateWidget(covariant ClientOrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabSelectionNotifier != widget.tabSelectionNotifier) {
      oldWidget.tabSelectionNotifier?.removeListener(_onExternalTabChange);
      widget.tabSelectionNotifier?.addListener(_onExternalTabChange);
    }
  }

  @override
  void dispose() {
    widget.tabSelectionNotifier?.removeListener(_onExternalTabChange);
    super.dispose();
  }

  void _onExternalTabChange() {
    final target = widget.tabSelectionNotifier?.value;
    if (target != null && target != _selectedFilterTab && mounted) {
      setState(() => _selectedFilterTab = target);
    }
  }

  void _openReviewDialog(ServiceOrder order) {
    ReviewOrderDialog.show(context, order);
  }

  void _scanQr(ServiceOrder order) async {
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

    if (scanned == true && mounted) {
      final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
      if (!ordersProv.hasReviewForOrder(order.id)) {
        _openReviewDialog(order);
      }
    }
  }

  Future<void> _exportOrderReceipt(ServiceOrder order) async {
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
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo generar el comprobante PDF: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _showCancelOrderDialog(ServiceOrder order) {
    final reasonController = TextEditingController();
    bool isCancelling = false;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Cancelar Pedido',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '¿Estás seguro de cancelar el servicio "${order.offerTitle}" acordado con ${order.providerName}?',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Indica el motivo de la cancelación (se notificará al prestador):',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reasonController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Ej. Inconveniente de horario / Ya no requiero el servicio',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isCancelling ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Volver'),
                ),
                ElevatedButton(
                  onPressed: isCancelling
                      ? null
                      : () async {
                          final reason = reasonController.text.trim();
                          if (reason.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Por favor escribe el motivo de la cancelación.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            isCancelling = true;
                          });

                          final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
                          final auth = Provider.of<AuthProvider>(context, listen: false);
                          final clientName = auth.currentUser?.name ?? order.clientName;

                          final ok = await ordersProv.cancelOrder(
                            orderId: order.id,
                            reason: reason,
                            cancelledByName: clientName,
                            isCancelledByClient: true,
                          );

                          if (!mounted) return;
                          if (dialogCtx.mounted) {
                            Navigator.pop(dialogCtx);
                          }

                          if (ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Row(
                                  children: [
                                    Icon(Icons.check_circle, color: Colors.white),
                                    SizedBox(width: 8),
                                    Text('Pedido cancelado y prestador notificado.'),
                                  ],
                                ),
                                backgroundColor: AppColors.warning,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  child: isCancelling
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Confirmar Cancelación'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final userId = auth.currentUser?.id ?? '';
    final jobReqProv = Provider.of<JobRequestsProvider>(context);
    final myOrders = ordersProv.getOrdersByClient(userId);
    final myOpenRequests = jobReqProv
        .getRequestsByClient(userId)
        .where((r) => r.status == JobRequestStatus.abierta)
        .toList();
    final totalPendingBids = myOpenRequests.fold<int>(
      0,
      (sum, r) => sum + r.pendingBidsCount,
    );

    final activeOrders = myOrders
        .where((o) =>
            o.status == ServiceOrderStatus.pendiente ||
            o.status == ServiceOrderStatus.enProgreso)
        .toList();
    final completedOrders = myOrders
        .where((o) => o.status == ServiceOrderStatus.completado)
        .toList();
    final cancelledOrders = myOrders
        .where((o) => o.status == ServiceOrderStatus.cancelado)
        .toList();

    final List<ServiceOrder> displayedOrders = _selectedFilterTab == 0
        ? activeOrders
        : _selectedFilterTab == 1
            ? completedOrders
            : cancelledOrders;

    // Rendered directly without nested Scaffold/AppBar (eliminates double AppBar bug!)
    return ColoredBox(
      color: AppColors.bgOf(context),
      child: Column(
        children: [
          // Bandeja moderna segmentada con íconos y contadores (Cotiz. / En Curso / QR / Cancelados)
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              border: Border(
                bottom: BorderSide(color: AppColors.borderOf(context)),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: ResponsiveContent(
              maxWidth: 900,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.elevatedOf(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Row(
                  children: [
                    _buildTabPill(
                      index: 3,
                      icon: Icons.local_offer_rounded,
                      label: 'Cotizaciones',
                      count: totalPendingBids > 0
                          ? totalPendingBids
                          : myOpenRequests.length,
                      accentColor: AppColors.secondaryOf(context),
                      highlightCount: totalPendingBids > 0,
                    ),
                    const SizedBox(width: 4),
                    _buildTabPill(
                      index: 0,
                      icon: Icons.engineering_rounded,
                      label: 'En Curso',
                      count: activeOrders.length,
                      accentColor: AppColors.primaryOf(context),
                    ),
                    const SizedBox(width: 4),
                    _buildTabPill(
                      index: 1,
                      icon: Icons.qr_code_2_rounded,
                      label: 'Validados',
                      count: completedOrders.length,
                      accentColor: AppColors.successOf(context),
                    ),
                    const SizedBox(width: 4),
                    _buildTabPill(
                      index: 2,
                      icon: Icons.cancel_outlined,
                      label: 'Cancel.',
                      count: cancelledOrders.length,
                      accentColor: AppColors.errorOf(context),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Expanded(
            child: _selectedFilterTab == 3
                ? const ClientJobRequestsView()
                : displayedOrders.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceOf(context),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.borderOf(context)),
                            ),
                            child: Icon(
                              Icons.assignment_outlined,
                              size: 32,
                              color: AppColors.primaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _selectedFilterTab == 0
                                ? 'No tienes trabajos en curso'
                                : _selectedFilterTab == 1
                                    ? 'Aún no tienes obras validadas con QR'
                                    : 'No tienes pedidos cancelados',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Explora los servicios en el mapa de Riobamba y valida la conformidad escaneando el código QR del técnico.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ResponsiveContent(
                    maxWidth: 900,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      itemCount: displayedOrders.length,
                      itemBuilder: (context, index) {
                        return _buildOrderCard(displayedOrders[index]);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPill({
    required int index,
    required IconData icon,
    required String label,
    required int count,
    required Color accentColor,
    bool highlightCount = false,
  }) {
    final active = _selectedFilterTab == index;
    final isDark = AppColors.isDark(context);
    final isCompact = MediaQuery.of(context).size.width < 430;
    final activeBg = isDark ? AppColors.darkPrimary : AppColors.primaryDark;
    final activeFg = isDark ? const Color(0xFF05181F) : Colors.white;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _selectedFilterTab = index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 4 : 8,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              color: active ? activeBg : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: activeBg.withValues(alpha: 0.28),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: isCompact ? 14 : 15,
                  color: active ? activeFg : accentColor,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    isCompact && label.length > 8
                        ? '${label.substring(0, 5)}.'
                        : label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isCompact ? 10.5 : 11.5,
                      fontWeight: FontWeight.w800,
                      color: active ? activeFg : AppColors.textPrimaryOf(context),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: active
                        ? (isDark
                            ? const Color(0xFF05181F).withValues(alpha: 0.18)
                            : Colors.white.withValues(alpha: 0.22))
                        : highlightCount
                            ? AppColors.secondary
                            : AppColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: active
                          ? activeFg
                          : highlightCount
                              ? Colors.white
                              : AppColors.textSecondaryOf(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrderCard(ServiceOrder order) {
    Color statusColor;
    Color statusBg;
    String statusText;
    IconData statusIcon;

    switch (order.status) {
      case ServiceOrderStatus.pendiente:
        statusColor = AppColors.warningOf(context);
        statusBg = AppColors.secondarySoftOf(context);
        statusText = 'Pendiente de Inicio';
        statusIcon = Icons.hourglass_top_rounded;
        break;
      case ServiceOrderStatus.enProgreso:
        statusColor = AppColors.primaryOf(context);
        statusBg = AppColors.primarySoftOf(context);
        statusText = 'En Ejecución';
        statusIcon = Icons.engineering_rounded;
        break;
      case ServiceOrderStatus.completado:
        statusColor = AppColors.successOf(context);
        statusBg = AppColors.successSoftOf(context);
        statusText = 'Validado con QR';
        statusIcon = Icons.verified_rounded;
        break;
      case ServiceOrderStatus.cancelado:
        statusColor = AppColors.errorOf(context);
        statusBg = AppColors.errorSoftOf(context);
        statusText = 'Cancelado';
        statusIcon = Icons.cancel_outlined;
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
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
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // Status Pill & Scheduled Date
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 13, color: statusColor),
                      const SizedBox(width: 5),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.event_rounded, size: 13, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat('dd/MM/yyyy').format(order.scheduledDate),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),

            Text(
              order.offerTitle,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              order.categoryName,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondaryOf(context)),
            ),
            const SizedBox(height: 10),

            // Tappable Technician Strip with Terracotta Price
            InkWell(
              onTap: () {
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
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.elevatedOf(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: AppColors.primaryDark,
                      child: Text(
                        order.providerName.isNotEmpty
                            ? order.providerName[0].toUpperCase()
                            : 'P',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.providerName,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                          Text(
                            '${order.providerPhone} • Ver perfil',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.primaryOf(context),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          order.hasFinalSettlement ? 'Valor final' : 'Mín. ref.',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.textMutedOf(context),
                          ),
                        ),
                        Text(
                          '\$${order.effectivePrice.toStringAsFixed(order.effectivePrice == order.effectivePrice.roundToDouble() ? 0 : 2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: AppColors.secondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if ((order.serviceSummary != null && order.serviceSummary!.trim().isNotEmpty) ||
                (order.problemPhotoUrl != null && order.problemPhotoUrl!.trim().isNotEmpty)) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.primarySoftOf(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primaryOf(context).withValues(alpha: 0.28),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.description_outlined,
                            size: 14, color: AppColors.primaryInkOf(context)),
                        const SizedBox(width: 5),
                        Text(
                          'RESUMEN SOLICITADO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: AppColors.primaryInkOf(context),
                          ),
                        ),
                      ],
                    ),
                    if (order.serviceSummary != null &&
                        order.serviceSummary!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        order.serviceSummary!,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textPrimaryOf(context),
                          height: 1.35,
                        ),
                      ),
                    ],
                    if (order.problemPhotoUrl != null &&
                        order.problemPhotoUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SmartPhotoPreview(
                        source: order.problemPhotoUrl!,
                        height: 175,
                        borderRadius: 11,
                        showZoomBadge: false,
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),

            // Tactile Communication Row (In-App Chat + Phone Call)
            Row(
              children: [
                Expanded(
                  child: Material(
                    color: AppColors.primarySoftOf(context),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderChatScreen(order: order),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.forum_rounded,
                                size: 16, color: AppColors.primaryOf(context)),
                            const SizedBox(width: 6),
                            Text(
                              'Chat en la App',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Material(
                    color: AppColors.isDark(context)
                        ? AppColors.darkElevated
                        : AppColors.primaryDark.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        DirectLauncher.makePhoneCall(
                          context: context,
                          phoneNumber: order.providerPhone,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.phone_in_talk_rounded,
                                size: 15, color: AppColors.primaryInkOf(context)),
                            const SizedBox(width: 5),
                            Text(
                              'Llamar',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryInkOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (order.status == ServiceOrderStatus.enProgreso ||
                    order.status == ServiceOrderStatus.pendiente) ...[
                  const SizedBox(width: 8),
                  Material(
                    color: AppColors.errorSoftOf(context),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _showCancelOrderDialog(order),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        child: Icon(Icons.close_rounded,
                            size: 17, color: AppColors.errorOf(context)),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            // Status-specific Primary Action
            if (order.status == ServiceOrderStatus.pendiente) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.secondarySoftOf(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.hourglass_top_rounded,
                        size: 16, color: AppColors.secondaryOf(context)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Solicitud enviada. Esperando que el prestador acepte el trabajo.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.secondaryOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (order.status == ServiceOrderStatus.enProgreso) ...[
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.terracottaGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ElevatedButton.icon(
                  onPressed: () => _scanQr(order),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    minimumSize: const Size.fromHeight(44),
                  ),
                  icon: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 19),
                  label: const Text(
                    'Escanear QR para Validar Obra',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ] else if (order.status == ServiceOrderStatus.cancelado) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.errorSoftOf(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.errorOf(context).withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  order.cancellationReason != null && order.cancellationReason!.isNotEmpty
                      ? 'Motivo: "${order.cancellationReason}"'
                      : 'Servicio cancelado.',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontStyle: FontStyle.italic,
                    color: AppColors.errorOf(context),
                  ),
                ),
              ),
            ] else if (order.status == ServiceOrderStatus.completado) ...[
              const SizedBox(height: 10),
              if (!Provider.of<OrdersProvider>(context).hasReviewForOrder(order.id))
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openReviewDialog(order),
                    icon: const Icon(Icons.star_rounded, color: Color(0xFFF7B27A), size: 18),
                    label: const Text('Calificar experiencia (1 a 5 estrellas)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.successSoftOf(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_rounded,
                          size: 16, color: AppColors.successOf(context)),
                      const SizedBox(width: 6),
                      Text(
                        '¡Trabajo calificado con éxito!',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.successOf(context),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _exportOrderReceipt(order),
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 17, color: AppColors.secondary),
                  label: const Text(
                    'Descargar Comprobante PDF QR',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.secondary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.secondary.withValues(alpha: 0.45)),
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
}
