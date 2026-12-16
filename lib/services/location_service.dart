import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationService extends ChangeNotifier {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  Position? _currentPosition;
  bool _isLoading = false;
  String? _errorMessage;

  Position? get currentPosition => _currentPosition;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Solicita permisos de ubicación y obtiene la posición GPS actual
  Future<Position?> determinePosition() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _errorMessage = 'El servicio de GPS está desactivado en el dispositivo.';
        _isLoading = false;
        notifyListeners();
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _errorMessage = 'Permiso de ubicación denegado.';
          _isLoading = false;
          notifyListeners();
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _errorMessage = 'Los permisos de ubicación están permanentemente denegados.';
        _isLoading = false;
        notifyListeners();
        return null;
      }

      // Primero intenta la última ubicación conocida para respuesta instantánea
      Position? pos;
      if (!kIsWeb) {
        try {
          pos = await Geolocator.getLastKnownPosition();
          if (pos != null) {
            _currentPosition = pos;
            notifyListeners();
          }
        } catch (_) {}
      }

      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 5),
          ),
        );
      } catch (e) {
        if (pos == null) rethrow;
        debugPrint('[LocationService] Usando última ubicación conocida por timeout: $e');
      }

      _currentPosition = pos;
      _isLoading = false;
      notifyListeners();
      return pos;
    } catch (e) {
      debugPrint('[LocationService] Error al obtener posición: $e');
      _errorMessage = 'No se pudo obtener la posición GPS.';
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Calcula la distancia en metros entre la posición actual y un punto de destino
  double? calculateDistanceTo(double destLat, double destLng) {
    if (_currentPosition == null) return null;
    return Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      destLat,
      destLng,
    );
  }

  /// Formatea la distancia calculada en metros o kilómetros (ej: '450 m' o '1.8 km')
  String formatDistance(double? distanceInMeters) {
    if (distanceInMeters == null) return '';
    if (distanceInMeters < 1000) {
      return '${distanceInMeters.round()} m';
    } else {
      final km = distanceInMeters / 1000;
      return '${km.toStringAsFixed(1)} km';
    }
  }
}
