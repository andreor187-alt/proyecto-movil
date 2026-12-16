import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/direct_launcher.dart';
import '../models/service_offer_model.dart';
import '../services/location_service.dart';
import 'brand_widgets.dart';

class RiobambaMapWidget extends StatefulWidget {
  final List<ServiceOffer> offers;
  final Function(ServiceOffer) onOfferTap;

  const RiobambaMapWidget({
    super.key,
    required this.offers,
    required this.onOfferTap,
  });

  @override
  State<RiobambaMapWidget> createState() => _RiobambaMapWidgetState();
}

class _RiobambaMapWidgetState extends State<RiobambaMapWidget> {
  final MapController _mapController = MapController();

  void _showOfferSummarySheet(BuildContext context, ServiceOffer offer) {
    final catStyle = CategoryVisualStyle.resolve('${offer.categoryId} ${offer.categoryName}');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final surfaceBg = AppColors.surfaceOf(ctx);
        final elevatedBg = AppColors.elevatedOf(ctx);
        final borderCol = AppColors.borderOf(ctx);
        final textPrimary = AppColors.textPrimaryOf(ctx);
        final primaryCol = AppColors.primaryOf(ctx);
        final secondaryCol = AppColors.secondaryOf(ctx);

        return SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surfaceBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: borderCol),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x44041218),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: catStyle.adaptiveAccent(ctx),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        catStyle.icon,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            offer.categoryName.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: primaryCol,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            offer.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.secondarySoftOf(ctx),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: secondaryCol.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '\$${offer.priceRef.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: secondaryCol,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: elevatedBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.place_rounded, size: 15, color: secondaryCol),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Builder(
                          builder: (ctx) {
                            final loc = Provider.of<LocationService>(context, listen: false);
                            final dist = loc.calculateDistanceTo(offer.latitude, offer.longitude);
                            final formatted = loc.formatDistance(dist);
                            return Text(
                              formatted.isNotEmpty
                                  ? '${offer.sectorName} • $formatted'
                                  : offer.sectorName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            );
                          },
                        ),
                      ),
                      Text(
                        offer.providerName,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      if (offer.providerIsVerified) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.verified_rounded, size: 14, color: primaryCol),
                      ],
                      const SizedBox(width: 4),
                      const Icon(Icons.star_rounded, size: 14, color: Colors.amber),
                      Text(
                        offer.providerRating.toStringAsFixed(1),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Material(
                      color: AppColors.isDark(ctx)
                          ? AppColors.darkElevated
                          : AppColors.primaryDark.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.pop(ctx);
                          DirectLauncher.makePhoneCall(
                            context: context,
                            phoneNumber: offer.providerPhone,
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(11),
                          child: Icon(
                            Icons.phone_in_talk_rounded,
                            color: AppColors.primaryInkOf(ctx),
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.terracottaGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            widget.onOfferTap(offer);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text(
                            'Ver Ficha y Chatear →',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final locService = Provider.of<LocationService>(context);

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
              tileBuilder: AppColors.isDark(context)
                  ? (context, tileWidget, tile) {
                      // Filtro nocturno Petróleo elegante para que el mapa no encandile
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
                // Marker for Riobamba center reference
                Marker(
                  point: AppConstants.riobambaCenter,
                  width: 28,
                  height: 28,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary, width: 2),
                    ),
                    child: const Icon(
                      Icons.my_location_rounded,
                      color: AppColors.primaryDark,
                      size: 15,
                    ),
                  ),
                ),
                // Marker for User GPS Real Position if available
                if (locService.currentPosition != null)
                  Marker(
                    point: LatLng(
                      locService.currentPosition!.latitude,
                      locService.currentPosition!.longitude,
                    ),
                    width: 40,
                    height: 40,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: 17,
                          height: 17,
                          decoration: BoxDecoration(
                            color: Colors.blueAccent,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                // Differentiated Category + Terracotta Price Pins
                ...widget.offers.map((offer) {
                  final catStyle = CategoryVisualStyle.resolve(
                    '${offer.categoryId} ${offer.categoryName}',
                  );
                  return Marker(
                    point: LatLng(offer.latitude, offer.longitude),
                    width: 58,
                    height: 62,
                    child: GestureDetector(
                      onTap: () => _showOfferSummarySheet(context, offer),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.secondary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white, width: 1.4),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 4,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              '\$${offer.priceRef.toInt()}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                height: 1.05,
                              ),
                            ),
                          ),
                          Transform.translate(
                            offset: const Offset(0, -3),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: catStyle.accent,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: Colors.white, width: 2.2),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 6,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Icon(
                                catStyle.icon,
                                color: Colors.white,
                                size: 19,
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

        // Compact Map Controls positioned cleanly on bottom-right above floating switch
        Positioned(
          bottom: 66,
          right: 12,
          child: Column(
            children: [
              _buildMapControlBtn(
                heroTag: 'btn_gps_my_location',
                icon: Icons.gps_fixed_rounded,
                iconColor: AppColors.primaryOf(context),
                tooltip: 'Mi Ubicación GPS en Vivo',
                onTap: () async {
                  final loc = Provider.of<LocationService>(context, listen: false);
                  final pos = await loc.determinePosition();
                  if (pos != null) {
                    _mapController.move(
                      LatLng(pos.latitude, pos.longitude),
                      15.5,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Ubicación GPS obtenida y centrada en el mapa.'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  } else if (context.mounted && loc.errorMessage != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(loc.errorMessage!),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              _buildMapControlBtn(
                heroTag: 'btn_recenter',
                icon: Icons.center_focus_strong_rounded,
                iconColor: AppColors.primaryInkOf(context),
                tooltip: 'Centrar en Riobamba',
                onTap: () {
                  _mapController.move(
                    AppConstants.riobambaCenter,
                    AppConstants.defaultZoom,
                  );
                },
              ),
              const SizedBox(height: 8),
              _buildMapControlBtn(
                heroTag: 'btn_zoom_in',
                icon: Icons.add_rounded,
                iconColor: AppColors.textPrimaryOf(context),
                tooltip: 'Acercar',
                onTap: () {
                  final newZoom = (_mapController.camera.zoom + 1).clamp(
                    AppConstants.minZoom,
                    AppConstants.maxZoom,
                  );
                  _mapController.move(_mapController.camera.center, newZoom);
                },
              ),
              const SizedBox(height: 6),
              _buildMapControlBtn(
                heroTag: 'btn_zoom_out',
                icon: Icons.remove_rounded,
                iconColor: AppColors.textPrimaryOf(context),
                tooltip: 'Alejar',
                onTap: () {
                  final newZoom = (_mapController.camera.zoom - 1).clamp(
                    AppConstants.minZoom,
                    AppConstants.maxZoom,
                  );
                  _mapController.move(_mapController.camera.center, newZoom);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMapControlBtn({
    required String heroTag,
    required IconData icon,
    required Color iconColor,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 38,
      height: 38,
      child: FloatingActionButton(
        heroTag: heroTag,
        elevation: 3,
        backgroundColor: AppColors.surfaceOf(context),
        foregroundColor: iconColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: AppColors.borderOf(context)),
        ),
        tooltip: tooltip,
        onPressed: onTap,
        child: Icon(icon, size: 19),
      ),
    );
  }
}
