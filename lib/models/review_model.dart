class ReviewModel {
  final String id;
  final String orderId;
  final String offerTitle;
  final String clientId;
  final String clientName;
  final String providerId;
  final double rating; // 1 to 5 stars
  final String comment;
  final DateTime createdAt;

  const ReviewModel({
    required this.id,
    required this.orderId,
    required this.offerTitle,
    required this.clientId,
    required this.clientName,
    required this.providerId,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'orderId': orderId,
      'offerTitle': offerTitle,
      'clientId': clientId,
      'clientName': clientName,
      'providerId': providerId,
      'rating': rating,
      'comment': comment,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ReviewModel.fromJson(Map<String, dynamic> json) {
    return ReviewModel(
      id: json['id'] as String? ?? '',
      orderId: json['orderId'] as String? ?? '',
      offerTitle: json['offerTitle'] as String? ?? '',
      clientId: json['clientId'] as String? ?? '',
      clientName: json['clientName'] as String? ?? '',
      providerId: json['providerId'] as String? ?? '',
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      comment: json['comment'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}
