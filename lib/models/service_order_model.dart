enum ServiceOrderStatus {
  pendiente,
  enProgreso,
  completado,
  cancelado,
}

enum MaterialsResponsibility {
  none,
  client,
  provider,
}

extension MaterialsResponsibilityX on MaterialsResponsibility {
  String get label {
    switch (this) {
      case MaterialsResponsibility.none:
        return 'Solo mano de obra (sin materiales)';
      case MaterialsResponsibility.client:
        return 'El cliente dio los materiales';
      case MaterialsResponsibility.provider:
        return 'El prestador incluyó materiales';
    }
  }

  String get shortLabel {
    switch (this) {
      case MaterialsResponsibility.none:
        return 'Solo mano de obra';
      case MaterialsResponsibility.client:
        return 'Materiales del cliente';
      case MaterialsResponsibility.provider:
        return 'Prestador puso materiales';
    }
  }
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
  final double agreedPrice; // Tarifa mínima o estimada inicial
  final double? finalPrice; // Precio real liquidado al cerrar con QR
  final double? laborPrice; // Mano de obra real al cerrar
  final double? materialsCost; // Costo de materiales si el prestador los proveyó
  final MaterialsResponsibility? materialsMode;
  final String? materialsDetail;
  final DateTime scheduledDate;
  final ServiceOrderStatus status;
  final String qrVerificationCode; // Unique token validated when scanned
  final bool isQrValidated;
  final bool clientReviewed;
  final String? cancellationReason;
  final String? serviceSummary;
  final String? problemPhotoUrl;
  final double? workLatitude;
  final double? workLongitude;
  final String? workAddressReference;
  final DateTime? providerMarkedDoneAt;
  final DateTime createdAt;
  final DateTime? completedAt;

  /// Precio vigente del servicio: usa el precio real liquidado si existe, o la tarifa mínima/estimada.
  double get effectivePrice =>
      (finalPrice != null && finalPrice! > 0) ? finalPrice! : agreedPrice;

  bool get hasFinalSettlement => finalPrice != null && finalPrice! > 0;

  double get effectiveLaborPrice =>
      laborPrice ??
      (materialsMode == MaterialsResponsibility.provider &&
              materialsCost != null
          ? (effectivePrice - materialsCost!).clamp(0.0, double.infinity)
          : effectivePrice);

  double get effectiveMaterialsCost =>
      materialsMode == MaterialsResponsibility.provider
          ? (materialsCost ?? 0.0)
          : 0.0;

