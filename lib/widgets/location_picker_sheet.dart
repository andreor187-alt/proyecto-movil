import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../services/location_service.dart';

class PickedWorkLocation {
  final double latitude;
  final double longitude;
  final String reference;

  const PickedWorkLocation({
    required this.latitude,
    required this.longitude,
    this.reference = '',
  });
}

/// Modal interactivo con mapa de Riobamba + botón GPS para que el cliente
/// comparta la ubicación exacta donde se realizará el servicio acordado.
class LocationPickerSheet extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? initialReference;

  const LocationPickerSheet({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialReference,
  });

  static Future<PickedWorkLocation?> show(
    BuildContext context, {
    double? initialLat,
    double? initialLng,
    String? initialReference,
  }) {
    return showModalBottomSheet<PickedWorkLocation>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LocationPickerSheet(
        initialLat: initialLat,
        initialLng: initialLng,
        initialReference: initialReference,
      ),
    );
  }

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  final MapController _mapController = MapController();
  late final TextEditingController _refController;
  late LatLng _selectedPoint;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _refController = TextEditingController(text: widget.initialReference ?? '');
    if (widget.initialLat != null && widget.initialLng != null) {
      _selectedPoint = LatLng(widget.initialLat!, widget.initialLng!);
    } else {
      final cached = Provider.of<LocationService>(context, listen: false)
          .currentPosition;
      _selectedPoint = cached != null
          ? LatLng(cached.latitude, cached.longitude)
          : AppConstants.riobambaCenter;
    }
  }

  @override
  void dispose() {
    _refController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentGps() async {
    setState(() => _locating = true);
    try {
      final loc = Provider.of<LocationService>(context, listen: false);
      final pos = await loc.determinePosition();
      if (!mounted) return;
      if (pos != null) {
        final pt = LatLng(pos.latitude, pos.longitude);
        setState(() => _selectedPoint = pt);
        _mapController.move(pt, 16.3);
      } else if (loc.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.errorMessage!),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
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
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.borderOf(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Ubicación donde se hará el trabajo',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _locating ? null : _useCurrentGps,
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.primarySoftOf(context),
                      foregroundColor: AppColors.primaryOf(context),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _locating
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location_rounded, size: 15),
                    label: Text(
                      _locating ? 'Ubicando...' : 'Mi GPS',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Toca el mapa en el punto exacto o pulsa "Mi GPS" para que el prestador llegue sin problemas.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 230,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.primaryOf(context).withValues(alpha: 0.45),
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _selectedPoint,
                          initialZoom: 15.4,
                          minZoom: AppConstants.minZoom,
                          maxZoom: AppConstants.maxZoom,
                          onTap: (_, latLng) {
                            setState(() => _selectedPoint = latLng);
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: AppConstants.osmTileUrl,
                            userAgentPackageName:
                                AppConstants.userAgentPackageName,
                            tileBuilder: isDark
                                ? (context, tileWidget, tile) {
                                    return ColorFiltered(
                                      colorFilter:
                                          const ColorFilter.matrix(<double>[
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
                                point: _selectedPoint,
                                width: 46,
                                height: 46,
                                child: const Icon(
                                  Icons.location_on_rounded,
                                  color: AppColors.secondary,
                                  size: 42,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black45,
                                      blurRadius: 6,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Positioned(
                        bottom: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryDark.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${_selectedPoint.latitude.toStringAsFixed(5)}, ${_selectedPoint.longitude.toStringAsFixed(5)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _refController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Referencia exacta (calle, casa, piso)',
                  hintText: 'Ej. Av. Canónigo Ramos, portón café frente al parque',
                  prefixIcon: Icon(Icons.home_outlined),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(
                          context,
                          PickedWorkLocation(
                            latitude: _selectedPoint.latitude,
                            longitude: _selectedPoint.longitude,
                            reference: _refController.text.trim(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Confirmar Ubicación'),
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
