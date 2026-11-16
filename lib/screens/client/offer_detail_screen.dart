import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/direct_launcher.dart';
import '../../services/location_service.dart';
import '../../models/service_offer_model.dart';
import '../../models/report_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/orders_provider.dart';
import 'report_modal_sheet.dart';
import '../../widgets/star_rating_widget.dart';

class OfferDetailScreen extends StatefulWidget {
  final ServiceOffer offer;

  const OfferDetailScreen({super.key, required this.offer});

  @override
  State<OfferDetailScreen> createState() => _OfferDetailScreenState();
}

class _OfferDetailScreenState extends State<OfferDetailScreen> {
  void _openRequestDialog() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debes iniciar sesión para solicitar un servicio.')),
      );
      return;
    }

    final priceController = TextEditingController(
      text: widget.offer.priceRef.toStringAsFixed(0),
    );
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Solicitar Servicio Ocasional'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.offer.title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Prestador: ${widget.offer.providerName}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: priceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Precio Referencial Acordado (\$)',
                        prefixText: '\$ ',
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Fecha y Horario Estimado:',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(
                        DateFormat('dd/MM/yyyy').format(selectedDate),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 90)),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            selectedDate = picked;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, size: 20, color: Colors.orange),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Al finalizar la labor deberás escanear el código QR del prestador para validar conformidad.',
                              style: TextStyle(fontSize: 11, color: Colors.black87),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final price = double.tryParse(priceController.text) ?? widget.offer.priceRef;
                    final ordersProv = Provider.of<OrdersProvider>(context, listen: false);

                    ordersProv.requestService(
                      offerId: widget.offer.id,
                      offerTitle: widget.offer.title,
                      categoryName: widget.offer.categoryName,
                      clientId: user.id,
                      clientName: user.name,
                      providerId: widget.offer.providerId,
                      providerName: widget.offer.providerName,
                      providerPhone: widget.offer.providerPhone,
                      agreedPrice: price,
                      scheduledDate: selectedDate,
                    );

                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('¡Servicio solicitado! Puedes revisarlo en la pestaña "Mis Solicitudes".'),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  },
                  child: const Text('Confirmar Solicitud'),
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
    final offer = widget.offer;
    final ordersProv = Provider.of<OrdersProvider>(context);
    final providerReviews = ordersProv.getReviewsForProvider(offer.providerId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle de la Oferta'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flag_outlined),
            tooltip: 'Reportar Publicación',
            onPressed: () {
              ReportModalSheet.show(
                context,
                targetType: ReportTargetType.publicacion,
                targetId: offer.id,
                targetTitle: offer.title,
                targetUserId: offer.providerId,
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category & Price Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    offer.categoryName,
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade300),
                  ),
                  child: Text(
                    'Ref. \$${offer.priceRef.toStringAsFixed(0)}',
                    style: TextStyle(
                      color: Colors.green.shade800,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Title
            Text(
              offer.title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),

            // Subcategory chip
            Chip(
              avatar: const Icon(Icons.check_circle_outline, size: 16, color: AppColors.primary),
              label: Text(offer.subcategory, style: const TextStyle(fontSize: 12)),
              backgroundColor: Colors.grey.shade100,
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: 14),

            // Location and Hours
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.redAccent, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ubicación en Riobamba:',
                              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                            Builder(
                              builder: (ctx) {
                                final loc = Provider.of<LocationService>(context);
                                final dist = loc.calculateDistanceTo(offer.latitude, offer.longitude);
                                final formatted = loc.formatDistance(dist);
                                return Text(
                                  formatted.isNotEmpty
                                      ? '${offer.sectorName} (a $formatted de ti)'
                                      : offer.sectorName,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.schedule, color: AppColors.primary, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Horario y Disponibilidad:',
                              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                            Text(
                              offer.schedule,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Description
            const Text(
              'Descripción de la Oferta / Servicio',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              offer.description,
              style: const TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 22),

            // Provider Profile Card
            const Text(
              'Prestador del Servicio',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.primaryLight,
                    child: Text(
                      offer.providerName.isNotEmpty ? offer.providerName[0] : 'P',
                      style: const TextStyle(
                        fontSize: 20,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                offer.providerName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (offer.providerIsVerified) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.verified, color: Colors.blue, size: 18),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            StarRatingWidget(rating: offer.providerRating, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              offer.providerRating.toStringAsFixed(1),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        if (offer.providerIsVerified)
                          const Text(
                            'Identidad Certificada con Cédula',
                            style: TextStyle(
                              color: Colors.blue,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Direct Communication Buttons (WhatsApp + Call)
            const Text(
              'Contacto Directo (Sin intermediarios)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      DirectLauncher.openWhatsApp(
                        context: context,
                        phoneNumber: offer.providerPhone,
                        message:
                            'Hola ${offer.providerName}, estoy interesado en tu oferta "${offer.title}" de FleaMarket Riobamba. ¿Tienes disponibilidad?',
                      );
                    },
                    icon: const Icon(Icons.chat, color: Colors.white),
                    label: const Text('WhatsApp'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      DirectLauncher.makePhoneCall(
                        context: context,
                        phoneNumber: offer.providerPhone,
                      );
                    },
                    icon: const Icon(Icons.phone, color: Colors.white),
                    label: const Text('Llamar'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Request service button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openRequestDialog,
                icon: const Icon(Icons.handshake_outlined),
                label: const Text('Acordar y Solicitar Servicio Ocasional'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Reviews Section
            Text(
              'Reseñas de Clientes Previos (${providerReviews.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            if (providerReviews.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Este trabajador aún no tiene reseñas registradas.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              )
            else
              ...providerReviews.map((rev) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            rev.clientName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          StarRatingWidget(rating: rev.rating, size: 14),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rev.comment,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
