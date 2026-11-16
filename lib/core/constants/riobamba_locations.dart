import 'package:latlong2/latlong.dart';

class RiobambaLocationItem {
  final String name;
  final String sector;
  final LatLng position;

  const RiobambaLocationItem({
    required this.name,
    required this.sector,
    required this.position,
  });
}

class RiobambaLocations {
  static const List<RiobambaLocationItem> predefinedLocations = [
    RiobambaLocationItem(
      name: 'Centro Histórico / Parque Maldonado',
      sector: 'Centro',
      position: LatLng(-1.6709, -78.6472),
    ),
    RiobambaLocationItem(
      name: 'Campus ESPOCH (Panamericana Sur)',
      sector: 'Suroeste',
      position: LatLng(-1.6565, -78.6780),
    ),
    RiobambaLocationItem(
      name: 'Campus UNACH (Edison Riquelme)',
      sector: 'Norte',
      position: LatLng(-1.6580, -78.6380),
    ),
    RiobambaLocationItem(
      name: 'Sector Parque Infantil / Av. Daniel León Borja',
      sector: 'Centro-Norte',
      position: LatLng(-1.6610, -78.6575),
    ),
    RiobambaLocationItem(
      name: 'Sector San Alfonso / Plaza Roja',
      sector: 'Centro',
      position: LatLng(-1.6685, -78.6508),
    ),
    RiobambaLocationItem(
      name: 'Terminal Terrestre Riobamba',
      sector: 'Norte',
      position: LatLng(-1.6503, -78.6657),
    ),
    RiobambaLocationItem(
      name: 'Barrio Bellavista',
      sector: 'Sur',
      position: LatLng(-1.6760, -78.6420),
    ),
    RiobambaLocationItem(
      name: 'Sector La Dolorosa',
      sector: 'Sur-Centro',
      position: LatLng(-1.6745, -78.6530),
    ),
    RiobambaLocationItem(
      name: 'Mercado La Condamine',
      sector: 'Sur',
      position: LatLng(-1.6740, -78.6490),
    ),
    RiobambaLocationItem(
      name: 'Sector Sabún / Polideportivo',
      sector: 'Noroeste',
      position: LatLng(-1.6420, -78.6600),
    ),
  ];
}
