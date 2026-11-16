import 'package:flutter/material.dart';

class ServiceCategory {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final bool isActive;
  final List<String> subcategories;

  const ServiceCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    this.isActive = true,
    required this.subcategories,
  });

  ServiceCategory copyWith({
    String? id,
    String? name,
    String? description,
    IconData? icon,
    bool? isActive,
    List<String>? subcategories,
  }) {
    return ServiceCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      isActive: isActive ?? this.isActive,
      subcategories: subcategories ?? this.subcategories,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'iconCode': icon.codePoint,
      'isActive': isActive,
      'subcategories': subcategories,
    };
  }

  factory ServiceCategory.fromJson(Map<String, dynamic> json) {
    final catId = json['id'] as String? ?? '';
    final code = json['iconCode'] as int?;
    return ServiceCategory(
      id: catId,
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      icon: _resolveIcon(catId, code),
      isActive: json['isActive'] as bool? ?? true,
      subcategories: (json['subcategories'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }

  static IconData _resolveIcon(String id, int? code) {
    switch (id) {
      case 'cat_electricidad':
        return Icons.electric_bolt;
      case 'cat_plomeria':
        return Icons.plumbing;
      case 'cat_limpieza':
        return Icons.cleaning_services;
      case 'cat_albanileria':
        return Icons.format_paint;
      case 'cat_cerrajeria':
        return Icons.lock;
      case 'cat_tecnologia':
        return Icons.computer;
      case 'cat_fletes':
        return Icons.local_shipping;
      default:
        if (code != null) {
          // ignore: non_const_argument_for_const_parameter
          return IconData(code, fontFamily: 'MaterialIcons');
        }
        return Icons.build;
    }
  }
}
