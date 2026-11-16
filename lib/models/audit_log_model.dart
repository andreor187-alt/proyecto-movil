class AuditLogModel {
  final String id;
  final String adminId;
  final String adminName;
  final String action; // e.g., 'Aprobación de Cédula', 'Bloqueo de Usuario', 'Eliminación de Publicación'
  final String target; // affected user or offer
  final String details;
  final DateTime timestamp;

  const AuditLogModel({
    required this.id,
    required this.adminId,
    required this.adminName,
    required this.action,
    required this.target,
    required this.details,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'adminId': adminId,
      'adminName': adminName,
      'action': action,
      'target': target,
      'details': details,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: json['id'] as String? ?? '',
      adminId: json['adminId'] as String? ?? '',
      adminName: json['adminName'] as String? ?? '',
      action: json['action'] as String? ?? '',
      target: json['target'] as String? ?? '',
      details: json['details'] as String? ?? '',
      timestamp: DateTime.tryParse(json['timestamp'] ?? '') ?? DateTime.now(),
    );
  }
}
