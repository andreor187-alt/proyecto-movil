import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

class AppConstants {
  static const String appName = 'FleaMarket Riobamba';
  static const String appVersion = '1.0.0 (Sprint 1-3)';

  // Riobamba Coordinates
  static const LatLng riobambaCenter = LatLng(-1.6636, -78.6546);
  static const double defaultZoom = 13.5;
  static const double minZoom = 11.0;
  static const double maxZoom = 18.0;

  // OpenStreetMap Tile Server (Modo Claro)
  static const String osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  // CartoDB Dark Matter - Negro Grafito (Modo Oscuro nativo de alto contraste)
  static const String darkGraphiteTileUrl =
      'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png';
  static const Color darkMapBackground = Color(0xFF111317);
  static const Color lightMapBackground = Color(0xFFE8ECEF);

  static const String userAgentPackageName = 'com.espoch.fleamarket.flea_market';
}
