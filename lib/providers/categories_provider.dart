import 'dart:async';
import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../models/category_suggestion_model.dart';
import '../services/firestore_service.dart';

class CategoriesProvider extends ChangeNotifier {
  final List<ServiceCategory> _categories = [
    const ServiceCategory(
      id: 'cat_electricidad',
      name: 'Electricidad y Redes',
      description: 'Instalaciones, cableado estructurado, reparación de cortocircuitos y tableros.',
      icon: Icons.electric_bolt,
      isActive: true,
      subcategories: [
        'Instalaciones residenciales',
        'Reparación de cortocircuitos',
        'Tableros y breakers',
        'Duchas eléctricas',
        'Luminarias e iluminación LED',
        'Tomacorrientes e interruptores',
        'Conexión de bombas y motores',
        'Puesta a tierra y medidores',
      ],
    ),
    const ServiceCategory(
      id: 'cat_plomeria',
      name: 'Plomería y Tuberías',
      description: 'Destape de cañerías, reparación de fugas, grifería y calefones.',
      icon: Icons.plumbing,
      isActive: true,
      subcategories: [
        'Destape de cañerías y desagües',
        'Reparación de fugas de agua',
        'Mantenimiento de calefones a gas/eléctricos',
        'Instalación de sanitarios y grifería',
        'Cambio de llaves de paso y duchas',
        'Instalación de bombas de agua',
        'Limpieza y sellado de cisternas',
        'Tuberías PVC y termofusión',
      ],
    ),
    const ServiceCategory(
      id: 'cat_limpieza',
      name: 'Limpieza y Mantenimiento',
      description: 'Limpieza de departamentos, lavado de cisternas, jardinería y oficinas.',
      icon: Icons.cleaning_services,
      isActive: true,
      subcategories: [
        'Limpieza profunda de viviendas',
        'Limpieza de departamentos y oficinas',
        'Lavado y desinfección de cisternas',
        'Lavado de muebles, alfombras y colchones',
        'Mantenimiento de jardines y césped',
        'Limpieza post-construcción',
        'Limpieza de vidrios y fachadas',
        'Desinfección y fumigación',
      ],
    ),
    const ServiceCategory(
      id: 'cat_albanileria',
      name: 'Albañilería y Pintura',
      description: 'Pegado de cerámica, empastado, pintura interior/exterior y remodelaciones.',
      icon: Icons.format_paint,
      isActive: true,
      subcategories: [
        'Pintura de interiores y fachadas',
        'Colocación de cerámica y porcelanato',
        'Empaste, masillado y yeso',
        'Arreglo de grietas y humedad',
        'Impermeabilización de losas y techos',
        'Paredes de bloque y enlucido',
        'Instalación de gypsum y cielo raso',
        'Remodelación de baños y cocinas',
      ],
    ),
    const ServiceCategory(
      id: 'cat_cerrajeria',
      name: 'Cerrajería y Soldadura',
      description: 'Apertura de chapas, cambio de cerraduras, soldadura de puertas y pasamanos.',
      icon: Icons.lock_open,
      isActive: true,
      subcategories: [
        'Apertura de cerraduras de emergencia',
        'Instalación y cambio de cerraduras',
        'Duplicado de llaves y chapas',
        'Soldadura de puertas, verjas y ventanas',
        'Reparación de puertas de garaje',
        'Fabricación de pasamanos y cubiertas',
        'Cerraduras inteligentes y digitales',
        'Mantenimiento de motores de portón',
      ],
    ),
    const ServiceCategory(
      id: 'cat_tecnologia',
      name: 'Soporte Técnico PC / Celular',
      description: 'Mantenimiento de computadoras, formateo, redes WiFi y cámaras de seguridad.',
      icon: Icons.laptop_chromebook,
      isActive: true,
      subcategories: [
        'Mantenimiento preventivo y formateo PC',
        'Cambio de pantalla y batería celular',
        'Instalación de programas y antivirus',
        'Configuración de routers y redes WiFi',
        'Instalación de cámaras de seguridad',
        'Reparación de impresoras',
        'Armado y actualización de SSD / RAM',
        'Cableado estructurado de red',
      ],
    ),
    const ServiceCategory(
      id: 'cat_fletes',
      name: 'Fletes y Transporte Local',
      description: 'Transporte de enseres, mudanzas pequeñas y entrega de paquetes en Riobamba.',
      icon: Icons.local_shipping,
      isActive: true,
      subcategories: [
        'Fletes en camioneta dentro de Riobamba',
        'Mudanzas completas y departamentos',
        'Mudanzas pequeñas para estudiantes',
        'Transporte de materiales de construcción',
        'Traslado de electrodomésticos y muebles',
        'Encomiendas y entregas rápidas',
        'Viajes a cantones de Chimborazo',
      ],
    ),
  ];

