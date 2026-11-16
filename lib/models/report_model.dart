enum ReportStatus {
  pendiente,
  revisado,
  sancionado,
  descartado,
}

enum ReportTargetType {
  publicacion,
  usuario,
}

class ReportModel {
  final String id;
  final String reporterId;
  final String reporterName;
  final ReportTargetType targetType;
  final String targetId;
  final String targetTitle; // Title of the offer or user name
  final String targetUserId; // The person being reported
  final String reason;
  final String details;
  final ReportStatus status;
  final DateTime createdAt;

  const ReportModel({
    required this.id,
    required this.reporterId,
    required this.reporterName,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.targetUserId,
    required this.reason,
    required this.details,
    this.status = ReportStatus.pendiente,
    required this.createdAt,
  });

  ReportModel copyWith({
    String? id,
    String? reporterId,
    String? reporterName,
    ReportTargetType? targetType,
    String? targetId,
    String? targetTitle,
    String? targetUserId,
    String? reason,
    String? details,
    ReportStatus? status,
    DateTime? createdAt,
  }) {
    return ReportModel(
      id: id ?? this.id,
      reporterId: reporterId ?? this.reporterId,
      reporterName: reporterName ?? this.reporterName,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      targetTitle: targetTitle ?? this.targetTitle,
      targetUserId: targetUserId ?? this.targetUserId,
      reason: reason ?? this.reason,
      details: details ?? this.details,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'reporterId': reporterId,
      'reporterName': reporterName,
      'targetType': targetType.name,
      'targetId': targetId,
      'targetTitle': targetTitle,
      'targetUserId': targetUserId,
      'reason': reason,
      'details': details,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    return ReportModel(
      id: json['id'] as String? ?? '',
      reporterId: json['reporterId'] as String? ?? '',
      reporterName: json['reporterName'] as String? ?? '',
      targetType: ReportTargetType.values.firstWhere(
        (e) => e.name == json['targetType'],
        orElse: () => ReportTargetType.publicacion,
      ),
      targetId: json['targetId'] as String? ?? '',
      targetTitle: json['targetTitle'] as String? ?? '',
      targetUserId: json['targetUserId'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
      details: json['details'] as String? ?? '',
      status: ReportStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ReportStatus.pendiente,
      ),
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}
