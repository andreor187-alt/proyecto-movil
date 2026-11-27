import 'package:flutter/material.dart';
import '../models/audit_log_model.dart';
import '../models/report_model.dart';
import '../services/firestore_service.dart';

class AdminProvider extends ChangeNotifier {
  final List<AuditLogModel> _auditLogs = [
    AuditLogModel(
      id: 'log_01',
      adminId: 'user_admin_01',
      adminName: 'Ing. Carlos Guamán',
      action: 'Aprobación de Cédula',
      target: 'Mateo Yucta (C.I. 0604123456)',
      details: 'Documento de identidad verificado con Registro Civil de Chimborazo.',
      timestamp: DateTime.now().subtract(const Duration(days: 2, hours: 3)),
    ),
    AuditLogModel(
      id: 'log_02',
      adminId: 'user_admin_01',
      adminName: 'Ing. Carlos Guamán',
      action: 'Alta de Categoría',
      target: 'Cerrajería y Soldadura',
      details: 'Creación de categoría con 3 subcategorías autorizadas para Riobamba.',
      timestamp: DateTime.now().subtract(const Duration(days: 5)),
    ),
    AuditLogModel(
      id: 'log_03',
      adminId: 'user_admin_01',
      adminName: 'Ing. Carlos Guamán',
      action: 'Revisión de Reporte',
      target: 'Publicación #offer_99',
      details: 'Publicación con contenido fuera de norma eliminada preventivamente.',
      timestamp: DateTime.now().subtract(const Duration(days: 8)),
    ),
  ];

