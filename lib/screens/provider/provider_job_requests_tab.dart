import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/direct_launcher.dart';
import '../../core/utils/image_helper.dart';
import '../../models/job_request_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/job_requests_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/offers_provider.dart';
import '../../services/content_moderation_service.dart';
import '../../services/location_service.dart';
import '../../widgets/brand_widgets.dart';

/// Pestaña del Prestador (estilo inDrive):
/// Muestra en Mapa interactivo y en Lista todas las necesidades ABIERTAS de clientes
/// en su ubicación exacta, permite ver foto/distancia/cómo llegar y enviar una cotización
/// donde el prestador fija el precio. Cuando el cliente acepta, el pin desaparece en tiempo real.
class ProviderJobRequestsTab extends StatefulWidget {
  const ProviderJobRequestsTab({super.key});

  @override
  State<ProviderJobRequestsTab> createState() => _ProviderJobRequestsTabState();
}

class _ProviderJobRequestsTabState extends State<ProviderJobRequestsTab> {
  final MapController _mapController = MapController();
  bool _isMapView = true;
  String? _selectedCategoryId;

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

  void _openBidSheet(JobRequest req) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;

    final existingBid = req.getBidByProvider(user.id);
    final priceCtrl = TextEditingController(
      text: existingBid != null ? existingBid.proposedPrice.toStringAsFixed(0) : '',
    );
    final arrivalCtrl = TextEditingController(
      text: existingBid?.estimatedArrival ?? 'Hoy / 30 min',
    );
    String selectedAvailableTime = existingBid?.availableTime.isNotEmpty == true
        ? existingBid!.availableTime
        : '14:00';
    final msgCtrl = TextEditingController(
      text: existingBid?.message ?? '',
    );
    String? priceError;
    const quickHours = ['09:00', '11:00', '14:00', '16:00', '18:00'];

