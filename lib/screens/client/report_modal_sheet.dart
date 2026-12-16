import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/report_model.dart';
import '../../models/security_event_model.dart';
import '../../models/user_model.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';

class ReportModalSheet extends StatefulWidget {
  final ReportTargetType targetType;
  final String targetId;
  final String targetTitle;
  final String targetUserId;

  const ReportModalSheet({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.targetUserId,
  });

  static void show(
    BuildContext context, {
    required ReportTargetType targetType,
    required String targetId,
    required String targetTitle,
    required String targetUserId,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReportModalSheet(
        targetType: targetType,
        targetId: targetId,
        targetTitle: targetTitle,
        targetUserId: targetUserId,
      ),
    );
  }

  @override
  State<ReportModalSheet> createState() => _ReportModalSheetState();
}

class _ReportModalSheetState extends State<ReportModalSheet> {
  final _reasonController = TextEditingController();
  final _detailsController = TextEditingController();

  final List<String> _predefinedReasons = [
    'Publicación engañosa o información falsa',
    'Precio abusivo o diferente al acordado',
    'Conducta inapropiada o falta de respeto',
    'Sospecha de estafa o suplantación de identidad',
    'Incumplimiento de horario acordado en Riobamba',
  ];

  String? _selectedReason;

  @override
  void dispose() {
    _reasonController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _selectedReason ?? _reasonController.text.trim();
    final details = _detailsController.text.trim();

    if (reason.isEmpty || details.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor especifica el motivo y los detalles de la denuncia.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);

    final report = ReportModel(
      id: 'rep_${DateTime.now().millisecondsSinceEpoch}',
      reporterId: auth.currentUser?.id ?? 'anon',
      reporterName: auth.currentUser?.name ?? 'Usuario Anónimo',
      targetType: widget.targetType,
      targetId: widget.targetId,
      targetTitle: widget.targetTitle,
      targetUserId: widget.targetUserId,
      reason: reason,
      details: details,
      createdAt: DateTime.now(),
    );

    adminProv.submitReport(report);

    // Notificar en tiempo real a todos los administradores
    final adminIds = auth.allUsers
        .where((u) => u.role == UserRole.admin)
        .map((u) => u.id)
        .toSet();
    if (adminIds.isEmpty) adminIds.add('user_admin_01');
    for (final adminId in adminIds) {
      notifProv.addNotification(
        targetUserId: adminId,
        type: 'system',
        relatedId: report.id,
        title: 'Nueva denuncia recibida',
        message:
            '${report.reporterName} reportó "${report.targetTitle}" — Motivo: $reason.',
      );
    }

    // Regla preventiva: >= 3 denuncias pendientes de distintos usuarios -> alerta de riesgo alto
    final distinctPendingReporters = adminProv.reports
        .where((r) =>
            r.targetUserId == widget.targetUserId &&
            r.status == ReportStatus.pendiente)
        .map((r) => r.reporterId)
        .toSet();
    if (distinctPendingReporters.length >= 3 &&
        widget.targetUserId.isNotEmpty) {
      adminProv.recordSecurityEvent(
        eventType: SecurityEventType.reportThreshold,
        riskLevel: SecurityRiskLevel.high,
        userId: widget.targetUserId,
        userName: widget.targetTitle,
        ipAddress: auth.currentUser?.lastIpAddress ?? 'app',
        details:
            'Cuenta/publicación acumuló ${distinctPendingReporters.length} denuncias pendientes de usuarios distintos. Requiere revisión inmediata.',
      );
    }

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Reporte enviado al equipo de administración para revisión.'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.borderOf(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.errorSoftOf(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.flag_rounded,
                        color: AppColors.errorOf(context), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reportar a Moderación',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        Text(
                          widget.targetTitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondaryOf(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Selecciona el motivo principal:',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedReason,
                hint: const Text('Seleccionar motivo...'),
                isExpanded: true,
                items: _predefinedReasons.map((r) {
                  return DropdownMenuItem(
                    value: r,
                    child: Text(r, style: const TextStyle(fontSize: 13)),
                  );
                }).toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedReason = val;
                  });
                },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _detailsController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Detalles adicionales y contexto *',
                  hintText: 'Describe lo sucedido para que el administrador pueda investigar...',
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.send_rounded, size: 18, color: Colors.white),
                label: const Text('Enviar Reporte a Moderación'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
