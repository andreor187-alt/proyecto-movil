import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';

/// Capa de tiles adaptativa para todos los mapas de FleaMarket Riobamba:
/// - Modo Claro: OpenStreetMap estándar.
/// - Modo Oscuro: Negro Grafito (escala de grises invertida calibrada sobre
///   OpenStreetMap gratuito, sin API Key y sin alterar el tema oscuro general).
class AdaptiveMapTileLayer extends StatelessWidget {
  const AdaptiveMapTileLayer({super.key});

  /// Matriz de luminancia Rec.709 invertida a Negro Grafito neutro (#141619):
  /// elimina tonos invertidos raros (magenta/cian) y deja calles en grafito
  /// oscuro con nombres de calles en blanco-plata de alta legibilidad.
  static const ColorFilter darkGraphiteColorFilter = ColorFilter.matrix(<double>[
    -0.1977, -0.6651, -0.0671, 0, 245,
    -0.1977, -0.6651, -0.0671, 0, 247,
    -0.1956, -0.6580, -0.0664, 0, 250,
    0, 0, 0, 1, 0,
  ]);

  static Color backgroundColorFor(BuildContext context) {
    return AppColors.isDark(context)
        ? AppConstants.darkMapBackground
        : AppConstants.lightMapBackground;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return TileLayer(
      key: ValueKey(isDark ? 'dark_graphite_osm' : 'light_osm_tiles'),
      urlTemplate: AppConstants.osmTileUrl,
      userAgentPackageName: AppConstants.userAgentPackageName,
      tileBuilder: isDark
          ? (context, tileWidget, tile) => ColorFiltered(
                colorFilter: darkGraphiteColorFilter,
                child: tileWidget,
              )
          : null,
    );
  }
}