  final List<ReportModel> _reports = [
    ReportModel(
      id: 'rep_01',
      reporterId: 'user_cliente_01',
      reporterName: 'Johanna Párraga',
      targetType: ReportTargetType.publicacion,
      targetId: 'offer_03',
      targetTitle: 'Albañilería general, pegado de cerámica y pintura',
      targetUserId: 'user_prestador_02',
      reason: 'Precio engañoso y falta de herramientas descritas',
      details: 'El trabajador indicó un precio por día en el chat que no correspondía con lo publicado en la oferta.',
      status: ReportStatus.pendiente,
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
    ),
    ReportModel(
      id: 'rep_02',
      reporterId: 'user_prestador_01',
      reporterName: 'Mateo Yucta',
      targetType: ReportTargetType.usuario,
      targetId: 'user_fake_01',
      targetTitle: 'Cuenta sospechosa / Spam',
      targetUserId: 'user_fake_01',
      reason: 'Intentos reiterados de contacto falso en Riobamba',
      details: 'Solicitan datos personales fuera de la plataforma sin requerir un trabajo real.',
      status: ReportStatus.pendiente,
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  AdminProvider() {
    _initFirestoreStream();
  }

  void _initFirestoreStream() {
    try {
      FirestoreService().streamAuditLogs().listen((logsFromDb) {
        if (logsFromDb.isNotEmpty) {
          _auditLogs.clear();
          _auditLogs.addAll(logsFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[AdminProvider] Error en stream de auditoría: $e');
      });

      FirestoreService().streamReports().listen((reportsFromDb) {
        if (reportsFromDb.isNotEmpty) {
          _reports.clear();
          _reports.addAll(reportsFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[AdminProvider] Error en stream de reportes: $e');
      });
    } catch (e) {
      debugPrint('[AdminProvider] Firestore no disponible: $e');
    }
  }

  List<AuditLogModel> get auditLogs => List.unmodifiable(_auditLogs);
  List<ReportModel> get reports => List.unmodifiable(_reports);

  List<ReportModel> get pendingReports =>
      _reports.where((r) => r.status == ReportStatus.pendiente).toList();

  void addAuditLog({
    required String adminId,
    required String adminName,
    required String action,
    required String target,
    required String details,
  }) {
    final newLog = AuditLogModel(
      id: 'log_${DateTime.now().millisecondsSinceEpoch}',
      adminId: adminId,
      adminName: adminName,
      action: action,
      target: target,
      details: details,
      timestamp: DateTime.now(),
    );
    _auditLogs.insert(0, newLog);
    notifyListeners();
    try {
      FirestoreService().logAudit(newLog);
    } catch (e) {
      debugPrint('[AdminProvider] Error al guardar auditoría en Firestore: $e');
    }
  }

  void submitReport(ReportModel report) {
    _reports.insert(0, report);
    notifyListeners();
    try {
      FirestoreService().saveReport(report);
    } catch (e) {
      debugPrint('[AdminProvider] Error al guardar reporte en Firestore: $e');
    }
  }

  void resolveReport({
    required String reportId,
    required ReportStatus newStatus,
    required String adminName,
    required String resolutionNotes,
  }) {
    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index != -1) {
      final rep = _reports[index];
      _reports[index] = rep.copyWith(status: newStatus);

      addAuditLog(
        adminId: 'admin_active',
        adminName: adminName,
        action: 'Gestión de Denuncia (${newStatus.name.toUpperCase()})',
        target: rep.targetTitle,
        details: resolutionNotes,
      );

      notifyListeners();
      try {
        FirestoreService().updateReportStatus(reportId, newStatus);
      } catch (e) {
        debugPrint('[AdminProvider] Error al actualizar reporte en Firestore: $e');
      }
    }
  }

  /// Generate simulated export consolidated report text
  String generateExportReport({
    required int totalUsers,
    required int totalOffers,
    required int completedOrders,
  }) {
    final now = DateTime.now();
    final buffer = StringBuffer();
    buffer.writeln('====================================================');
    buffer.writeln('       INFORME CONSOLIDADO DE GESTIÓN FLEAMARKET    ');
    buffer.writeln('          CIUDAD DE RIOBAMBA - CHIMBORAZO           ');
    buffer.writeln('====================================================');
    buffer.writeln('Fecha de Generación: ${now.day}/${now.month}/${now.year} ${now.hour}:${now.minute.toString().padLeft(2, '0')}');
    buffer.writeln('Autoridad Administrativa: Ing. Carlos Guamán');
    buffer.writeln('Entidad: ESPOCH - Tecnologías de la Información');
    buffer.writeln('----------------------------------------------------');
    buffer.writeln('1. MÉTRICAS DE PLATAFORMA EN RIOBAMBA:');
    buffer.writeln('   - Usuarios Registrados: $totalUsers');
    buffer.writeln('   - Ofertas Ocasionales Activas: $totalOffers');
    buffer.writeln('   - Servicios Completados con Código QR: $completedOrders');
    buffer.writeln('   - Disponibilidad del Servicio: 99.8%');
    buffer.writeln('----------------------------------------------------');
    buffer.writeln('2. ESTADO DE REPORTES Y MODERACIÓN:');
    buffer.writeln('   - Reportes Recibidos: ${_reports.length}');
    buffer.writeln('   - Reportes Pendientes: ${pendingReports.length}');
    buffer.writeln('----------------------------------------------------');
    buffer.writeln('3. HISTORIAL DE AUDITORÍA Y TRAZABILIDAD (Últimos logs):');
    for (final log in _auditLogs.take(5)) {
      buffer.writeln('   * [${log.timestamp.toString().substring(0, 16)}] ${log.action}: ${log.target}');
      buffer.writeln('     Detalle: ${log.details}');
    }
    buffer.writeln('====================================================');
    buffer.writeln('Fin del documento oficial de auditoría.');
    return buffer.toString();
  }

  /// Genera un informe en formato CSV estructurado (compatible con Excel / Hojas de cálculo)
  String generateCsvReport({
    required int totalUsers,
    required int totalOffers,
    required int completedOrders,
  }) {
    final now = DateTime.now();
    final buffer = StringBuffer();
    buffer.writeln('SECCION;PARAMETRO;VALOR;OBSERVACION');
    buffer.writeln('ENCABEZADO;Plataforma;FleaMarket Riobamba;Servicios Ocasionales');
    buffer.writeln('ENCABEZADO;Fecha Generacion;"${now.toIso8601String()}";Riobamba - Ecuador');
    buffer.writeln('ENCABEZADO;Institucion;ESPOCH - FIE;Computacion Movil');
    buffer.writeln('ENCABEZADO;Responsable;Administracion FleaMarket;Validado');
    buffer.writeln('METRICAS;Usuarios Registrados;$totalUsers;Clientes y Prestadores');
    buffer.writeln('METRICAS;Ofertas Activas;$totalOffers;Sectores de Riobamba');
    buffer.writeln('METRICAS;Servicios Validados QR;$completedOrders;Completados exitosamente');
    buffer.writeln('METRICAS;Denuncias Totales;${_reports.length};Comunidad');
    buffer.writeln('METRICAS;Denuncias Pendientes;${pendingReports.length};Revision requerida');
    buffer.writeln('');
    buffer.writeln('AUDITORIA_ID;FECHA;ACCION;OBJETIVO_AFECTADO;ADMIN_RESPONSABLE;DETALLES');
    for (final log in _auditLogs) {
      final safeTarget = log.target.replaceAll(';', ',');
      final safeDetails = log.details.replaceAll(';', ',');
      final safeAdmin = log.adminName.replaceAll(';', ',');
      buffer.writeln('${log.id};"${log.timestamp.toIso8601String()}";"${log.action}";"$safeTarget";"$safeAdmin";"$safeDetails"');
    }
    return buffer.toString();
  }
}
