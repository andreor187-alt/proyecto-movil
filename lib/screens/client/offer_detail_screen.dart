import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/direct_launcher.dart';
import '../../core/utils/image_helper.dart';
import '../../models/report_model.dart';
import '../../models/service_offer_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/orders_provider.dart';
import '../../services/content_moderation_service.dart';
import '../../services/location_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/location_picker_sheet.dart';
import '../../widgets/reviews_summary_card.dart';
import '../../widgets/star_rating_widget.dart';
import '../common/order_chat_screen.dart';
import 'provider_profile_screen.dart';
import 'report_modal_sheet.dart';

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
    final summaryController = TextEditingController();
    String? summaryError;
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    XFile? selectedProblemPhoto;
    Uint8List? selectedPhotoPreviewBytes;
    PickedWorkLocation? selectedWorkLocation;
    bool isSubmitting = false;
    final bool isDesktop = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> pickProblemPhoto(ImageSource source) async {
              try {
                final picked = await StorageService().pickImage(source: source);
                if (picked == null) return;
                final previewBytes = await picked.readAsBytes();
                if (!dialogContext.mounted) return;
                setDialogState(() {
                  selectedProblemPhoto = picked;
                  selectedPhotoPreviewBytes = previewBytes;
                });
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('No se pudo cargar la foto: $e'),
                    backgroundColor: AppColors.error,
                  ),
                );
              }
            }

            return AlertDialog(
              title: const Text(
                'Solicitar Servicio Ocasional',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.offer.title,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Prestador: ${widget.offer.providerName}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: summaryController,
                      maxLines: 3,
                      maxLength: 280,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) {
                        if (summaryError != null) {
                          setDialogState(() => summaryError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Resumen del trabajo que requieres *',
                        hintText:
                            'Ej. Cambiar 2 tomacorrientes en la cocina y revisar cortocircuito. Sector ESPOCH, disponible desde las 15:00.',
                        alignLabelWithHint: true,
                        errorText: summaryError,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Foto opcional del problema (fuga, tablero, avería)
                    const Text(
                      'Foto del problema (opcional):',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    if (selectedPhotoPreviewBytes != null)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.memory(
                              selectedPhotoPreviewBytes!,
                              height: 130,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: InkWell(
                              onTap: isSubmitting
                                  ? null
                                  : () {
                                      setDialogState(() {
                                        selectedProblemPhoto = null;
                                        selectedPhotoPreviewBytes = null;
                                      });
                                    },
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          if (!isDesktop) ...[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: isSubmitting
                                    ? null
                                    : () => pickProblemPhoto(ImageSource.camera),
                                icon: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 17,
                                  color: AppColors.primary,
                                ),
                                label: const Text(
                                  'Cámara',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: isSubmitting
                                  ? null
                                  : () => pickProblemPhoto(ImageSource.gallery),
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 17,
                                color: AppColors.primary,
                              ),
                              label: Text(
                                isDesktop ? 'Adjuntar foto' : 'Galería',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 12),

                    // Ubicación exacta donde se realizará el trabajo
                    const Text(
                      'Ubicación donde se realizará el trabajo:',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    if (selectedWorkLocation != null)
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftOf(dialogContext),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primaryOf(dialogContext)
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 18,
                              color: AppColors.secondaryOf(dialogContext),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selectedWorkLocation!.reference.isNotEmpty
                                        ? selectedWorkLocation!.reference
                                        : 'Ubicación exacta marcada en mapa',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimaryOf(dialogContext),
                                    ),
                                  ),
                                  Text(
                                    '${selectedWorkLocation!.latitude.toStringAsFixed(5)}, ${selectedWorkLocation!.longitude.toStringAsFixed(5)}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: AppColors.textSecondaryOf(dialogContext),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Cambiar ubicación',
                              onPressed: isSubmitting
                                  ? null
                                  : () async {
                                      final picked =
                                          await LocationPickerSheet.show(
                                        context,
                                        initialLat:
                                            selectedWorkLocation!.latitude,
                                        initialLng:
                                            selectedWorkLocation!.longitude,
                                        initialReference:
                                            selectedWorkLocation!.reference,
                                      );
                                      if (picked != null &&
                                          dialogContext.mounted) {
                                        setDialogState(
                                          () => selectedWorkLocation = picked,
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.edit_location_alt_outlined,
                                  size: 18),
                            ),
                          ],
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final picked = await LocationPickerSheet.show(
                                    context,
                                  );
                                  if (picked != null && dialogContext.mounted) {
                                    setDialogState(
                                      () => selectedWorkLocation = picked,
                                    );
                                  }
                                },
                          icon: const Icon(
                            Icons.add_location_alt_rounded,
                            size: 18,
                            color: AppColors.secondary,
                          ),
                          label: const Text(
                            'Compartir ubicación en mapa / GPS',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: priceController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Precio Mínimo Referencial (\$)',
                        prefixText: 'Desde \$ ',
                        helperText:
                            'El monto real y materiales se confirman al validar el QR.',
                        helperMaxLines: 2,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Fecha Estimada:',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today_rounded, size: 17, color: AppColors.primary),
                        label: Text(
                          DateFormat('dd/MM/yyyy').format(selectedDate),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        onPressed: isSubmitting
                            ? null
                            : () async {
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
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.qr_code_2_rounded, size: 22, color: AppColors.primary),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Al finalizar la obra escanearás el Pase QR del técnico para validar tu conformidad y habilitar la reseña.',
                              style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary, height: 1.3),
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
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final summary = summaryController.text.trim();
                          if (summary.length < 8) {
                            setDialogState(() {
                              summaryError =
                                  'Describe brevemente qué servicio necesitas (mín. 8 caracteres).';
                            });
                            return;
                          }

                          setDialogState(() => isSubmitting = true);

                          // Revisión automática con IA (texto + foto del problema si fue adjuntada)
                          final modResult = await ContentModerationService()
                              .moderatePublication(
                            title: widget.offer.title,
                            description: summary,
                            contextType: 'solicitud_directa',
                            imageBytes: selectedPhotoPreviewBytes,
                          );
                          if (!mounted) return;
                          if (!modResult.approved) {
                            if (dialogContext.mounted) {
                              setDialogState(() => isSubmitting = false);
                            }
                            showDialog(
                              context: context,
                              builder: (alertCtx) => AlertDialog(
                                title: const Text(
                                  'Contenido bloqueado por seguridad',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                content: Text(modResult.reason),
                                actions: [
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(alertCtx),
                                    child: const Text('Entendido'),
                                  ),
                                ],
                              ),
                            );
                            return;
                          }

                          String? uploadedPhotoUrl;
                          if (selectedProblemPhoto != null) {
                            try {
                              uploadedPhotoUrl =
                                  await StorageService().uploadOrderPhoto(
                                userId: user.id,
                                file: selectedProblemPhoto!,
                              );
                            } catch (e) {
                              debugPrint('[OfferDetailScreen] Error subiendo foto problema: $e');
                            }
                          }

                          if (!mounted) return;
                          final price =
                              double.tryParse(priceController.text) ?? widget.offer.priceRef;
                          final ordersProv =
                              Provider.of<OrdersProvider>(context, listen: false);
                          final notifProv =
                              Provider.of<NotificationsProvider>(context, listen: false);

                          final createdOrder = ordersProv.requestService(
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
                            serviceSummary: summary,
                            problemPhotoUrl: uploadedPhotoUrl,
                            workLatitude: selectedWorkLocation?.latitude,
                            workLongitude: selectedWorkLocation?.longitude,
                            workAddressReference: selectedWorkLocation?.reference,
                          );

                          notifProv.addNotification(
                            targetUserId: widget.offer.providerId,
                            title: 'Nueva solicitud de ${user.name}',
                            message:
                                '${widget.offer.title} (\$${price.toStringAsFixed(0)})${selectedWorkLocation != null ? " • 📍 Con ubicación exacta" : ""}${uploadedPhotoUrl != null ? " • 📷 Con foto" : ""}. Requerimiento: "$summary"',
                            type: 'order',
                            relatedId: createdOrder.id,
                          );

                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                '¡Solicitud enviada! El técnico verá tu resumen y foto en "Trabajos".',
                              ),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Confirmar Solicitud'),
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
    final offersProv = Provider.of<OffersProvider>(context);
    final isFav = offersProv.isFavorite(offer.id);
    final providerReviews = ordersProv.getReviewsForProvider(offer.providerId);
    final catStyle = CategoryVisualStyle.resolve('${offer.categoryId} ${offer.categoryName}');

    return Scaffold(
      appBar: BrandGradientAppBar(
        title: 'Ficha del Servicio',
        subtitle: offer.sectorName,
        showLogo: false,
        actions: [
          IconButton(
            tooltip: isFav ? 'Quitar de favoritos' : 'Guardar en favoritos',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              minimumSize: const Size(38, 38),
              padding: EdgeInsets.zero,
            ),
            icon: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 19,
              color: isFav ? const Color(0xFFFF8A80) : Colors.white,
            ),
            onPressed: () {
              final authProv = Provider.of<AuthProvider>(context, listen: false);
              if (authProv.currentUser != null) {
                authProv.toggleFavoriteOffer(offer.id);
              } else {
                offersProv.toggleFavorite(offer.id);
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isFav
                        ? 'Servicio quitado de tus favoritos'
                        : 'Servicio guardado en tus favoritos ❤️',
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
          const SizedBox(width: 6),
          TextButton.icon(
            onPressed: () {
              ReportModalSheet.show(
                context,
                targetType: ReportTargetType.publicacion,
                targetId: offer.id,
                targetTitle: offer.title,
                targetUserId: offer.providerId,
              );
            },
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            icon: const Icon(Icons.flag_outlined, size: 15, color: Colors.white),
            label: const Text(
              'Reportar',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: ResponsiveContent(
          maxWidth: 880,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Main Offer Overview Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: catStyle.adaptiveSoftBg(context),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(catStyle.icon,
                                  size: 15, color: catStyle.adaptiveAccent(context)),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  offer.categoryName,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: catStyle.adaptiveAccent(context),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySoftOf(context),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.secondaryOf(context).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          'Desde \$${offer.priceRef.toStringAsFixed(0)} mín.',
                          style: TextStyle(
                            color: AppColors.secondaryOf(context),
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    offer.title,
                    style: TextStyle(
                      fontSize: 18.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimaryOf(context),
                      height: 1.22,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.elevatedOf(context),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_outline_rounded,
                            size: 14, color: AppColors.primaryOf(context)),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            offer.subcategory,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    offer.description,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondaryOf(context),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Technician Trust Card (Tappable -> ProviderProfileScreen)
            Builder(
              builder: (ctx) {
                final authProv = Provider.of<AuthProvider>(context);
                final UserModel? providerUser = authProv.allUsers
                    .where((u) => u.id == offer.providerId)
                    .cast<UserModel?>()
                    .firstOrNull;
                final avatarProvider = resolveImageProvider(providerUser?.photoUrl);
                final isVerified = providerUser?.isVerified ?? offer.providerIsVerified;
                final double liveRating = providerReviews.isNotEmpty
                    ? providerReviews.fold<double>(0.0, (sum, r) => sum + r.rating) /
                        providerReviews.length
                    : (providerUser?.rating ?? offer.providerRating);

                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProviderProfileScreen(
                          providerId: offer.providerId,
                          providerName: offer.providerName,
                          providerPhone: offer.providerPhone,
                          providerRating: liveRating,
                          providerIsVerified: isVerified,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 25,
                          backgroundColor: AppColors.primaryDark,
                          backgroundImage: avatarProvider,
                          child: avatarProvider == null
                              ? Text(
                                  offer.providerName.isNotEmpty
                                      ? offer.providerName[0].toUpperCase()
                                      : 'P',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      offer.providerName,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimaryOf(context),
                                      ),
                                    ),
                                  ),
                                  if (isVerified) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.primarySoftOf(context),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '✓ Cédula Verificada',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primaryOf(context),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  StarRatingWidget(rating: liveRating, size: 15),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${liveRating.toStringAsFixed(1)} • ${providerReviews.length} reseñas QR',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondaryOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: AppColors.primaryOf(context)),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            // Mini-Map + Schedule Card
            Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SizedBox(
                    height: 118,
                    child: Stack(
                      children: [
                        FlutterMap(
                          options: MapOptions(
                            initialCenter: LatLng(offer.latitude, offer.longitude),
                            initialZoom: 15.0,
                            interactionOptions: const InteractionOptions(
                              flags: InteractiveFlag.none,
                            ),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: AppConstants.osmTileUrl,
                              userAgentPackageName: AppConstants.userAgentPackageName,
                              tileBuilder: AppColors.isDark(context)
                                  ? (context, tileWidget, tile) {
                                      return ColorFiltered(
                                        colorFilter: const ColorFilter.matrix(<double>[
                                          -0.86, 0, 0, 0, 218,
                                          0, -0.82, 0, 0, 232,
                                          0, 0, -0.78, 0, 240,
                                          0, 0, 0, 1, 0,
                                        ]),
                                        child: tileWidget,
                                      );
                                    }
                                  : null,
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: LatLng(offer.latitude, offer.longitude),
                                  width: 38,
                                  height: 38,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: catStyle.accent,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.white, width: 2),
                                    ),
                                    child: Icon(catStyle.icon, color: Colors.white, size: 19),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Positioned(
                          bottom: 8,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryDark.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Builder(
                              builder: (ctx) {
                                final loc = Provider.of<LocationService>(context);
                                final dist = loc.calculateDistanceTo(offer.latitude, offer.longitude);
                                final formatted = loc.formatDistance(dist);
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.place_rounded, size: 13, color: Color(0xFFF7B27A)),
                                    const SizedBox(width: 4),
                                    Text(
                                      formatted.isNotEmpty
                                          ? '${offer.sectorName} (a $formatted)'
                                          : offer.sectorName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(Icons.access_time_rounded,
                                  size: 16, color: AppColors.textSecondaryOf(context)),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  offer.schedule,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimaryOf(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Disponible',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3-Step QR Conformidad Guarantee Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primarySoftOf(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.primaryOf(context).withValues(alpha: 0.30),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.shield_outlined,
                          size: 17, color: AppColors.primaryInkOf(context)),
                      const SizedBox(width: 6),
                      Text(
                        'Garantía de Conformidad QR',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryInkOf(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _buildQrStepPill('1. Acuerda', 'En el chat'),
                      const SizedBox(width: 6),
                      _buildQrStepPill('2. Recibe', 'En tu sector'),
                      const SizedBox(width: 6),
                      _buildQrStepPill('3. Escanea QR', 'Valida y califica'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Reviews Section
            ReviewsSummaryCard(
              reviews: providerReviews,
              fallbackRating: offer.providerRating,
              title: 'Reseñas Verificadas con QR (${providerReviews.length})',
            ),
            const SizedBox(height: 10),

            if (providerReviews.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'Este técnico aún no registra reseñas verificadas con QR.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                ),
              )
            else
              ...providerReviews.take(5).map((rev) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderOf(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              rev.clientName,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: AppColors.textPrimaryOf(context),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          StarRatingWidget(rating: rev.rating, size: 13.5),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rev.comment,
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondaryOf(context),
                            height: 1.35),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${rev.offerTitle} • ${DateFormat('dd/MM/yyyy').format(rev.createdAt)}',
                        style: TextStyle(
                            fontSize: 10.5, color: AppColors.textMutedOf(context)),
                      ),
                    ],
                  ),
                );
              }),
          ],
          ),
        ),
      ),

      // Sticky Bottom Conversion Bar (Always Accessible!)
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          border: Border(top: BorderSide(color: AppColors.borderOf(context))),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22041218),
              blurRadius: 12,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.center,
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(
              children: [
                Material(
                  color: AppColors.primarySoftOf(context),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      final auth = Provider.of<AuthProvider>(context, listen: false);
                      final myId = auth.currentUser?.id ?? '';
                      final existing = ordersProv
                          .getOrdersByClient(myId)
                          .where((o) =>
                              o.offerId == offer.id &&
                              o.status != ServiceOrderStatus.cancelado)
                          .firstOrNull;
                      if (existing != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderChatScreen(order: existing),
                          ),
                        );
                      } else {
                        _openRequestDialog();
                      }
                    },
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: Icon(Icons.forum_outlined,
                          color: AppColors.primaryOf(context), size: 22),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: AppColors.isDark(context)
                      ? AppColors.darkElevated
                      : AppColors.primaryDark.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      DirectLauncher.makePhoneCall(
                        context: context,
                        phoneNumber: offer.providerPhone,
                      );
                    },
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: Icon(Icons.phone_in_talk_rounded,
                          color: AppColors.primaryInkOf(context), size: 21),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppColors.terracottaGradient,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.secondary.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _openRequestDialog,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      icon: const Icon(Icons.handshake_outlined, color: Colors.white, size: 19),
                      label: const Text(
                        'Acordar y Solicitar',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQrStepPill(String title, String subtitle) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context).withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 10,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
