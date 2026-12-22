import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';

/// Capa de tiles adaptativa para todos los mapas de FleaMarket Riobamba:
/// - Modo Claro: OpenStreetMap estándar.
/// - Modo Oscuro: Negro Grafito nativo (CartoDB Dark Matter HiDPI) sin alterar
///   el tema oscuro general de la aplicación.
class AdaptiveMapTileLayer extends StatelessWidget {
  const AdaptiveMapTileLayer({super.key});

  static Color backgroundColorFor(BuildContext context) {
    return AppColors.isDark(context)
        ? AppConstants.darkMapBackground
        : AppConstants.lightMapBackground;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return TileLayer(
      key: ValueKey(isDark ? 'dark_graphite_tiles' : 'light_osm_tiles'),
      urlTemplate:
          isDark ? AppConstants.darkGraphiteTileUrl : AppConstants.osmTileUrl,
      userAgentPackageName: AppConstants.userAgentPackageName,
      retinaMode: isDark && RetinaMode.isHighDensity(context),
    );
  }
}
