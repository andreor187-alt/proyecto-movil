import '../services/data_encryption_service.dart';

enum UserRole {
  cliente,
  prestador,
  admin,
}

enum IdentityStatus {
  sinSubir,
  pendiente,
  verificado,
  rechazado,
}

class UserModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final IdentityStatus identityStatus;
  final String? photoUrl;
  final String? cedulaNumber;
  final String? cedulaFrontUrl;
  final String? cedulaBackUrl;
  final String? cedulaImageSha256;
  final String? bio;
  final double rating;
  final int reviewsCount;
  final bool isSuspended;
  final String? suspensionReason;
  final DateTime? suspendedUntil;
  final String? fcmToken;
  final String? lastIpAddress;
  final DateTime? lastLoginAt;
  final List<String> portfolioUrls;
  final List<String> favoriteOfferIds;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.identityStatus = IdentityStatus.sinSubir,
    this.photoUrl,
    this.cedulaNumber,
    this.cedulaFrontUrl,
    this.cedulaBackUrl,
    this.cedulaImageSha256,
    this.bio,
    this.rating = 5.0,
    this.reviewsCount = 0,
    this.isSuspended = false,
    this.suspensionReason,
    this.suspendedUntil,
    this.fcmToken,
    this.lastIpAddress,
    this.lastLoginAt,
    this.portfolioUrls = const [],
    this.favoriteOfferIds = const [],
    required this.createdAt,
  });

  bool get isVerified => identityStatus == IdentityStatus.verificado;

  /// True si la cuenta está suspendida y (no tiene vencimiento o aún no expira).
  bool get isCurrentlySuspended =>
      isSuspended &&
      (suspendedUntil == null || suspendedUntil!.isAfter(DateTime.now()));

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    UserRole? role,
    IdentityStatus? identityStatus,
    String? photoUrl,
    String? cedulaNumber,
    String? cedulaFrontUrl,
    String? cedulaBackUrl,
    String? cedulaImageSha256,
    String? bio,
    double? rating,
    int? reviewsCount,
    bool? isSuspended,
    String? suspensionReason,
    DateTime? suspendedUntil,
    bool clearSuspensionMeta = false,
    String? fcmToken,
    String? lastIpAddress,
    DateTime? lastLoginAt,
    List<String>? portfolioUrls,
    List<String>? favoriteOfferIds,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      identityStatus: identityStatus ?? this.identityStatus,
      photoUrl: photoUrl ?? this.photoUrl,
      cedulaNumber: cedulaNumber ?? this.cedulaNumber,
      cedulaFrontUrl: cedulaFrontUrl ?? this.cedulaFrontUrl,
      cedulaBackUrl: cedulaBackUrl ?? this.cedulaBackUrl,
      cedulaImageSha256: cedulaImageSha256 ?? this.cedulaImageSha256,
      bio: bio ?? this.bio,
      rating: rating ?? this.rating,
      reviewsCount: reviewsCount ?? this.reviewsCount,
      isSuspended: isSuspended ?? this.isSuspended,
      suspensionReason:
          clearSuspensionMeta ? null : (suspensionReason ?? this.suspensionReason),
      suspendedUntil:
          clearSuspensionMeta ? null : (suspendedUntil ?? this.suspendedUntil),
      fcmToken: fcmToken ?? this.fcmToken,
      lastIpAddress: lastIpAddress ?? this.lastIpAddress,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      portfolioUrls: portfolioUrls ?? this.portfolioUrls,
      favoriteOfferIds: favoriteOfferIds ?? this.favoriteOfferIds,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'role': role.name,
      'identityStatus': identityStatus.name,
      'photoUrl': photoUrl,
      'cedulaNumber': (cedulaNumber != null && cedulaNumber!.trim().isNotEmpty)
          ? DataEncryptionService().encryptText(cedulaNumber!.trim())
          : cedulaNumber,
      'cedulaFrontUrl': cedulaFrontUrl,
      'cedulaBackUrl': cedulaBackUrl,
      'cedulaImageSha256': cedulaImageSha256,
      'bio': bio,
      'rating': rating,
      'reviewsCount': reviewsCount,
      'isSuspended': isSuspended,
      'suspensionReason': suspensionReason,
      'suspendedUntil': suspendedUntil?.toIso8601String(),
      'fcmToken': fcmToken,
      'lastIpAddress': lastIpAddress,
      'lastLoginAt': lastLoginAt?.toIso8601String(),
      'portfolioUrls': portfolioUrls,
      'favoriteOfferIds': favoriteOfferIds,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String? ?? '',
      role: UserRole.values.firstWhere(
        (e) => e.name == json['role'],
        orElse: () => UserRole.cliente,
      ),
      identityStatus: IdentityStatus.values.firstWhere(
        (e) => e.name == json['identityStatus'],
        orElse: () => IdentityStatus.sinSubir,
      ),
      photoUrl: json['photoUrl'] as String?,
      cedulaNumber: json['cedulaNumber'] != null
          ? DataEncryptionService().decryptText(json['cedulaNumber'] as String)
          : null,
      cedulaFrontUrl: json['cedulaFrontUrl'] as String?,
      cedulaBackUrl: json['cedulaBackUrl'] as String?,
      cedulaImageSha256: json['cedulaImageSha256'] as String?,
      bio: json['bio'] as String?,
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      reviewsCount: (json['reviewsCount'] as int?) ?? 0,
      isSuspended: (json['isSuspended'] as bool?) ?? false,
      suspensionReason: json['suspensionReason'] as String?,
      suspendedUntil: json['suspendedUntil'] != null
          ? DateTime.tryParse(json['suspendedUntil'] as String)
          : null,
      fcmToken: json['fcmToken'] as String?,
      lastIpAddress: json['lastIpAddress'] as String?,
      lastLoginAt: json['lastLoginAt'] != null
          ? DateTime.tryParse(json['lastLoginAt'] as String)
          : null,
      portfolioUrls: (json['portfolioUrls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      favoriteOfferIds: (json['favoriteOfferIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}
