enum CategorySuggestionStatus { pendiente, aprobada, rechazada }

class CategorySuggestion {
  final String id;
  final String suggestedName;
  final String description;
  final List<String> sampleTasks;
  final String providerId;
  final String providerName;
  final String providerEmail;
  final CategorySuggestionStatus status;
  final String? adminNotes;
  final String? createdCategoryId;
  final DateTime createdAt;
  final DateTime? reviewedAt;

  const CategorySuggestion({
    required this.id,
    required this.suggestedName,
    required this.description,
    required this.sampleTasks,
    required this.providerId,
    required this.providerName,
    this.providerEmail = '',
    this.status = CategorySuggestionStatus.pendiente,
    this.adminNotes,
    this.createdCategoryId,
    required this.createdAt,
    this.reviewedAt,
  });

  CategorySuggestion copyWith({
    String? id,
    String? suggestedName,
    String? description,
    List<String>? sampleTasks,
    String? providerId,
    String? providerName,
    String? providerEmail,
    CategorySuggestionStatus? status,
    String? adminNotes,
    String? createdCategoryId,
    DateTime? createdAt,
    DateTime? reviewedAt,
  }) {
    return CategorySuggestion(
      id: id ?? this.id,
      suggestedName: suggestedName ?? this.suggestedName,
      description: description ?? this.description,
      sampleTasks: sampleTasks ?? this.sampleTasks,
      providerId: providerId ?? this.providerId,
      providerName: providerName ?? this.providerName,
      providerEmail: providerEmail ?? this.providerEmail,
      status: status ?? this.status,
      adminNotes: adminNotes ?? this.adminNotes,
      createdCategoryId: createdCategoryId ?? this.createdCategoryId,
      createdAt: createdAt ?? this.createdAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'suggestedName': suggestedName,
      'description': description,
      'sampleTasks': sampleTasks,
      'providerId': providerId,
      'providerName': providerName,
      'providerEmail': providerEmail,
      'status': status.name,
      'adminNotes': adminNotes,
      'createdCategoryId': createdCategoryId,
      'createdAt': createdAt.toIso8601String(),
      'reviewedAt': reviewedAt?.toIso8601String(),
    };
  }

  factory CategorySuggestion.fromJson(Map<String, dynamic> json) {
    return CategorySuggestion(
      id: json['id'] as String? ?? '',
      suggestedName: json['suggestedName'] as String? ?? '',
      description: json['description'] as String? ?? '',
      sampleTasks: (json['sampleTasks'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList() ??
          const [],
      providerId: json['providerId'] as String? ?? '',
      providerName: json['providerName'] as String? ?? 'Prestador',
      providerEmail: json['providerEmail'] as String? ?? '',
      status: CategorySuggestionStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => CategorySuggestionStatus.pendiente,
      ),
      adminNotes: json['adminNotes'] as String?,
      createdCategoryId: json['createdCategoryId'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      reviewedAt: json['reviewedAt'] != null
          ? DateTime.tryParse(json['reviewedAt'] as String)
          : null,
    );
  }
}
