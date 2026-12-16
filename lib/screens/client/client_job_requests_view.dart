import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/image_helper.dart';
import '../../models/job_request_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/job_requests_provider.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/brand_widgets.dart';
import '../common/order_detail_screen.dart';
import 'client_request_bids_screen.dart';
import 'create_job_request_screen.dart';

/// Vista del Cliente para gestionar sus necesidades abiertas publicadas en el mapa
/// y abrir la pantalla de comparación para elegir o denegar propuestas de prestadores.
class ClientJobRequestsView extends StatelessWidget {
  const ClientJobRequestsView({super.key});

  Future<void> _openCreateRequest(BuildContext context) async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateJobRequestScreen()),
    );
    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '¡Necesidad publicada en el mapa! Los técnicos cercanos ya pueden enviarte su precio.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _confirmCancelRequest(
    BuildContext context,
    JobRequest req,
    JobRequestsProvider jobReqProv,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '¿Retirar solicitud del mapa?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          '"${req.title}" dejará de mostrarse a los técnicos y se cerrarán las cotizaciones pendientes.',
          style: TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondaryOf(ctx),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Mantener abierta'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Sí, Retirar'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      jobReqProv.cancelRequest(req.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Solicitud retirada del mapa.')),
      );
    }
  }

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

  void _openCompareBids(BuildContext context, JobRequest req) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClientRequestBidsScreen(requestId: req.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final jobReqProv = Provider.of<JobRequestsProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final userId = auth.currentUser?.id ?? '';
    final myRequests = jobReqProv.getRequestsByClient(userId);

    return ResponsiveContent(
      maxWidth: 900,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          // Botón CTA para publicar nueva necesidad en el mapa
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: AppColors.terracottaGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.secondary.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: () => _openCreateRequest(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.add_location_alt_rounded, color: Colors.white),
              label: const Text(
                'Publicar Necesidad en el Mapa (Recibir Cotizaciones)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (myRequests.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 22),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoftOf(context),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      Icons.campaign_outlined,
                      size: 30,
                      color: AppColors.primaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Aún no has publicado necesidades abiertas',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Describe lo que necesitas y marca tu punto exacto en el mapa para que varios técnicos te envíen su precio y tú elijas cuál te conviene.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondaryOf(context),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            )
          else
            ...myRequests.map(
              (req) => _buildRequestCard(context, req, jobReqProv, ordersProv),
            ),
        ],
      ),
    );
  }

  Widget _buildRequestCard(
    BuildContext context,
    JobRequest req,
    JobRequestsProvider jobReqProv,
    OrdersProvider ordersProv,
  ) {
    final isOpen = req.status == JobRequestStatus.abierta;
    final isAssigned = req.status == JobRequestStatus.asignada;
    final catStyle =
        CategoryVisualStyle.resolve('${req.categoryId} ${req.categoryName}');
    final pendingBids =
        req.bids.where((b) => b.status == JobBidStatus.pendiente).toList()
          ..sort((a, b) => a.proposedPrice.compareTo(b.proposedPrice));
    final lowestPrice =
        pendingBids.isNotEmpty ? pendingBids.first.proposedPrice : null;

    final Color badgeBg = isOpen
        ? AppColors.primarySoftOf(context)
        : isAssigned
            ? AppColors.successSoftOf(context)
            : AppColors.errorSoftOf(context);
    final Color badgeFg = isOpen
        ? AppColors.primaryOf(context)
        : isAssigned
            ? AppColors.successOf(context)
            : AppColors.errorOf(context);
    final String badgeLabel = isOpen
        ? 'Visible en mapa (${pendingBids.length} propuestas)'
        : isAssigned
            ? '✓ Asignada · Retirada del mapa'
            : '✕ Cancelada';

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openCompareBids(context, req),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabecera estado + fecha
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badgeLabel,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: badgeFg,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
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
                            letterSpacing: 0.4,
                            color: catStyle.adaptiveAccent(context),
                          ),
                        ),
                        Text(
                          req.title,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (lowestPrice != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondarySoftOf(context),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        'Desde \$${lowestPrice.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: AppColors.secondaryOf(context),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                req.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondaryOf(context),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),

              // Ubicación exacta fijada
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.elevatedOf(context),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      size: 15,
                      color: AppColors.secondaryOf(context),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        req.addressReference.isNotEmpty
                            ? req.addressReference
                            : 'Punto exacto: ${req.latitude.toStringAsFixed(5)}, ${req.longitude.toStringAsFixed(5)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (req.photoUrl != null && req.photoUrl!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                SmartPhotoPreview(
                  source: req.photoUrl!,
                  height: 185,
                  borderRadius: 13,
                  onTap: () => _showPhotoZoom(context, req.photoUrl!),
                ),
              ],

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 11),
                child: Divider(height: 1),
              ),

              // Vista previa compacta de las propuestas recibidas
              if (pendingBids.isNotEmpty) ...[
                ...pendingBids.take(3).map(
                      (bid) => Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.elevatedOf(context),
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: AppColors.borderOf(context)),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: AppColors.primaryDark,
                                child: Text(
                                  bid.providerName.isNotEmpty
                                      ? bid.providerName[0].toUpperCase()
                                      : 'P',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      bid.providerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimaryOf(context),
                                      ),
                                    ),
                                    Text(
                                      '★ ${bid.providerRating.toStringAsFixed(1)} • ${bid.estimatedArrival}${bid.availableTime.isNotEmpty ? " • 🕐 ${bid.availableTime}" : ""}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color:
                                            AppColors.textSecondaryOf(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '\$${bid.proposedPrice.toStringAsFixed(0)} USD',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.secondaryOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                if (pendingBids.length > 3)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '+ ${pendingBids.length - 3} propuesta(s) más por revisar...',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryOf(context),
                      ),
                    ),
                  ),
              ] else if (isOpen) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppColors.elevatedOf(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Esperando cotizaciones... Cuando los técnicos envíen sus precios podrás compararlos y decidir a quién aceptar.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ),
              ],

              // Botones principales de acción
              if (isOpen)
                Row(
                  children: [
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: pendingBids.isNotEmpty
                              ? AppColors.brandGradientOf(context)
                              : null,
                          color: pendingBids.isEmpty
                              ? AppColors.elevatedOf(context)
                              : null,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () => _openCompareBids(context, req),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: pendingBids.isNotEmpty
                                ? Colors.white
                                : AppColors.textPrimaryOf(context),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: const Icon(
                            Icons.compare_arrows_rounded,
                            size: 18,
                          ),
                          label: Text(
                            pendingBids.isNotEmpty
                                ? 'Comparar y Elegir (${pendingBids.length})'
                                : 'Ver Detalle y Propuestas',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Retirar del mapa',
                      onPressed: () =>
                          _confirmCancelRequest(context, req, jobReqProv),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.errorSoftOf(context),
                        foregroundColor: AppColors.errorOf(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 19),
                    ),
                  ],
                )
              else if (isAssigned && req.linkedOrderId != null)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openCompareBids(context, req),
                        icon: const Icon(Icons.list_alt_rounded, size: 16),
                        label: const Text(
                          'Ver Ofertas',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final order =
                              ordersProv.getOrderById(req.linkedOrderId!);
                          if (order != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    OrderDetailScreen(initialOrder: order),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.forum_rounded, size: 17),
                        label: const Text(
                          'Chat y QR',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
