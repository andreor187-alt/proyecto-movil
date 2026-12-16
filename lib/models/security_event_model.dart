enum SecurityRiskLevel {
  low,
  medium,
  high,
  critical,
}

extension SecurityRiskLevelX on SecurityRiskLevel {
  String get label {
    switch (this) {
      case SecurityRiskLevel.low:
        return 'BAJO';
      case SecurityRiskLevel.medium:
        return 'MEDIO';
      case SecurityRiskLevel.high:
        return 'ALTO';
      case SecurityRiskLevel.critical:
        return 'CRÍTICO';
    }
  }
}

enum SecurityEventType {
  qrFailed,
  qrLockout,
  sameIpQr,
  multiAccountIp,
  loginFailed,
  reportThreshold,
  aiContentBlock,
  ipBlocked,
}

extension SecurityEventTypeX on SecurityEventType {
  String get label {
    switch (this) {
      case SecurityEventType.qrFailed:
        return 'Intento QR Fallido';
      case SecurityEventType.qrLockout:
        return 'Bloqueo QR (Fuerza Bruta)';
      case SecurityEventType.sameIpQr:
        return 'Auto-validación QR (Misma IP)';
      case SecurityEventType.multiAccountIp:
        return 'Múltiples Cuentas en IP';
      case SecurityEventType.loginFailed:
        return 'Intentos Fallidos de Acceso';
      case SecurityEventType.reportThreshold:
        return 'Acumulación de Denuncias';
      case SecurityEventType.aiContentBlock:
        return 'Bloqueo de Moderación IA';
      case SecurityEventType.ipBlocked:
        return 'Acceso desde IP Bloqueada';
    }
  }
}

class SecurityEventModel {
  final String id;
  final SecurityEventType eventType;
  final SecurityRiskLevel riskLevel;
  final String userId;
  final String userName;
  final String? targetOrderId;
  final String? attemptedCode;
  final String ipAddress;
  final String platform;
  final String details;
  final bool isResolved;
  final DateTime createdAt;

  const SecurityEventModel({
    required this.id,
    required this.eventType,
    required this.riskLevel,
    required this.userId,
    required this.userName,
    this.targetOrderId,
    this.attemptedCode,
    required this.ipAddress,
    required this.platform,
    required this.details,
    this.isResolved = false,
    required this.createdAt,
  });

  SecurityEventModel copyWith({
    String? id,
    SecurityEventType? eventType,
    SecurityRiskLevel? riskLevel,
    String? userId,
    String? userName,
    String? targetOrderId,
    String? attemptedCode,
    String? ipAddress,
    String? platform,
    String? details,
    bool? isResolved,
    DateTime? createdAt,
  }) {
    return SecurityEventModel(
      id: id ?? this.id,
      eventType: eventType ?? this.eventType,
      riskLevel: riskLevel ?? this.riskLevel,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      targetOrderId: targetOrderId ?? this.targetOrderId,
      attemptedCode: attemptedCode ?? this.attemptedCode,
      ipAddress: ipAddress ?? this.ipAddress,
      platform: platform ?? this.platform,
      details: details ?? this.details,
      isResolved: isResolved ?? this.isResolved,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'eventType': eventType.name,
      'riskLevel': riskLevel.name,
      'userId': userId,
      'userName': userName,
      'targetOrderId': targetOrderId,
      'attemptedCode': attemptedCode,
      'ipAddress': ipAddress,
      'platform': platform,
      'details': details,
      'isResolved': isResolved,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory SecurityEventModel.fromJson(Map<String, dynamic> json) {
    return SecurityEventModel(
      id: json['id'] as String? ?? '',
      eventType: SecurityEventType.values.firstWhere(
        (e) => e.name == json['eventType'],
        orElse: () => SecurityEventType.qrFailed,
      ),
      riskLevel: SecurityRiskLevel.values.firstWhere(
        (e) => e.name == json['riskLevel'],
        orElse: () => SecurityRiskLevel.medium,
      ),
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? 'Usuario',
      targetOrderId: json['targetOrderId'] as String?,
      attemptedCode: json['attemptedCode'] as String?,
      ipAddress: json['ipAddress'] as String? ?? 'desconocida',
      platform: json['platform'] as String? ?? 'app',
      details: json['details'] as String? ?? '',
      isResolved: json['isResolved'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}

class BlockedIpModel {
  final String ipAddress;
  final String reason;
  final String blockedByAdmin;
  final DateTime blockedAt;

  const BlockedIpModel({
    required this.ipAddress,
    required this.reason,
    required this.blockedByAdmin,
    required this.blockedAt,
  });

  String get docId => ipAddress.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  Map<String, dynamic> toJson() => {
        'ipAddress': ipAddress,
        'reason': reason,
        'blockedByAdmin': blockedByAdmin,
        'blockedAt': blockedAt.toIso8601String(),
      };

  factory BlockedIpModel.fromJson(Map<String, dynamic> json) => BlockedIpModel(
        ipAddress: json['ipAddress'] as String? ?? '',
        reason: json['reason'] as String? ?? 'Actividad fraudulenta detectada',
        blockedByAdmin: json['blockedByAdmin'] as String? ?? 'Administrador',
        blockedAt: DateTime.tryParse(json['blockedAt'] ?? '') ?? DateTime.now(),
      );
}
