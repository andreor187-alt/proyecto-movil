import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/image_helper.dart';
import '../../models/job_request_model.dart';
import '../../providers/job_requests_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/brand_widgets.dart';
import '../common/order_detail_screen.dart';
import 'provider_profile_screen.dart';

enum _BidSortMode { lowestPrice, highestRating, newest }

/// Pantalla dedicada del Cliente para comparar todas las cotizaciones recibidas
/// en una necesidad específica, revisar perfiles/reseñas y decidir con confirmación
/// a qué prestador aceptar (o denegar propuestas y seguir esperando más ofertas).
class ClientRequestBidsScreen extends StatefulWidget {
  final String requestId;

  const ClientRequestBidsScreen({
    super.key,
    required this.requestId,
  });

  @override
  State<ClientRequestBidsScreen> createState() => _ClientRequestBidsScreenState();
}

class _ClientRequestBidsScreenState extends State<ClientRequestBidsScreen> {
  _BidSortMode _sortMode = _BidSortMode.lowestPrice;

  void _showPhotoZoom(BuildContext context, String url) {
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
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: buildSmartImage(
                    url,
                    height: 320,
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

  Future<void> _confirmAcceptBid({
    required JobRequest req,
    required JobBid bid,
    required JobRequestsProvider jobReqProv,
    required OrdersProvider ordersProv,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.successSoftOf(dialogCtx),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.handshake_rounded,
                  color: AppColors.successOf(dialogCtx),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Confirmar Propuesta',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Deseas aceptar la oferta de ${bid.providerName}?',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimaryOf(dialogCtx),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.elevatedOf(dialogCtx),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderOf(dialogCtx)),
                ),
                child: Column(
                  children: [
                    _summaryRow(
                      dialogCtx,
                      label: 'Técnico elegido',
                      value:
                          '${bid.providerName} (★ ${bid.providerRating.toStringAsFixed(1)})',
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      dialogCtx,
                      label: 'Precio acordado',
                      value: '\$${bid.proposedPrice.toStringAsFixed(2)} USD',
                      highlight: true,
                    ),
                    const SizedBox(height: 6),
                    _summaryRow(
                      dialogCtx,
                      label: 'Llegada estimada',
                      value: bid.estimatedArrival,
                    ),
                    if (bid.availableTime.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _summaryRow(
                        dialogCtx,
                        label: 'Horario disponible',
                        value: bid.availableTime,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Al confirmar, tu necesidad desaparecerá automáticamente del mapa, se cerrarán las demás propuestas y se habilitará el Chat y Pase QR con este técnico.',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.38,
                  color: AppColors.textSecondaryOf(dialogCtx),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Seguir comparando'),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(dialogCtx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.check_circle_rounded, size: 18),
              label: const Text('Sí, Aceptar Trabajo'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final competingBids = req.bids
        .where((b) => b.id != bid.id && b.status == JobBidStatus.pendiente)
        .toList();

    final order = jobReqProv.acceptBid(
      requestId: req.id,
      bidId: bid.id,
      ordersProvider: ordersProv,
    );
    if (order == null) return;

    notifProv.addNotification(
      targetUserId: bid.providerId,
      title: '¡Trabajo en curso! Cotización aceptada',
      message:
          '${req.clientName} eligió tu oferta de \$${bid.proposedPrice.toStringAsFixed(0)} USD${bid.availableTime.isNotEmpty ? " (hora: ${bid.availableTime})" : ""} para "${req.title}". Ya está en curso.',
      type: 'order',
      relatedId: order.id,
    );

    notifProv.addNotification(
      targetUserId: req.clientId,
      title: 'Trabajo en curso con ${bid.providerName}',
      message:
          'Acordaste "${req.title}" por \$${bid.proposedPrice.toStringAsFixed(0)} USD. Recuerda validar el Pase QR al finalizar.',
      type: 'order',
      relatedId: order.id,
    );

    for (final other in competingBids) {
      notifProv.addNotification(
        targetUserId: other.providerId,
        title: 'Solicitud ya asignada',
        message:
            'La necesidad "${req.title}" ya fue asignada a otro técnico y se retiró del mapa.',
        type: 'system',
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '¡Aceptaste a ${bid.providerName} por \$${bid.proposedPrice.toStringAsFixed(0)} USD! La solicitud ya desapareció del mapa.',
        ),
        backgroundColor: AppColors.success,
      ),
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(initialOrder: order),
      ),
    );
  }

  Future<void> _confirmDenyBid({
    required JobRequest req,
    required JobBid bid,
    required JobRequestsProvider jobReqProv,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text(
          '¿Denegar esta propuesta?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Se notificará a ${bid.providerName} que su cotización de \$${bid.proposedPrice.toStringAsFixed(0)} USD no fue elegida. Tu necesidad seguirá abierta en el mapa para recibir más ofertas.',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: AppColors.textSecondaryOf(dialogCtx),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Sí, Denegar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    jobReqProv.denyBid(requestId: req.id, bidId: bid.id);
    notifProv.addNotification(
      targetUserId: bid.providerId,
      title: 'Oferta no fue elegida',
      message:
          '${req.clientName} denegó tu cotización de \$${bid.proposedPrice.toStringAsFixed(0)} para "${req.title}". Puedes enviar una nueva propuesta si sigue abierta.',
      type: 'job_request',
      relatedId: req.id,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Propuesta denegada. Tu necesidad sigue abierta en el mapa.'),
      ),
    );
  }

  Widget _summaryRow(
    BuildContext context, {
    required String label,
    required String value,
    bool highlight = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondaryOf(context),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: highlight ? 14 : 12,
              fontWeight: FontWeight.w800,
              color: highlight
                  ? AppColors.secondaryOf(context)
                  : AppColors.textPrimaryOf(context),
            ),
          ),
        ),
      ],
    );
  }

  List<JobBid> _sortBids(List<JobBid> bids) {
    final sorted = List<JobBid>.from(bids);
    sorted.sort((a, b) {
      // Primero aceptadas, luego pendientes, luego rechazadas/cerradas
      int statusRank(JobBidStatus s) {
        switch (s) {
          case JobBidStatus.aceptada:
            return 0;
          case JobBidStatus.pendiente:
            return 1;
          case JobBidStatus.rechazada:
            return 2;
          case JobBidStatus.cerrada:
            return 3;
        }
      }

      final r = statusRank(a.status).compareTo(statusRank(b.status));
      if (r != 0) return r;

      switch (_sortMode) {
        case _BidSortMode.lowestPrice:
          return a.proposedPrice.compareTo(b.proposedPrice);
        case _BidSortMode.highestRating:
          return b.providerRating.compareTo(a.providerRating);
        case _BidSortMode.newest:
          return b.createdAt.compareTo(a.createdAt);
      }
    });
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final jobReqProv = Provider.of<JobRequestsProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final req = jobReqProv.getRequestById(widget.requestId);

    if (req == null) {
      return Scaffold(
        appBar: const BrandGradientAppBar(
          title: 'Propuestas Recibidas',
          showLogo: false,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Esta solicitud ya no se encuentra disponible.',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ),
        ),
      );
    }

    final isOpen = req.status == JobRequestStatus.abierta;
    final isAssigned = req.status == JobRequestStatus.asignada;
    final catStyle =
        CategoryVisualStyle.resolve('${req.categoryId} ${req.categoryName}');
    final pendingBids =
        req.bids.where((b) => b.status == JobBidStatus.pendiente).toList();
    final sortedBids = _sortBids(req.bids);

    double? minPrice;
    double? maxPrice;
    double? bestRating;
    if (pendingBids.isNotEmpty) {
      minPrice = pendingBids
          .map((b) => b.proposedPrice)
          .reduce((a, b) => a < b ? a : b);
      maxPrice = pendingBids
          .map((b) => b.proposedPrice)
          .reduce((a, b) => a > b ? a : b);
      bestRating = pendingBids
          .map((b) => b.providerRating)
          .reduce((a, b) => a > b ? a : b);
    }

    return Scaffold(
      appBar: BrandGradientAppBar(
        title: 'Comparar Propuestas',
        subtitle: isOpen
            ? '${pendingBids.length} oferta(s) por decidir • Tú eliges'
            : isAssigned
                ? 'Trabajo asignado • Retirado del mapa'
                : 'Solicitud cancelada',
        showLogo: false,
      ),
      body: ResponsiveContent(
        maxWidth: 900,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
          children: [
            // Resumen de la necesidad del cliente
            Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isOpen
                                ? AppColors.primarySoftOf(context)
                                : isAssigned
                                    ? AppColors.successSoftOf(context)
                                    : AppColors.errorSoftOf(context),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            isOpen
                                ? '📍 Visible en mapa · Esperando tu elección'
                                : isAssigned
                                    ? '✓ Asignada · Retirada del mapa'
                                    : '✕ Cancelada',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: isOpen
                                  ? AppColors.primaryOf(context)
                                  : isAssigned
                                      ? AppColors.successOf(context)
                                      : AppColors.errorOf(context),
                            ),
                          ),
                        ),
                        Text(
                          DateFormat('dd/MM/yyyy').format(req.scheduledDate),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: catStyle.adaptiveSoftBg(context),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            catStyle.icon,
                            size: 19,
                            color: catStyle.adaptiveAccent(context),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                req.categoryName.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: catStyle.adaptiveAccent(context),
                                ),
                              ),
                              Text(
                                req.title,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimaryOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      req.description,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.38,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          size: 15,
                          color: AppColors.secondaryOf(context),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            req.addressReference.isNotEmpty
                                ? req.addressReference
                                : 'Punto exacto (${req.latitude.toStringAsFixed(5)}, ${req.longitude.toStringAsFixed(5)})',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (req.photoUrl != null &&
                        req.photoUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SmartPhotoPreview(
                        source: req.photoUrl!,
                        height: 190,
                        borderRadius: 13,
                        onTap: () => _showPhotoZoom(context, req.photoUrl!),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Guía interactiva de comparación
            if (isOpen)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primarySoftOf(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primaryOf(context).withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.compare_arrows_rounded,
                      size: 20,
                      color: AppColors.primaryOf(context),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        pendingBids.length >= 2
                            ? 'Tienes ${pendingBids.length} ofertas entre \$${minPrice!.toStringAsFixed(0)} y \$${maxPrice!.toStringAsFixed(0)} USD. Compara precios, perfiles y reseñas antes de aceptar.'
                            : pendingBids.length == 1
                                ? 'Recibiste 1 oferta por \$${minPrice!.toStringAsFixed(0)} USD. Puedes aceptarla ahora, denegarla o esperar a que más técnicos te coticen.'
                                : 'Tu necesidad sigue activa en el mapa. Cuando los técnicos envíen sus precios, podrás compararlos aquí y elegir al que más te convenga.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Barra de ordenamiento para comparar propuestas
            if (req.bids.length >= 2) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Text(
                      'Ordenar por:',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _sortChip(
                      label: 'Menor precio',
                      icon: Icons.attach_money_rounded,
                      mode: _BidSortMode.lowestPrice,
                    ),
                    const SizedBox(width: 6),
                    _sortChip(
                      label: 'Mejor ★',
                      icon: Icons.star_rounded,
                      mode: _BidSortMode.highestRating,
                    ),
                    const SizedBox(width: 6),
                    _sortChip(
                      label: 'Más reciente',
                      icon: Icons.schedule_rounded,
                      mode: _BidSortMode.newest,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Listado de ofertas de prestadores
            if (sortedBids.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.hourglass_top_rounded,
                      size: 36,
                      color: AppColors.primaryOf(context),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Esperando propuestas de técnicos...',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Los prestadores cercanos ya ven tu ubicación exacta en el mapa. Te avisaremos en cuanto llegue una cotización.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...sortedBids.map((bid) {
                final isBestPrice = pendingBids.length >= 2 &&
                    bid.status == JobBidStatus.pendiente &&
                    minPrice != null &&
                    bid.proposedPrice == minPrice;
                final isTopRated = pendingBids.length >= 2 &&
                    bid.status == JobBidStatus.pendiente &&
                    bestRating != null &&
                    bid.providerRating == bestRating;
                final reviewCount =
                    ordersProv.getReviewsForProvider(bid.providerId).length;

                return _buildProposalCard(
                  context,
                  req: req,
                  bid: bid,
                  reviewCount: reviewCount,
                  isBestPrice: isBestPrice,
                  isTopRated: isTopRated,
                  jobReqProv: jobReqProv,
                  ordersProv: ordersProv,
                );
              }),

            // Botón directo a la orden si ya fue asignada
            if (isAssigned && req.linkedOrderId != null) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    final order = ordersProv.getOrderById(req.linkedOrderId!);
                    if (order != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OrderDetailScreen(initialOrder: order),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.forum_rounded, size: 18),
                  label: const Text('Ir al Trabajo Aceptado (Chat y Pase QR)'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sortChip({
    required String label,
    required IconData icon,
    required _BidSortMode mode,
  }) {
    final selected = _sortMode == mode;
    final isDark = AppColors.isDark(context);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => setState(() => _sortMode = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
              : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
                : AppColors.borderOf(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected
                  ? (isDark ? const Color(0xFF05181F) : Colors.white)
                  : AppColors.textSecondaryOf(context),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: selected
                    ? (isDark ? const Color(0xFF05181F) : Colors.white)
                    : AppColors.textPrimaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProposalCard(
    BuildContext context, {
    required JobRequest req,
    required JobBid bid,
    required int reviewCount,
    required bool isBestPrice,
    required bool isTopRated,
    required JobRequestsProvider jobReqProv,
    required OrdersProvider ordersProv,
  }) {
    final isAccepted = bid.status == JobBidStatus.aceptada;
    final isRejected = bid.status == JobBidStatus.rechazada;
    final isClosed = bid.status == JobBidStatus.cerrada;
    final canDecide = req.status == JobRequestStatus.abierta &&
        bid.status == JobBidStatus.pendiente;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isAccepted
              ? AppColors.successOf(context)
              : isBestPrice
                  ? AppColors.secondaryOf(context).withValues(alpha: 0.65)
                  : AppColors.borderOf(context),
          width: (isAccepted || isBestPrice) ? 1.6 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isBestPrice || isTopRated) ...[
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (isBestPrice)
                    _highlightPill(
                      context,
                      label: '💰 Mejor precio',
                      bg: AppColors.secondarySoftOf(context),
                      fg: AppColors.secondaryOf(context),
                    ),
                  if (isTopRated)
                    _highlightPill(
                      context,
                      label: '★ Mejor calificado',
                      bg: AppColors.primarySoftOf(context),
                      fg: AppColors.primaryOf(context),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 21,
                  backgroundColor: AppColors.primaryDark,
                  child: Text(
                    bid.providerName.isNotEmpty
                        ? bid.providerName[0].toUpperCase()
                        : 'P',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              bid.providerName,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(context),
                              ),
                            ),
                          ),
                          if (bid.providerIsVerified) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoftOf(context),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '✓ C.I.',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryOf(context),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '★ ${bid.providerRating.toStringAsFixed(1)} ($reviewCount reseñas) • ⏱ ${bid.estimatedArrival}${bid.availableTime.isNotEmpty ? " • 🕐 Hora: ${bid.availableTime}" : ""}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySoftOf(context),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '\$${bid.proposedPrice.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                          color: AppColors.secondaryOf(context),
                        ),
                      ),
                      Text(
                        'USD',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppColors.secondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (bid.message.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.elevatedOf(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '"${bid.message}"',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    height: 1.35,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 8),
            // Enlace claro para revisar perfil, portafolio y reseñas del técnico antes de decidir
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProviderProfileScreen(
                        providerId: bid.providerId,
                        providerName: bid.providerName,
                        providerPhone: bid.providerPhone,
                        providerRating: bid.providerRating,
                        providerIsVerified: bid.providerIsVerified,
                      ),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                ),
                icon: const Icon(Icons.person_search_rounded, size: 16),
                label: const Text(
                  'Ver perfil, portafolio y reseñas',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),

            const SizedBox(height: 6),
            if (canDecide)
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmDenyBid(
                        req: req,
                        bid: bid,
                        jobReqProv: jobReqProv,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.errorOf(context),
                        side: BorderSide(
                          color:
                              AppColors.errorOf(context).withValues(alpha: 0.6),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text(
                        'Denegar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: ElevatedButton.icon(
                      onPressed: () => _confirmAcceptBid(
                        req: req,
                        bid: bid,
                        jobReqProv: jobReqProv,
                        ordersProv: ordersProv,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                      label: Text(
                        'Elegir (\$${bid.proposedPrice.toStringAsFixed(0)})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else if (isAccepted)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.successSoftOf(context),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  '✓ Propuesta elegida por ti • Trabajo activo con Chat y QR',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.successOf(context),
                  ),
                ),
              )
            else if (isRejected)
              Text(
                '✕ Propuesta denegada por ti',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.errorOf(context),
                ),
              )
            else if (isClosed)
              Text(
                'Cerrada automáticamente al elegir otro prestador',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textMutedOf(context),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _highlightPill(
    BuildContext context, {
    required String label,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}
