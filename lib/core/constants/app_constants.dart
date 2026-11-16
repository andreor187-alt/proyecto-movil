import 'package:latlong2/latlong.dart';

class AppConstants {
  static const String appName = 'FleaMarket Riobamba';
  static const String appVersion = '1.0.0 (Sprint 1-3)';
  
  // Riobamba Coordinates
  static const LatLng riobambaCenter = LatLng(-1.6636, -78.6546);
  static const double defaultZoom = 13.5;
  static const double minZoom = 11.0;
  static const double maxZoom = 18.0;

  // OpenStreetMap Tile Server
  static const String osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String userAgentPackageName = 'com.espoch.fleamarket.flea_market';
}
