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
  final String? bio;
  final double rating;
  final int reviewsCount;
  final bool isSuspended;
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
    this.bio,
    this.rating = 5.0,
    this.reviewsCount = 0,
    this.isSuspended = false,
    required this.createdAt,
  });

  bool get isVerified => identityStatus == IdentityStatus.verificado;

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
    String? bio,
    double? rating,
    int? reviewsCount,
    bool? isSuspended,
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
      bio: bio ?? this.bio,
      rating: rating ?? this.rating,
      reviewsCount: reviewsCount ?? this.reviewsCount,
      isSuspended: isSuspended ?? this.isSuspended,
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
      'cedulaNumber': cedulaNumber,
      'cedulaFrontUrl': cedulaFrontUrl,
      'cedulaBackUrl': cedulaBackUrl,
      'bio': bio,
      'rating': rating,
      'reviewsCount': reviewsCount,
      'isSuspended': isSuspended,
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
      cedulaNumber: json['cedulaNumber'] as String?,
      cedulaFrontUrl: json['cedulaFrontUrl'] as String?,
      cedulaBackUrl: json['cedulaBackUrl'] as String?,
      bio: json['bio'] as String?,
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      reviewsCount: (json['reviewsCount'] as int?) ?? 0,
      isSuspended: (json['isSuspended'] as bool?) ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}
