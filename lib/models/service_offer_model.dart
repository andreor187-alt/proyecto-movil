class ServiceOffer {
  final String id;
  final String providerId;
  final String providerName;
  final double providerRating;
  final String providerPhone;
  final bool providerIsVerified;
  final String title;
  final String description;
  final String categoryId;
  final String categoryName;
  final String subcategory;
  final double priceRef;
  final String schedule;
  final double latitude;
  final double longitude;
  final String sectorName;
  final bool isActive;
  final bool isModerated;
  final DateTime createdAt;

  const ServiceOffer({
    required this.id,
    required this.providerId,
    required this.providerName,
    required this.providerRating,
    required this.providerPhone,
    required this.providerIsVerified,
    required this.title,
    required this.description,
    required this.categoryId,
    required this.categoryName,
    required this.subcategory,
    required this.priceRef,
    required this.schedule,
    required this.latitude,
    required this.longitude,
    required this.sectorName,
    this.isActive = true,
    this.isModerated = false,
    required this.createdAt,
  });

  ServiceOffer copyWith({
    String? id,
    String? providerId,
    String? providerName,
    double? providerRating,
    String? providerPhone,
    bool? providerIsVerified,
    String? title,
    String? description,
    String? categoryId,
    String? categoryName,
    String? subcategory,
    double? priceRef,
    String? schedule,
    double? latitude,
    double? longitude,
    String? sectorName,
    bool? isActive,
    bool? isModerated,
    DateTime? createdAt,
  }) {
    return ServiceOffer(
      id: id ?? this.id,
      providerId: providerId ?? this.providerId,
      providerName: providerName ?? this.providerName,
      providerRating: providerRating ?? this.providerRating,
      providerPhone: providerPhone ?? this.providerPhone,
      providerIsVerified: providerIsVerified ?? this.providerIsVerified,
      title: title ?? this.title,
      description: description ?? this.description,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      subcategory: subcategory ?? this.subcategory,
      priceRef: priceRef ?? this.priceRef,
      schedule: schedule ?? this.schedule,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      sectorName: sectorName ?? this.sectorName,
      isActive: isActive ?? this.isActive,
      isModerated: isModerated ?? this.isModerated,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'providerId': providerId,
      'providerName': providerName,
      'providerRating': providerRating,
      'providerPhone': providerPhone,
      'providerIsVerified': providerIsVerified,
      'title': title,
      'description': description,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'subcategory': subcategory,
      'priceRef': priceRef,
      'schedule': schedule,
      'latitude': latitude,
      'longitude': longitude,
      'sectorName': sectorName,
      'isActive': isActive,
      'isModerated': isModerated,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ServiceOffer.fromJson(Map<String, dynamic> json) {
    return ServiceOffer(
      id: json['id'] as String? ?? '',
      providerId: json['providerId'] as String? ?? '',
      providerName: json['providerName'] as String? ?? '',
      providerRating: (json['providerRating'] as num?)?.toDouble() ?? 5.0,
      providerPhone: json['providerPhone'] as String? ?? '',
      providerIsVerified: json['providerIsVerified'] as bool? ?? false,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      categoryId: json['categoryId'] as String? ?? '',
      categoryName: json['categoryName'] as String? ?? '',
      subcategory: json['subcategory'] as String? ?? '',
      priceRef: (json['priceRef'] as num?)?.toDouble() ?? 0.0,
      schedule: json['schedule'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? -1.6709,
      longitude: (json['longitude'] as num?)?.toDouble() ?? -78.6472,
      sectorName: json['sectorName'] as String? ?? '',
      isActive: json['isActive'] as bool? ?? true,
      isModerated: json['isModerated'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}
