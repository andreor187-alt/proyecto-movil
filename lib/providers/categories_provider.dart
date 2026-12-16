import 'dart:async';
import 'package:flutter/material.dart';
import '../models/category_model.dart';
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
        'Conexión de bombas y motores',
        'Luminarias e iluminación LED',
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
        'Lavado y desinfección de cisternas',
        'Mantenimiento de jardines y césped',
        'Limpieza post-construcción',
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
        'Instalación de cerraduras de seguridad',
        'Soldadura de puertas, verjas y ventanas',
      ],
    ),
    const ServiceCategory(
      id: 'cat_tecnologia',
      name: 'Soporte Técnico PC / Celular',
      description: 'Mantenimiento de computadoras, formateo, redes WiFi y cámaras de seguridad.',
      icon: Icons.laptop_chromebook,
      isActive: true,
      subcategories: [
        'Mantenimiento preventivo y formateo',
        'Configuración de routers y redes WiFi',
        'Instalación de cámaras de seguridad',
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
        'Mudanzas pequeñas para estudiantes',
        'Transporte de materiales de construcción',
      ],
    ),
  ];

  StreamSubscription<List<ServiceCategory>>? _categoriesSub;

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
  }

  @override
  void dispose() {
    _categoriesSub?.cancel();
    super.dispose();
  }

  List<ServiceCategory> get categories => List.unmodifiable(_categories);
  List<ServiceCategory> get activeCategories =>
      _categories.where((c) => c.isActive).toList();

  ServiceCategory? getCategoryById(String id) {
    try {
      return _categories.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  void addCategory({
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
      FirestoreService().saveCategory(newCategory);
    } catch (e) {
      debugPrint('[CategoriesProvider] Error al guardar categoría en Firestore: $e');
    }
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
