import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../models/service_offer_model.dart';
import '../core/utils/direct_launcher.dart';
import '../services/location_service.dart';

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
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 10,
                offset: Offset(0, 4),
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
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.handyman,
                      color: AppColors.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          offer.categoryName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark.withValues(alpha: 0.8),
                          ),
                        ),
                        Text(
                          offer.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Text(
                      '\$${offer.priceRef.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.green.shade800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.location_on, size: 16, color: Colors.redAccent),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Builder(
                      builder: (ctx) {
                        final loc = Provider.of<LocationService>(context, listen: false);
                        final dist = loc.calculateDistanceTo(offer.latitude, offer.longitude);
                        final formatted = loc.formatDistance(dist);
                        return Text(
                          formatted.isNotEmpty
                              ? '${offer.sectorName} (a $formatted)'
                              : offer.sectorName,
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        );
                      },
                    ),
                  ),
                  const Icon(Icons.star, size: 16, color: Colors.amber),
                  const SizedBox(width: 2),
                  Text(
                    offer.providerRating.toStringAsFixed(1),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  if (offer.providerIsVerified) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.verified, size: 16, color: Colors.blue),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        DirectLauncher.openWhatsApp(
                          context: context,
                          phoneNumber: offer.providerPhone,
                          message:
                              '¡Hola ${offer.providerName}! Vi tu oferta "${offer.title}" en FleaMarket Riobamba y deseo contratar tu servicio.',
                        );
                      },
                      icon: const Icon(Icons.chat, color: Colors.green, size: 20),
                      label: const Text('WhatsApp', style: TextStyle(color: Colors.green)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.green),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        DirectLauncher.makePhoneCall(
                          context: context,
                          phoneNumber: offer.providerPhone,
                        );
                      },
                      icon: const Icon(Icons.phone, color: AppColors.primary, size: 20),
                      label: const Text('Llamar', style: TextStyle(color: AppColors.primary)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        widget.onOfferTap(offer);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: const Text('Detalles'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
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
            ),
            MarkerLayer(
              markers: [
                // Marker for Riobamba center reference
                Marker(
                  point: AppConstants.riobambaCenter,
                  width: 32,
                  height: 32,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.blue, width: 2),
                    ),
                    child: const Icon(
                      Icons.my_location,
                      color: Colors.blue,
                      size: 18,
                    ),
                  ),
                ),
                // Marker for User GPS Real Position if available
                if (Provider.of<LocationService>(context).currentPosition != null)
                  Marker(
                    point: LatLng(
                      Provider.of<LocationService>(context).currentPosition!.latitude,
                      Provider.of<LocationService>(context).currentPosition!.longitude,
                    ),
                    width: 40,
                    height: 40,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.indigo.withValues(alpha: 0.3),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Colors.indigoAccent,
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
                // Markers for all offers in Riobamba
                ...widget.offers.map((offer) {
                  return Marker(
                    point: LatLng(offer.latitude, offer.longitude),
                    width: 50,
                    height: 50,
                    child: GestureDetector(
                      onTap: () => _showOfferSummarySheet(context, offer),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black38,
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.handyman_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.secondary,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.white, width: 1),
                              ),
                              child: Text(
                                '\$${offer.priceRef.toInt()}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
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
        // Map controls: Recenter Riobamba button
        Positioned(
          top: 16,
          right: 16,
          child: Column(
            children: [
              FloatingActionButton.small(
                heroTag: 'btn_gps_my_location',
                backgroundColor: Colors.white,
                foregroundColor: Colors.indigoAccent,
                onPressed: () async {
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
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                  }
                },
                tooltip: 'Mi Ubicación GPS en Vivo',
                child: const Icon(Icons.gps_fixed),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'btn_recenter',
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                onPressed: () {
                  _mapController.move(
                    AppConstants.riobambaCenter,
                    AppConstants.defaultZoom,
                  );
                },
                tooltip: 'Centrar en Riobamba',
                child: const Icon(Icons.center_focus_strong),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'btn_zoom_in',
                backgroundColor: Colors.white,
                foregroundColor: AppColors.textPrimary,
                onPressed: () {
                  final newZoom = (_mapController.camera.zoom + 1).clamp(
                    AppConstants.minZoom,
                    AppConstants.maxZoom,
                  );
                  _mapController.move(_mapController.camera.center, newZoom);
                },
                child: const Icon(Icons.add),
              ),
              const SizedBox(height: 4),
              FloatingActionButton.small(
                heroTag: 'btn_zoom_out',
                backgroundColor: Colors.white,
                foregroundColor: AppColors.textPrimary,
                onPressed: () {
                  final newZoom = (_mapController.camera.zoom - 1).clamp(
                    AppConstants.minZoom,
                    AppConstants.maxZoom,
                  );
                  _mapController.move(_mapController.camera.center, newZoom);
                },
                child: const Icon(Icons.remove),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
