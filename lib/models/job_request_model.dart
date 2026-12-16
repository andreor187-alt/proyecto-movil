enum JobRequestStatus {
  abierta,
  asignada,
  cancelada,
}

enum JobBidStatus {
  pendiente,
  aceptada,
  rechazada,
  cerrada,
}

/// Cotización / propuesta enviada por un prestador sobre una necesidad abierta del cliente.
/// El precio (`proposedPrice`) lo define el prestador al revisar el requerimiento.
class JobBid {
  final String id;
  final String requestId;
  final String providerId;
  final String providerName;
  final String providerPhone;
  final double providerRating;
  final bool providerIsVerified;
  final double proposedPrice;
  final String message;
  final String estimatedArrival;
  final String availableTime;
  final JobBidStatus status;
  final DateTime createdAt;

  const JobBid({
    required this.id,
    required this.requestId,
    required this.providerId,
    required this.providerName,
    required this.providerPhone,
    this.providerRating = 5.0,
    this.providerIsVerified = false,
    required this.proposedPrice,
    required this.message,
    this.estimatedArrival = 'Hoy',
    this.availableTime = '',
    this.status = JobBidStatus.pendiente,
    required this.createdAt,
  });

  JobBid copyWith({
    String? id,
    String? requestId,
    String? providerId,
    String? providerName,
    String? providerPhone,
    double? providerRating,
    bool? providerIsVerified,
    double? proposedPrice,
    String? message,
    String? estimatedArrival,
    String? availableTime,
    JobBidStatus? status,
    DateTime? createdAt,
  }) {
    return JobBid(
      id: id ?? this.id,
      requestId: requestId ?? this.requestId,
      providerId: providerId ?? this.providerId,
      providerName: providerName ?? this.providerName,
      providerPhone: providerPhone ?? this.providerPhone,
      providerRating: providerRating ?? this.providerRating,
      providerIsVerified: providerIsVerified ?? this.providerIsVerified,
      proposedPrice: proposedPrice ?? this.proposedPrice,
      message: message ?? this.message,
      estimatedArrival: estimatedArrival ?? this.estimatedArrival,
      availableTime: availableTime ?? this.availableTime,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'requestId': requestId,
      'providerId': providerId,
      'providerName': providerName,
      'providerPhone': providerPhone,
      'providerRating': providerRating,
      'providerIsVerified': providerIsVerified,
      'proposedPrice': proposedPrice,
      'message': message,
      'estimatedArrival': estimatedArrival,
      'availableTime': availableTime,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory JobBid.fromJson(Map<String, dynamic> json) {
    return JobBid(
      id: json['id'] as String? ?? '',
      requestId: json['requestId'] as String? ?? '',
      providerId: json['providerId'] as String? ?? '',
      providerName: json['providerName'] as String? ?? 'Prestador',
      providerPhone: json['providerPhone'] as String? ?? '',
      providerRating: (json['providerRating'] as num?)?.toDouble() ?? 5.0,
      providerIsVerified: json['providerIsVerified'] as bool? ?? false,
      proposedPrice: (json['proposedPrice'] as num?)?.toDouble() ?? 0.0,
      message: json['message'] as String? ?? '',
      estimatedArrival: json['estimatedArrival'] as String? ?? 'Hoy',
      availableTime: json['availableTime'] as String? ?? '',
      status: JobBidStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => JobBidStatus.pendiente,
      ),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// Necesidad de trabajo publicada por un cliente (sin precio fijo) con ubicación exacta GPS/pin
/// para que los prestadores la visualicen en el mapa y envíen sus cotizaciones.
/// Desaparece del mapa automáticamente cuando pasa de `abierta` a `asignada` o `cancelada`.
class JobRequest {
  final String id;
  final String clientId;
  final String clientName;
  final String clientPhone;
  final String categoryId;
  final String categoryName;
  final String title;
  final String description;
  final String? photoUrl;
  final double latitude;
  final double longitude;
  final String addressReference;
  final DateTime scheduledDate;
  final JobRequestStatus status;
  final List<JobBid> bids;
  final String? acceptedBidId;
  final String? linkedOrderId;
  final DateTime createdAt;

  const JobRequest({
    required this.id,
    required this.clientId,
    required this.clientName,
    this.clientPhone = '',
    required this.categoryId,
    required this.categoryName,
    required this.title,
    required this.description,
    this.photoUrl,
    required this.latitude,
    required this.longitude,
    this.addressReference = '',
    required this.scheduledDate,
    this.status = JobRequestStatus.abierta,
    this.bids = const [],
    this.acceptedBidId,
    this.linkedOrderId,
    required this.createdAt,
  });

  int get pendingBidsCount =>
      bids.where((b) => b.status == JobBidStatus.pendiente).length;

  JobBid? getBidByProvider(String providerId) {
    for (final bid in bids) {
      if (bid.providerId == providerId) return bid;
    }
    return null;
  }

  JobRequest copyWith({
    String? id,
    String? clientId,
    String? clientName,
    String? clientPhone,
    String? categoryId,
    String? categoryName,
    String? title,
    String? description,
    String? photoUrl,
    double? latitude,
    double? longitude,
    String? addressReference,
    DateTime? scheduledDate,
    JobRequestStatus? status,
    List<JobBid>? bids,
    String? acceptedBidId,
    String? linkedOrderId,
    DateTime? createdAt,
  }) {
    return JobRequest(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      clientName: clientName ?? this.clientName,
      clientPhone: clientPhone ?? this.clientPhone,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      title: title ?? this.title,
      description: description ?? this.description,
      photoUrl: photoUrl ?? this.photoUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      addressReference: addressReference ?? this.addressReference,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      status: status ?? this.status,
      bids: bids ?? this.bids,
      acceptedBidId: acceptedBidId ?? this.acceptedBidId,
      linkedOrderId: linkedOrderId ?? this.linkedOrderId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'clientId': clientId,
      'clientName': clientName,
      'clientPhone': clientPhone,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'title': title,
      'description': description,
      'photoUrl': photoUrl,
      'latitude': latitude,
      'longitude': longitude,
      'addressReference': addressReference,
      'scheduledDate': scheduledDate.toIso8601String(),
      'status': status.name,
      'bids': bids.map((b) => b.toJson()).toList(),
      'acceptedBidId': acceptedBidId,
      'linkedOrderId': linkedOrderId,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory JobRequest.fromJson(Map<String, dynamic> json) {
    final rawBids = json['bids'] as List<dynamic>? ?? const [];
    return JobRequest(
      id: json['id'] as String? ?? '',
      clientId: json['clientId'] as String? ?? '',
      clientName: json['clientName'] as String? ?? 'Cliente',
      clientPhone: json['clientPhone'] as String? ?? '',
      categoryId: json['categoryId'] as String? ?? '',
      categoryName: json['categoryName'] as String? ?? 'Oficio General',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      photoUrl: json['photoUrl'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble() ?? -1.6635,
      longitude: (json['longitude'] as num?)?.toDouble() ?? -78.6546,
      addressReference: json['addressReference'] as String? ?? '',
      scheduledDate:
          DateTime.tryParse(json['scheduledDate'] as String? ?? '') ??
              DateTime.now(),
      status: JobRequestStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => JobRequestStatus.abierta,
      ),
      bids: rawBids
          .whereType<Map>()
          .map((m) => JobBid.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      acceptedBidId: json['acceptedBidId'] as String?,
      linkedOrderId: json['linkedOrderId'] as String?,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
              DateTime.now(),
    );
  }
}
