import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/service_offer_model.dart';
import '../services/firestore_service.dart';
import '../services/location_service.dart';

class OffersProvider extends ChangeNotifier {
  final List<ServiceOffer> _offers = [
    ServiceOffer(
      id: 'offer_01',
      providerId: 'user_prestador_01',
      providerName: 'Mateo Yucta',
      providerRating: 4.9,
      providerPhone: '0998123456',
      providerIsVerified: true,
      title: 'Instalaciones eléctricas residenciales y tableros',
      description: 'Mantenimiento de cableado, arreglo de cortocircuitos, instalación de luminarias LED y colocación de tomas a tierra con garantía de seguridad.',
      categoryId: 'cat_electricidad',
      categoryName: 'Electricidad y Redes',
      subcategory: 'Instalaciones residenciales',
      priceRef: 25.0,
      schedule: 'Lunes a Sábado: 08:00 - 18:00',
      latitude: -1.6709,
      longitude: -78.6472,
      sectorName: 'Centro Histórico / Parque Maldonado',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
    ServiceOffer(
      id: 'offer_02',
      providerId: 'user_prestador_01',
      providerName: 'Mateo Yucta',
      providerRating: 4.9,
      providerPhone: '0998123456',
      providerIsVerified: true,
      title: 'Destape de cañerías y reparación urgente de fugas',
      description: 'Servicio rápido de plomería para domicilios y departamentos universitarios. Reparación de griferías, calefones y tuberías rotas.',
      categoryId: 'cat_plomeria',
      categoryName: 'Plomería y Tuberías',
      subcategory: 'Destape de cañerías y desagües',
      priceRef: 20.0,
      schedule: 'Atención 24/7 para emergencias',
      latitude: -1.6565,
      longitude: -78.6780,
      sectorName: 'Campus ESPOCH / Panamericana Sur',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(days: 5)),
    ),
    ServiceOffer(
      id: 'offer_03',
      providerId: 'user_prestador_02',
      providerName: 'Jorge Huilca',
      providerRating: 4.5,
      providerPhone: '0987654321',
      providerIsVerified: false,
      title: 'Albañilería general, pegado de cerámica y pintura',
      description: 'Empaste de paredes, arreglo de humedad, colocación de baldosas y pintura de departamentos con acabados limpios de primera calidad.',
      categoryId: 'cat_albanileria',
      categoryName: 'Albañilería y Pintura',
      subcategory: 'Pintura de interiores y fachadas',
      priceRef: 35.0,
      schedule: 'Lunes a Viernes: 08:00 - 17:00',
      latitude: -1.6610,
      longitude: -78.6575,
      sectorName: 'Sector Parque Infantil / Daniel L. Borja',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    ServiceOffer(
      id: 'offer_04',
      providerId: 'user_prestador_01',
      providerName: 'Mateo Yucta',
      providerRating: 4.9,
      providerPhone: '0998123456',
      providerIsVerified: true,
      title: 'Limpieza profunda de cisternas y tanques de agua',
      description: 'Desinfección sanitaria con hipoclorito certificado, vaciado con motobomba y verificación de flotador para consumo seguro.',
      categoryId: 'cat_limpieza',
      categoryName: 'Limpieza y Mantenimiento',
      subcategory: 'Lavado y desinfección de cisternas',
      priceRef: 30.0,
      schedule: 'Fines de semana y previa cita',
      latitude: -1.6685,
      longitude: -78.6508,
      sectorName: 'Sector San Alfonso / Plaza Roja',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(days: 4)),
    ),
    ServiceOffer(
      id: 'offer_05',
      providerId: 'user_prestador_03',
      providerName: 'Carlos Gómez',
      providerRating: 4.7,
      providerPhone: '0995544332',
      providerIsVerified: true,
      title: 'Mantenimiento de PC, formateo y redes WiFi',
      description: 'Limpieza física de computadoras de escritorio y portátiles, instalación de antivirus, respaldo de información y configuración de routers.',
      categoryId: 'cat_tecnologia',
      categoryName: 'Soporte Técnico PC / Celular',
      subcategory: 'Mantenimiento preventivo y formateo',
      priceRef: 15.0,
      schedule: 'Lunes a Sábado: 14:00 - 20:00',
      latitude: -1.6580,
      longitude: -78.6380,
      sectorName: 'Sector Campus UNACH',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    ServiceOffer(
      id: 'offer_06',
      providerId: 'user_prestador_04',
      providerName: 'Roberto Poma',
      providerRating: 4.8,
      providerPhone: '0983322110',
      providerIsVerified: true,
      title: 'Fletes y mudanzas pequeñas en camioneta',
      description: 'Traslado seguro de muebles, electrodomésticos, maletas para estudiantes y materiales de construcción dentro de Riobamba y cantones cercanos.',
      categoryId: 'cat_fletes',
      categoryName: 'Fletes y Transporte Local',
      subcategory: 'Fletes en camioneta dentro de Riobamba',
      priceRef: 18.0,
      schedule: 'Todos los días: 06:30 - 19:30',
      latitude: -1.6503,
      longitude: -78.6657,
      sectorName: 'Sector Terminal Terrestre',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(days: 6)),
    ),
    ServiceOffer(
      id: 'offer_07',
      providerId: 'user_prestador_01',
      providerName: 'Mateo Yucta',
      providerRating: 4.9,
      providerPhone: '0998123456',
      providerIsVerified: true,
      title: 'Cerrajería y apertura de puertas de emergencia',
      description: 'Apertura sin daño de cilindros de autos y domicilios, duplicados y cambio de guardas de seguridad en toda la zona sur de Riobamba.',
      categoryId: 'cat_cerrajeria',
      categoryName: 'Cerrajería y Soldadura',
      subcategory: 'Apertura de cerraduras de emergencia',
      priceRef: 20.0,
      schedule: 'Servicio 24 horas',
      latitude: -1.6745,
      longitude: -78.6530,
      sectorName: 'Sector La Dolorosa',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(hours: 10)),
    ),
  ];

  StreamSubscription<List<ServiceOffer>>? _offersSub;

  OffersProvider({bool listenToFirestore = true}) {
    if (listenToFirestore) {
      _initFirestoreStream();
    }
  }

  void _initFirestoreStream() {
    try {
      _offersSub = FirestoreService().streamOffers().listen((offersFromDb) {
        if (offersFromDb.isNotEmpty) {
          _offers.clear();
          _offers.addAll(offersFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[OffersProvider] Error escuchando ofertas de Firestore: $e');
      });
    } catch (e) {
      debugPrint('[OffersProvider] Firestore aún no inicializado: $e');
    }
  }

  @override
  void dispose() {
    _offersSub?.cancel();
    super.dispose();
  }

  String _searchQuery = '';
  String? _selectedCategoryId;
  String? _selectedSector;
  double? _maxPrice;
  double? _maxDistanceKm;
  bool _onlyFavorites = false;
  bool _sortByDistance = false;
  final Set<String> _favoriteOfferIds = {};
  String? _syncedUserId;

  String get searchQuery => _searchQuery;
  String? get selectedCategoryId => _selectedCategoryId;
  String? get selectedSector => _selectedSector;
  double? get maxPrice => _maxPrice;
  double? get maxDistanceKm => _maxDistanceKm;
  bool get onlyFavorites => _onlyFavorites;
  bool get sortByDistance => _sortByDistance;
  Set<String> get favoriteOfferIds => Set.unmodifiable(_favoriteOfferIds);
  int get favoritesCount => _favoriteOfferIds.length;
  bool get hasAdvancedFilters =>
      _maxPrice != null || _maxDistanceKm != null || _sortByDistance;

  bool isFavorite(String offerId) => _favoriteOfferIds.contains(offerId);

  /// Sincroniza los favoritos de la cuenta activa cargados desde Firestore (`users/{userId}`).
  void syncFavoritesForUser(List<String> favoriteIds, {String? userId}) {
    final incoming = favoriteIds.toSet();
    final userChanged = _syncedUserId != userId;
    final idsChanged = !setEquals(_favoriteOfferIds, incoming);

    if (!userChanged && !idsChanged) return;

    _syncedUserId = userId;
    _favoriteOfferIds
      ..clear()
      ..addAll(incoming);

    if (userId == null) {
      _onlyFavorites = false;
    }
    notifyListeners();
  }

  void toggleFavorite(String offerId) {
    if (_favoriteOfferIds.contains(offerId)) {
      _favoriteOfferIds.remove(offerId);
    } else {
      _favoriteOfferIds.add(offerId);
    }
    notifyListeners();
  }

  void setOnlyFavorites(bool value) {
    _onlyFavorites = value;
    notifyListeners();
  }

  void setSortByDistance(bool value) {
    _sortByDistance = value;
    notifyListeners();
  }

  List<ServiceOffer> get allOffers => List.unmodifiable(_offers);

  List<ServiceOffer> get activeOffers {
    return _offers.where((o) => o.isActive && !o.isModerated).toList();
  }

  List<ServiceOffer> get filteredOffers {
    final result = _offers.where((o) {
      if (!o.isActive || o.isModerated) return false;

      if (_onlyFavorites && !_favoriteOfferIds.contains(o.id)) {
        return false;
      }

      // Filter by category
      if (_selectedCategoryId != null && o.categoryId != _selectedCategoryId) {
        return false;
      }

      // Filter by sector
      if (_selectedSector != null && !o.sectorName.contains(_selectedSector!)) {
        return false;
      }

      // Filter by max price
      if (_maxPrice != null && o.priceRef > _maxPrice!) {
        return false;
      }

      // Filter by max distance (GPS)
      if (_maxDistanceKm != null) {
        final distMeters = LocationService().calculateDistanceTo(o.latitude, o.longitude);
        if (distMeters != null) {
          final distKm = distMeters / 1000.0;
          if (distKm > _maxDistanceKm!) {
            return false;
          }
        }
      }

      // Filter by search query
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final matchTitle = o.title.toLowerCase().contains(query);
        final matchDesc = o.description.toLowerCase().contains(query);
        final matchSub = o.subcategory.toLowerCase().contains(query);
        final matchProv = o.providerName.toLowerCase().contains(query);
        final matchSector = o.sectorName.toLowerCase().contains(query);
        if (!matchTitle && !matchDesc && !matchSub && !matchProv && !matchSector) {
          return false;
        }
      }

      return true;
    }).toList();

    if (_sortByDistance) {
      final loc = LocationService();
      result.sort((a, b) {
        final da = loc.calculateDistanceTo(a.latitude, a.longitude) ?? double.infinity;
        final db = loc.calculateDistanceTo(b.latitude, b.longitude) ?? double.infinity;
        return da.compareTo(db);
      });
    }

    return result;
  }

  List<ServiceOffer> getOffersByProvider(String providerId) {
    return _offers.where((o) => o.providerId == providerId).toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setCategoryFilter(String? categoryId) {
    _selectedCategoryId = categoryId;
    notifyListeners();
  }

  void setSectorFilter(String? sector) {
    _selectedSector = sector;
    notifyListeners();
  }

  void setMaxPrice(double? price) {
    _maxPrice = price;
    notifyListeners();
  }

  void setMaxDistanceKm(double? distanceKm) {
    _maxDistanceKm = distanceKm;
    notifyListeners();
  }

  void setAdvancedFilters({double? maxPrice, double? maxDistanceKm}) {
    _maxPrice = maxPrice;
    _maxDistanceKm = maxDistanceKm;
    notifyListeners();
  }

  void clearAdvancedFilters() {
    _maxPrice = null;
    _maxDistanceKm = null;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategoryId = null;
    _selectedSector = null;
    _maxPrice = null;
    _maxDistanceKm = null;
    _onlyFavorites = false;
    _sortByDistance = false;
    notifyListeners();
  }

  /// Oculta o reactiva las ofertas de un prestador cuando es suspendido/reactivado por la administración
  void hideOffersByProvider(String providerId, bool hide) {
    for (int i = 0; i < _offers.length; i++) {
      if (_offers[i].providerId == providerId) {
        final updated = _offers[i].copyWith(isActive: !hide, isModerated: hide);
        _offers[i] = updated;
        try {
          FirestoreService().saveOffer(updated);
        } catch (e) {
          debugPrint('[OffersProvider] Error al actualizar visibilidad de oferta en Firestore: $e');
        }
      }
    }
    notifyListeners();
  }

  void addOffer(ServiceOffer offer) {
    _offers.insert(0, offer);
    notifyListeners();
    try {
      FirestoreService().saveOffer(offer);
    } catch (e) {
      debugPrint('[OffersProvider] Error al guardar en Firestore: $e');
    }
  }

  void updateOffer(ServiceOffer updated) {
    final index = _offers.indexWhere((o) => o.id == updated.id);
    if (index != -1) {
      _offers[index] = updated;
      notifyListeners();
      try {
        FirestoreService().saveOffer(updated);
      } catch (e) {
        debugPrint('[OffersProvider] Error al actualizar en Firestore: $e');
      }
    }
  }

  void deleteOffer(String offerId) {
    _offers.removeWhere((o) => o.id == offerId);
    notifyListeners();
    try {
      FirestoreService().deleteOffer(offerId);
    } catch (e) {
      debugPrint('[OffersProvider] Error al eliminar de Firestore: $e');
    }
  }

  void toggleOfferStatus(String offerId) {
    final index = _offers.indexWhere((o) => o.id == offerId);
    if (index != -1) {
      final current = _offers[index];
      final updated = current.copyWith(isActive: !current.isActive);
      _offers[index] = updated;
      notifyListeners();
      try {
        FirestoreService().saveOffer(updated);
      } catch (e) {
        debugPrint('[OffersProvider] Error al cambiar estado en Firestore: $e');
      }
    }
  }

  void moderateOffer(String offerId, bool isSuspicious) {
    final index = _offers.indexWhere((o) => o.id == offerId);
    if (index != -1) {
      final updated = _offers[index].copyWith(isModerated: isSuspicious);
      _offers[index] = updated;
      notifyListeners();
      try {
        FirestoreService().saveOffer(updated);
      } catch (e) {
        debugPrint('[OffersProvider] Error al moderar en Firestore: $e');
      }
    }
  }
}