    final locService = Provider.of<LocationService>(context, listen: false);
    final distMeters = locService.calculateDistanceTo(req.latitude, req.longitude);
    final formattedDist = locService.formatDistance(distMeters);
    final catStyle = CategoryVisualStyle.resolve('${req.categoryId} ${req.categoryName}');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  12,
                  18,
                  MediaQuery.of(ctx).viewInsets.bottom + 18,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: AppColors.borderOf(ctx),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: catStyle.adaptiveSoftBg(ctx),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              catStyle.icon,
                              color: catStyle.adaptiveAccent(ctx),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${req.categoryName.toUpperCase()} • ${DateFormat("dd/MM").format(req.scheduledDate)}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: catStyle.adaptiveAccent(ctx),
                                  ),
                                ),
                                Text(
                                  req.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimaryOf(ctx),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Descripción del cliente
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.elevatedOf(ctx),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderOf(ctx)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cliente: ${req.clientName}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryOf(ctx),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              req.description,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.38,
                                color: AppColors.textPrimaryOf(ctx),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  size: 15,
                                  color: AppColors.secondaryOf(ctx),
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    '${req.addressReference.isNotEmpty ? req.addressReference : "Ubicación exacta"}${formattedDist.isNotEmpty ? " • a $formattedDist" : ""}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondaryOf(ctx),
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    DirectLauncher.openMapsDirections(
                                      context: ctx,
                                      latitude: req.latitude,
                                      longitude: req.longitude,
                                      label: req.addressReference,
                                    );
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                  ),
                                  icon: const Icon(Icons.directions_rounded, size: 15),
                                  label: const Text(
                                    'Cómo llegar',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (req.photoUrl != null && req.photoUrl!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SmartPhotoPreview(
                          source: req.photoUrl!,
                          height: 195,
                          borderRadius: 14,
                          onTap: () => _showPhotoZoom(ctx, req.photoUrl!),
                        ),
                      ],
                      const SizedBox(height: 12),

                      if (existingBid != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: existingBid.status == JobBidStatus.rechazada
                                ? AppColors.errorSoftOf(ctx)
                                : AppColors.primarySoftOf(ctx),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            existingBid.status == JobBidStatus.rechazada
                                ? 'Tu oferta anterior (\$${existingBid.proposedPrice.toStringAsFixed(0)}) fue denegada. Puedes enviar un nuevo precio.'
                                : 'Ya enviaste una oferta de \$${existingBid.proposedPrice.toStringAsFixed(0)} USD (pendiente). Puedes actualizar tu precio abajo.',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: existingBid.status == JobBidStatus.rechazada
                                  ? AppColors.errorOf(ctx)
                                  : AppColors.primaryOf(ctx),
                            ),
                          ),
                        ),
                      ],

                      // Formulario donde el PRESTADOR designa el precio
                      Text(
                        'ENVÍA TU OFERTA / COTIZACIÓN',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: AppColors.secondaryOf(ctx),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: TextField(
                              controller: priceCtrl,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              onChanged: (_) {
                                if (priceError != null) {
                                  setSheetState(() => priceError = null);
                                }
                              },
                              decoration: InputDecoration(
                                labelText: 'Tu precio *',
                                prefixText: '\$ ',
                                hintText: '25',
                                errorText: priceError,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 5,
                            child: TextField(
                              controller: arrivalCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Llegada / Disponibilidad',
                                hintText: 'Ej. En 30 min',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Selector de hora exacta en la que el prestador está disponible
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.elevatedOf(ctx),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: AppColors.borderOf(ctx)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.access_time_rounded,
                                      size: 16,
                                      color: AppColors.primaryOf(ctx),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Hora disponible para el trabajo:',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimaryOf(ctx),
                                      ),
                                    ),
                                  ],
                                ),
                                TextButton.icon(
                                  onPressed: () async {
                                    final parts = selectedAvailableTime.split(':');
                                    final initHour =
                                        int.tryParse(parts.first) ?? 14;
                                    final initMin = parts.length > 1
                                        ? (int.tryParse(parts[1]) ?? 0)
                                        : 0;
                                    final picked = await showTimePicker(
                                      context: ctx,
                                      initialTime: TimeOfDay(
                                        hour: initHour.clamp(0, 23),
                                        minute: initMin.clamp(0, 59),
                                      ),
                                    );
                                    if (picked != null) {
                                      final hh = picked.hour
                                          .toString()
                                          .padLeft(2, '0');
                                      final mm = picked.minute
                                          .toString()
                                          .padLeft(2, '0');
                                      setSheetState(
                                        () => selectedAvailableTime = '$hh:$mm',
                                      );
                                    }
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                  ),
                                  icon: const Icon(Icons.schedule_rounded,
                                      size: 15),
                                  label: Text(
                                    selectedAvailableTime,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: quickHours.map((h) {
                                final sel = selectedAvailableTime == h;
                                return ChoiceChip(
                                  label: Text(
                                    h,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: sel
                                          ? Colors.white
                                          : AppColors.textPrimaryOf(ctx),
                                    ),
                                  ),
                                  selected: sel,
                                  selectedColor: AppColors.primary,
                                  onSelected: (_) => setSheetState(
                                    () => selectedAvailableTime = h,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: msgCtrl,
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Detalle de tu propuesta',
                          hintText:
                              'Ej. Llevo herramientas y repuestos básicos, garantía incluida.',
                        ),
                      ),
                      const SizedBox(height: 14),

                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.terracottaGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () {
                            final parsed = double.tryParse(
                              priceCtrl.text.trim().replaceAll(',', '.'),
                            );
                            if (parsed == null || parsed <= 0) {
                              setSheetState(() {
                                priceError = 'Ingresa un precio válido';
                              });
                              return;
                            }

                            final bidMsg = msgCtrl.text.trim();
                            if (bidMsg.isNotEmpty) {
                              final mod = ContentModerationService().evaluateLocally(
                                title: '',
                                description: bidMsg,
                              );
                              if (!mod.approved) {
                                setSheetState(() {
                                  priceError = mod.reason;
                                });
                                return;
                              }
                            }

                            final jobReqProv = Provider.of<JobRequestsProvider>(
                              context,
                              listen: false,
                            );
                            final notifProv = Provider.of<NotificationsProvider>(
                              context,
                              listen: false,
                            );

                            final bid = jobReqProv.submitBid(
                              requestId: req.id,
                              providerId: user.id,
                              providerName: user.name,
                              providerPhone: user.phone,
                              providerRating: user.rating,
                              providerIsVerified: user.isVerified,
                              proposedPrice: parsed,
                              message: msgCtrl.text.trim().isNotEmpty
                                  ? msgCtrl.text.trim()
                                  : 'Disponible para realizar el trabajo solicitado.',
                              estimatedArrival: arrivalCtrl.text.trim(),
                              availableTime: selectedAvailableTime,
                            );

                            if (bid != null) {
                              notifProv.addNotification(
                                targetUserId: req.clientId,
                                title:
                                    'Nueva cotización de ${user.name} (\$${parsed.toStringAsFixed(0)})',
                                message:
                                    'Ofertaron \$${parsed.toStringAsFixed(0)} USD (hora disponible: $selectedAvailableTime) para "${req.title}". Toca aquí para comparar propuestas y elegir al técnico que prefieras.',
                                type: 'bid',
                                relatedId: req.id,
                              );
                            }

                            Navigator.pop(sheetCtx);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Oferta de \$${parsed.toStringAsFixed(0)} USD enviada a ${req.clientName}.',
                                ),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                          label: Text(
                            existingBid != null
                                ? 'Actualizar mi Oferta'
                                : 'Enviar Oferta al Cliente',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final jobReqProv = Provider.of<JobRequestsProvider>(context);
    final catProv = Provider.of<CategoriesProvider>(context);
    final offersProv = Provider.of<OffersProvider>(context);
    final locService = Provider.of<LocationService>(context);
    final auth = Provider.of<AuthProvider>(context);
    final currentProviderId = auth.currentUser?.id ?? '';

    // Determinar automáticamente las categorías/oficios que ofrece este prestador
    final myOffers = offersProv.getOffersByProvider(currentProviderId);
    final providerCategoryIds = myOffers
        .map((o) => o.categoryId.trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    final providerCategoryNames = myOffers
        .map((o) => o.categoryName.trim().toLowerCase())
        .where((name) => name.isNotEmpty)
        .toSet();
    final hasPublishedServices =
        providerCategoryIds.isNotEmpty || providerCategoryNames.isNotEmpty;

    final providerCategories = catProv.activeCategories.where((cat) {
      return providerCategoryIds.contains(cat.id) ||
          providerCategoryNames.contains(cat.name.trim().toLowerCase());
    }).toList();

    final effectiveSelectedCatId = (_selectedCategoryId != null &&
            providerCategoryIds.contains(_selectedCategoryId))
        ? _selectedCategoryId
        : null;

    final allMatchingOpen = jobReqProv.getOpenRequestsForProviderCategories(
      allowedCategoryIds: providerCategoryIds,
      allowedCategoryNames: providerCategoryNames,
    );
    final openRequests = jobReqProv.getOpenRequestsForProviderCategories(
      allowedCategoryIds: providerCategoryIds,
      allowedCategoryNames: providerCategoryNames,
      selectedCategoryId: effectiveSelectedCatId,
    );
    final totalOpen = allMatchingOpen.length;
    final isDark = AppColors.isDark(context);

    return Column(
      children: [
        // Barra superior: filtro solo con las categorías del prestador + switch Mapa / Lista
        Container(
          color: AppColors.surfaceOf(context),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _catChip(
                        context,
                        label: hasPublishedServices
                            ? 'Mis oficios ($totalOpen)'
                            : 'Sin oficios publicados',
                        selected: effectiveSelectedCatId == null,
                        onTap: () => setState(() => _selectedCategoryId = null),
                      ),
                      ...providerCategories.map((cat) {
                        final style = CategoryVisualStyle.resolve(
                          '${cat.id} ${cat.name}',
                          customIcon: cat.icon,
                        );
                        final sel = effectiveSelectedCatId == cat.id;
                        return Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _catChip(
                            context,
                            label: cat.name,
                            icon: style.icon,
                            selected: sel,
                            onTap: () => setState(
                              () => _selectedCategoryId = sel ? null : cat.id,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => setState(() => _isMapView = !_isMapView),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  minimumSize: Size.zero,
                ),
                icon: Icon(
                  _isMapView ? Icons.view_list_rounded : Icons.map_rounded,
                  size: 16,
                ),
                label: Text(
                  _isMapView ? 'Lista' : 'Mapa',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // Contenido Mapa o Lista
        Expanded(
          child: _isMapView
              ? _buildMapView(
                  context,
                  openRequests: openRequests,
                  locService: locService,
                  currentProviderId: currentProviderId,
                  isDark: isDark,
                  hasPublishedServices: hasPublishedServices,
                )
              : _buildListView(
                  context,
                  openRequests: openRequests,
                  locService: locService,
                  currentProviderId: currentProviderId,
                  hasPublishedServices: hasPublishedServices,
                ),
        ),
      ],
    );
  }

  Widget _buildMapView(
    BuildContext context, {
    required List<JobRequest> openRequests,
    required LocationService locService,
    required String currentProviderId,
    required bool isDark,
    required bool hasPublishedServices,
  }) {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: const MapOptions(
            initialCenter: AppConstants.riobambaCenter,
            initialZoom: AppConstants.defaultZoom,
            minZoom: AppConstants.minZoom,
            maxZoom: AppConstants.maxZoom,
          ),
          children: [
            TileLayer(
              urlTemplate: AppConstants.osmTileUrl,
              userAgentPackageName: AppConstants.userAgentPackageName,
              tileBuilder: isDark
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
                if (locService.currentPosition != null)
                  Marker(
                    point: LatLng(
                      locService.currentPosition!.latitude,
                      locService.currentPosition!.longitude,
                    ),
                    width: 36,
                    height: 36,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: 15,
                          height: 15,
                          decoration: BoxDecoration(
                            color: Colors.blueAccent,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ...openRequests.map((req) {
                  final style = CategoryVisualStyle.resolve(
                    '${req.categoryId} ${req.categoryName}',
                  );
                  final myBid = req.getBidByProvider(currentProviderId);

                  return Marker(
                    point: LatLng(req.latitude, req.longitude),
                    width: myBid != null ? 54 : 42,
                    height: myBid != null ? 52 : 42,
                    child: GestureDetector(
                      onTap: () => _openBidSheet(req),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: myBid != null
                                  ? AppColors.primary
                                  : style.accent,
                              borderRadius: BorderRadius.circular(13),
                              border:
                                  Border.all(color: Colors.white, width: 2.2),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 6,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(
                              style.icon,
                              color: Colors.white,
                              size: 19,
                            ),
                          ),
                          if (myBid != null)
                            Positioned(
                              top: -4,
                              right: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.2,
                                  ),
                                ),
                                child: Text(
                                  '\$${myBid.proposedPrice.toInt()}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),

        // Banner superior cuando no hay solicitudes abiertas
        if (openRequests.isEmpty)
          Positioned(
            top: 14,
            left: 16,
            right: 16,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Text(
                  !hasPublishedServices
                      ? 'Publica al menos un servicio en "Mis Ofertas" para recibir y cotizar solicitudes de clientes de tu categoría.'
                      : 'Sin necesidades abiertas para tus categorías en este momento. Cuando un cliente solicite tu oficio, aparecerá aquí en vivo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
              ),
            ),
          )
        else
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context).withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Text(
                '📍 Toca un pin para ver ubicación exacta y ofertar tu precio',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ),
          ),

        // Controles GPS y Zoom
        Positioned(
          bottom: 16,
          right: 12,
          child: Column(
            children: [
              _mapFab(
                context,
                heroTag: 'prov_req_gps',
                icon: Icons.gps_fixed_rounded,
                color: AppColors.primaryOf(context),
                onTap: () async {
                  final pos = await locService.determinePosition();
                  if (pos != null) {
                    _mapController.move(LatLng(pos.latitude, pos.longitude), 15.5);
                  }
                },
              ),
              const SizedBox(height: 8),
              _mapFab(
                context,
                heroTag: 'prov_req_zin',
                icon: Icons.add_rounded,
                color: AppColors.textPrimaryOf(context),
                onTap: () {
                  final z = (_mapController.camera.zoom + 1)
                      .clamp(AppConstants.minZoom, AppConstants.maxZoom);
                  _mapController.move(_mapController.camera.center, z);
                },
              ),
              const SizedBox(height: 6),
              _mapFab(
                context,
                heroTag: 'prov_req_zout',
                icon: Icons.remove_rounded,
                color: AppColors.textPrimaryOf(context),
                onTap: () {
                  final z = (_mapController.camera.zoom - 1)
                      .clamp(AppConstants.minZoom, AppConstants.maxZoom);
                  _mapController.move(_mapController.camera.center, z);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildListView(
    BuildContext context, {
    required List<JobRequest> openRequests,
    required LocationService locService,
    required String currentProviderId,
    required bool hasPublishedServices,
  }) {
    if (openRequests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Icon(
                  hasPublishedServices
                      ? Icons.map_outlined
                      : Icons.work_outline_rounded,
                  size: 30,
                  color: AppColors.primaryOf(context),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                hasPublishedServices
                    ? 'No hay solicitudes abiertas de tu categoría'
                    : 'Aún no tienes oficios publicados',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hasPublishedServices
                    ? 'Solo te mostramos necesidades que coinciden con las categorías de tus servicios en "Mis Ofertas".'
                    : 'Publica al menos un servicio en "Mis Ofertas" para recibir y cotizar solicitudes de clientes de tu categoría.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ResponsiveContent(
      maxWidth: 900,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: openRequests.length,
        itemBuilder: (context, idx) {
          final req = openRequests[idx];
          final style = CategoryVisualStyle.resolve(
            '${req.categoryId} ${req.categoryName}',
          );
          final myBid = req.getBidByProvider(currentProviderId);
          final dist = locService.calculateDistanceTo(req.latitude, req.longitude);
          final formattedDist = locService.formatDistance(dist);

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _openBidSheet(req),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: style.adaptiveSoftBg(context),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                style.icon,
                                size: 14,
                                color: style.adaptiveAccent(context),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                req.categoryName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: style.adaptiveAccent(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (myBid != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: myBid.status == JobBidStatus.rechazada
                                  ? AppColors.errorSoftOf(context)
                                  : AppColors.primarySoftOf(context),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              myBid.status == JobBidStatus.rechazada
                                  ? 'Denegada (\$${myBid.proposedPrice.toStringAsFixed(0)})'
                                  : 'Ofertaste \$${myBid.proposedPrice.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: myBid.status == JobBidStatus.rechazada
                                    ? AppColors.errorOf(context)
                                    : AppColors.primaryOf(context),
                              ),
                            ),
                          )
                        else
                          Text(
                            '${req.bids.length} ofertas',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      req.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      req.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          size: 14,
                          color: AppColors.secondaryOf(context),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${req.addressReference.isNotEmpty ? req.addressReference : "Ubicación exacta"}${formattedDist.isNotEmpty ? " • a $formattedDist" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () => _openBidSheet(req),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                          ),
                          child: Text(
                            myBid != null ? 'Editar precio' : 'Ofertar precio',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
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
        },
      ),
    );
  }

  Widget _catChip(
    BuildContext context, {
    required String label,
    IconData? icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isDark = AppColors.isDark(context);
    final bg = selected
        ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
        : AppColors.elevatedOf(context);
    final fg = selected
        ? (isDark ? const Color(0xFF05181F) : Colors.white)
        : AppColors.textPrimaryOf(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? bg : AppColors.borderOf(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapFab(
    BuildContext context, {
    required String heroTag,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 38,
      height: 38,
      child: FloatingActionButton(
        heroTag: heroTag,
        elevation: 3,
        backgroundColor: AppColors.surfaceOf(context),
        foregroundColor: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.borderOf(context)),
        ),
        onPressed: onTap,
        child: Icon(icon, size: 19),
      ),
    );
  }
}