  bool get hasWorkLocation => workLatitude != null && workLongitude != null;
  bool get isReadyForQr =>
      status == ServiceOrderStatus.enProgreso && providerMarkedDoneAt != null;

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
    this.finalPrice,
    this.laborPrice,
    this.materialsCost,
    this.materialsMode,
    this.materialsDetail,
    required this.scheduledDate,
    this.status = ServiceOrderStatus.pendiente,
    required this.qrVerificationCode,
    this.isQrValidated = false,
    this.clientReviewed = false,
    this.cancellationReason,
    this.serviceSummary,
    this.problemPhotoUrl,
    this.workLatitude,
    this.workLongitude,
    this.workAddressReference,
    this.providerMarkedDoneAt,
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
    double? finalPrice,
    double? laborPrice,
    double? materialsCost,
    MaterialsResponsibility? materialsMode,
    String? materialsDetail,
    DateTime? scheduledDate,
    ServiceOrderStatus? status,
    String? qrVerificationCode,
    bool? isQrValidated,
    bool? clientReviewed,
    String? cancellationReason,
    String? serviceSummary,
    String? problemPhotoUrl,
    double? workLatitude,
    double? workLongitude,
    String? workAddressReference,
    DateTime? providerMarkedDoneAt,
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
      finalPrice: finalPrice ?? this.finalPrice,
      laborPrice: laborPrice ?? this.laborPrice,
      materialsCost: materialsCost ?? this.materialsCost,
      materialsMode: materialsMode ?? this.materialsMode,
      materialsDetail: materialsDetail ?? this.materialsDetail,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      status: status ?? this.status,
      qrVerificationCode: qrVerificationCode ?? this.qrVerificationCode,
      isQrValidated: isQrValidated ?? this.isQrValidated,
      clientReviewed: clientReviewed ?? this.clientReviewed,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      serviceSummary: serviceSummary ?? this.serviceSummary,
      problemPhotoUrl: problemPhotoUrl ?? this.problemPhotoUrl,
      workLatitude: workLatitude ?? this.workLatitude,
      workLongitude: workLongitude ?? this.workLongitude,
      workAddressReference: workAddressReference ?? this.workAddressReference,
      providerMarkedDoneAt: providerMarkedDoneAt ?? this.providerMarkedDoneAt,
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
      'finalPrice': finalPrice,
      'laborPrice': laborPrice,
      'materialsCost': materialsCost,
      'materialsMode': materialsMode?.name,
      'materialsDetail': materialsDetail,
      'scheduledDate': scheduledDate.toIso8601String(),
      'status': status.name,
      'qrVerificationCode': qrVerificationCode,
      'isQrValidated': isQrValidated,
      'clientReviewed': clientReviewed,
      'cancellationReason': cancellationReason,
      'serviceSummary': serviceSummary,
      'problemPhotoUrl': problemPhotoUrl,
      'workLatitude': workLatitude,
      'workLongitude': workLongitude,
      'workAddressReference': workAddressReference,
      'providerMarkedDoneAt': providerMarkedDoneAt?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  factory ServiceOrder.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final rawQr = (json['qrVerificationCode'] as String? ?? '').trim();
    final rawMode = json['materialsMode'] as String?;
    MaterialsResponsibility? parsedMode;
    if (rawMode != null && rawMode.isNotEmpty) {
      for (final mode in MaterialsResponsibility.values) {
        if (mode.name == rawMode) {
          parsedMode = mode;
          break;
        }
      }
    }

    return ServiceOrder(
      id: id,
      offerId: json['offerId'] as String? ?? '',
      offerTitle: json['offerTitle'] as String? ?? '',
      categoryName: json['categoryName'] as String? ?? '',
      clientId: json['clientId'] as String? ?? '',
      clientName: json['clientName'] as String? ?? '',
      providerId: json['providerId'] as String? ?? '',
      providerName: json['providerName'] as String? ?? '',
      providerPhone: json['providerPhone'] as String? ?? '',
      agreedPrice: (json['agreedPrice'] as num?)?.toDouble() ?? 0.0,
      finalPrice: (json['finalPrice'] as num?)?.toDouble(),
      laborPrice: (json['laborPrice'] as num?)?.toDouble(),
      materialsCost: (json['materialsCost'] as num?)?.toDouble(),
      materialsMode: parsedMode,
      materialsDetail: json['materialsDetail'] as String?,
      scheduledDate: DateTime.tryParse(json['scheduledDate'] ?? '') ?? DateTime.now(),
      status: ServiceOrderStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ServiceOrderStatus.pendiente,
      ),
      qrVerificationCode: rawQr.isNotEmpty ? rawQr : 'FM-VAL-$id',
      isQrValidated: json['isQrValidated'] as bool? ?? false,
      clientReviewed: json['clientReviewed'] as bool? ?? false,
      cancellationReason: json['cancellationReason'] as String?,
      serviceSummary: json['serviceSummary'] as String?,
      problemPhotoUrl: json['problemPhotoUrl'] as String?,
      workLatitude: (json['workLatitude'] as num?)?.toDouble(),
      workLongitude: (json['workLongitude'] as num?)?.toDouble(),
      workAddressReference: json['workAddressReference'] as String?,
      providerMarkedDoneAt: json['providerMarkedDoneAt'] != null
          ? DateTime.tryParse(json['providerMarkedDoneAt'] as String)
          : null,
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'])
          : null,
    );
  }
}