  final List<CategorySuggestion> _suggestions = [];
  StreamSubscription<List<ServiceCategory>>? _categoriesSub;
  StreamSubscription<List<CategorySuggestion>>? _suggestionsSub;

  CategoriesProvider({bool listenToFirestore = true}) {
    if (listenToFirestore) {
      _initFirestoreStream();
    }
  }

  void _initFirestoreStream() {
    try {
      _categoriesSub = FirestoreService().streamCategories().listen((catsFromDb) {
        if (catsFromDb.isNotEmpty) {
          _categories.clear();
          _categories.addAll(catsFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[CategoriesProvider] Error en stream de categorías: $e');
      });
    } catch (e) {
      debugPrint('[CategoriesProvider] Firestore no disponible: $e');
    }

    try {
      _suggestionsSub =
          FirestoreService().streamCategorySuggestions().listen((listFromDb) {
        _suggestions
          ..clear()
          ..addAll(listFromDb);
        notifyListeners();
      }, onError: (e) {
        debugPrint('[CategoriesProvider] Error en stream de sugerencias: $e');
      });
    } catch (e) {
      debugPrint('[CategoriesProvider] Sugerencias Firestore no disponibles: $e');
    }
  }

  @override
  void dispose() {
    _categoriesSub?.cancel();
    _suggestionsSub?.cancel();
    super.dispose();
  }

  List<ServiceCategory> get categories => List.unmodifiable(_categories);
  List<ServiceCategory> get activeCategories =>
      _categories.where((c) => c.isActive).toList();
  List<CategorySuggestion> get suggestions => List.unmodifiable(_suggestions);
  List<CategorySuggestion> get pendingSuggestions => _suggestions
      .where((s) => s.status == CategorySuggestionStatus.pendiente)
      .toList();

  List<CategorySuggestion> getSuggestionsByProvider(String providerId) {
    if (providerId.isEmpty) return const [];
    return _suggestions.where((s) => s.providerId == providerId).toList();
  }

  /// Valida que el nombre de un oficio sugerido no exista ya ni tenga una
  /// sugerencia pendiente idéntica. Devuelve el mensaje de error o `null` si es válido.
  String? validateSuggestionName(String rawName) {
    final normalized = rawName.trim().toLowerCase();
    if (normalized.length < 3) {
      return 'Ingresa un nombre válido de al menos 3 caracteres.';
    }
    final existsInCatalog =
        _categories.any((c) => c.name.trim().toLowerCase() == normalized);
    if (existsInCatalog) {
      return 'Ese oficio ya existe en el catálogo actual.';
    }
    final existsPending = _suggestions.any(
      (s) =>
          s.status == CategorySuggestionStatus.pendiente &&
          s.suggestedName.trim().toLowerCase() == normalized,
    );
    if (existsPending) {
      return 'Ya existe una sugerencia pendiente con ese mismo nombre.';
    }
    return null;
  }

  /// Envía una nueva sugerencia de oficio desde el rol Prestador para revisión del Admin.
  CategorySuggestion? submitSuggestion({
    required String name,
    required String description,
    required List<String> sampleTasks,
    required String providerId,
    required String providerName,
    String providerEmail = '',
  }) {
    final cleanName = name.trim();
    final cleanDesc = description.trim();
    final cleanTasks = sampleTasks
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    if (validateSuggestionName(cleanName) != null || cleanDesc.isEmpty) {
      return null;
    }

    final suggestion = CategorySuggestion(
      id: 'csug_${DateTime.now().millisecondsSinceEpoch}_${_suggestions.length}',
      suggestedName: cleanName,
      description: cleanDesc,
      sampleTasks: cleanTasks.isNotEmpty ? cleanTasks : [cleanName],
      providerId: providerId,
      providerName: providerName,
      providerEmail: providerEmail,
      status: CategorySuggestionStatus.pendiente,
      createdAt: DateTime.now(),
    );

    _suggestions.insert(0, suggestion);
    notifyListeners();
    try {
      unawaited(
        FirestoreService().saveCategorySuggestion(suggestion).catchError((Object e) {
          debugPrint('[CategoriesProvider] Error guardando sugerencia: $e');
        }),
      );
    } catch (e) {
      debugPrint('[CategoriesProvider] Error guardando sugerencia: $e');
    }
    return suggestion;
  }

  /// Aprueba una sugerencia de oficio, crea la nueva categoría en el catálogo
  /// y actualiza el estado de la sugerencia en Firestore.
  ServiceCategory? approveSuggestion({
    required String suggestionId,
    required String finalName,
    required String finalDescription,
    required IconData icon,
    required List<String> subcategories,
    String? adminNotes,
  }) {
    final idx = _suggestions.indexWhere((s) => s.id == suggestionId);
    if (idx == -1) return null;

    final cleanName = finalName.trim();
    final cleanDesc = finalDescription.trim();
    final cleanSubs = subcategories
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (cleanName.isEmpty || cleanSubs.isEmpty) return null;

    final created = addCategory(
      name: cleanName,
      description: cleanDesc,
      icon: icon,
      subcategories: cleanSubs,
    );

    final updated = _suggestions[idx].copyWith(
      status: CategorySuggestionStatus.aprobada,
      createdCategoryId: created.id,
      adminNotes: (adminNotes != null && adminNotes.trim().isNotEmpty)
          ? adminNotes.trim()
          : 'Oficio creado y activado en el catálogo.',
      reviewedAt: DateTime.now(),
    );
    _suggestions[idx] = updated;
    notifyListeners();
    try {
      unawaited(
        FirestoreService().saveCategorySuggestion(updated).catchError((Object e) {
          debugPrint('[CategoriesProvider] Error aprobando sugerencia: $e');
        }),
      );
    } catch (e) {
      debugPrint('[CategoriesProvider] Error aprobando sugerencia: $e');
    }
    return created;
  }

  /// Rechaza una sugerencia de oficio con motivo opcional del administrador.
  bool rejectSuggestion({
    required String suggestionId,
    String? adminNotes,
  }) {
    final idx = _suggestions.indexWhere((s) => s.id == suggestionId);
    if (idx == -1) return false;

    final updated = _suggestions[idx].copyWith(
      status: CategorySuggestionStatus.rechazada,
      adminNotes: (adminNotes != null && adminNotes.trim().isNotEmpty)
          ? adminNotes.trim()
          : 'Sugerencia rechazada por el administrador.',
      reviewedAt: DateTime.now(),
    );
    _suggestions[idx] = updated;
    notifyListeners();
    try {
      unawaited(
        FirestoreService().saveCategorySuggestion(updated).catchError((Object e) {
          debugPrint('[CategoriesProvider] Error rechazando sugerencia: $e');
        }),
      );
    } catch (e) {
      debugPrint('[CategoriesProvider] Error rechazando sugerencia: $e');
    }
    return true;
  }

  ServiceCategory? getCategoryById(String id) {
    try {
      return _categories.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  ServiceCategory addCategory({
    required String name,
    required String description,
    required IconData icon,
    required List<String> subcategories,
  }) {
    final newId = 'cat_${DateTime.now().millisecondsSinceEpoch}';
    final newCategory = ServiceCategory(
      id: newId,
      name: name,
      description: description,
      icon: icon,
      subcategories: subcategories,
      isActive: true,
    );
    _categories.add(newCategory);
    notifyListeners();
    try {
      unawaited(
        FirestoreService().saveCategory(newCategory).catchError((Object e) {
          debugPrint('[CategoriesProvider] Error al guardar categoría en Firestore: $e');
        }),
      );
    } catch (e) {
      debugPrint('[CategoriesProvider] Error al guardar categoría en Firestore: $e');
    }
    return newCategory;
  }

  void updateCategory(ServiceCategory updated) {
    final index = _categories.indexWhere((c) => c.id == updated.id);
    if (index != -1) {
      _categories[index] = updated;
      notifyListeners();
      try {
        FirestoreService().saveCategory(updated);
      } catch (e) {
        debugPrint('[CategoriesProvider] Error al actualizar categoría en Firestore: $e');
      }
    }
  }

  void toggleCategoryStatus(String id) {
    final index = _categories.indexWhere((c) => c.id == id);
    if (index != -1) {
      final current = _categories[index];
      final updated = current.copyWith(isActive: !current.isActive);
      _categories[index] = updated;
      notifyListeners();
      try {
        FirestoreService().saveCategory(updated);
      } catch (e) {
        debugPrint('[CategoriesProvider] Error al cambiar estado en Firestore: $e');
      }
    }
  }

  void addSubcategory(String categoryId, String subcategory) {
    final index = _categories.indexWhere((c) => c.id == categoryId);
    if (index != -1) {
      final current = _categories[index];
      if (!current.subcategories.contains(subcategory)) {
        final updatedList = List<String>.from(current.subcategories)..add(subcategory);
        final updated = current.copyWith(subcategories: updatedList);
        _categories[index] = updated;
        notifyListeners();
        try {
          FirestoreService().saveCategory(updated);
        } catch (e) {
          debugPrint('[CategoriesProvider] Error al añadir subcategoría en Firestore: $e');
        }
      }
    }
  }
}
