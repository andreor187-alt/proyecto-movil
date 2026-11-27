enum ServiceOrderStatus {
  pendiente,
  enProgreso,
  completado,
  cancelado,
}

class ServiceOrder {
  final String id;
  final String offerId;
  final String offerTitle;
  final String categoryName;
  final String clientId;
  final String clientName;
  final String providerId;
  final String providerName;
  final String providerPhone;
  final double agreedPrice;
  final DateTime scheduledDate;
  final ServiceOrderStatus status;
  final String qrVerificationCode; // Unique token validated when scanned
  final bool isQrValidated;
  final bool clientReviewed;
  final String? cancellationReason;
  final DateTime createdAt;
  final DateTime? completedAt;

  const ServiceOrder({
    required this.id,
    required this.offerId,
    required this.offerTitle,
    required this.categoryName,
    required this.clientId,
    required this.clientName,
    required this.providerId,
    required this.providerName,
    required this.providerPhone,
    required this.agreedPrice,
    required this.scheduledDate,
    this.status = ServiceOrderStatus.pendiente,
    required this.qrVerificationCode,
    this.isQrValidated = false,
    this.clientReviewed = false,
    this.cancellationReason,
    required this.createdAt,
    this.completedAt,
  });

  ServiceOrder copyWith({
    String? id,
    String? offerId,
    String? offerTitle,
    String? categoryName,
    String? clientId,
    String? clientName,
    String? providerId,
    String? providerName,
    String? providerPhone,
    double? agreedPrice,
    DateTime? scheduledDate,
    ServiceOrderStatus? status,
    String? qrVerificationCode,
    bool? isQrValidated,
    bool? clientReviewed,
    String? cancellationReason,
    DateTime? createdAt,
    DateTime? completedAt,
  }) {
    return ServiceOrder(
      id: id ?? this.id,
      offerId: offerId ?? this.offerId,
      offerTitle: offerTitle ?? this.offerTitle,
      categoryName: categoryName ?? this.categoryName,
      clientId: clientId ?? this.clientId,
      clientName: clientName ?? this.clientName,
      providerId: providerId ?? this.providerId,
      providerName: providerName ?? this.providerName,
      providerPhone: providerPhone ?? this.providerPhone,
      agreedPrice: agreedPrice ?? this.agreedPrice,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      status: status ?? this.status,
      qrVerificationCode: qrVerificationCode ?? this.qrVerificationCode,
      isQrValidated: isQrValidated ?? this.isQrValidated,
      clientReviewed: clientReviewed ?? this.clientReviewed,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'offerId': offerId,
      'offerTitle': offerTitle,
      'categoryName': categoryName,
      'clientId': clientId,
      'clientName': clientName,
      'providerId': providerId,
      'providerName': providerName,
      'providerPhone': providerPhone,
      'agreedPrice': agreedPrice,
      'scheduledDate': scheduledDate.toIso8601String(),
      'status': status.name,
      'qrVerificationCode': qrVerificationCode,
      'isQrValidated': isQrValidated,
      'clientReviewed': clientReviewed,
      'cancellationReason': cancellationReason,
      'createdAt': createdAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  factory ServiceOrder.fromJson(Map<String, dynamic> json) {
    return ServiceOrder(
      id: json['id'] as String? ?? '',
      offerId: json['offerId'] as String? ?? '',
      offerTitle: json['offerTitle'] as String? ?? '',
      categoryName: json['categoryName'] as String? ?? '',
      clientId: json['clientId'] as String? ?? '',
      clientName: json['clientName'] as String? ?? '',
      providerId: json['providerId'] as String? ?? '',
      providerName: json['providerName'] as String? ?? '',
      providerPhone: json['providerPhone'] as String? ?? '',
      agreedPrice: (json['agreedPrice'] as num?)?.toDouble() ?? 0.0,
      scheduledDate: DateTime.tryParse(json['scheduledDate'] ?? '') ?? DateTime.now(),
      status: ServiceOrderStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ServiceOrderStatus.pendiente,
      ),
      qrVerificationCode: json['qrVerificationCode'] as String? ?? '',
      isQrValidated: json['isQrValidated'] as bool? ?? false,
      clientReviewed: json['clientReviewed'] as bool? ?? false,
      cancellationReason: json['cancellationReason'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'])
          : null,
    );
  }
}
