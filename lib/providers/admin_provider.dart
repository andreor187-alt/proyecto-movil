import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/audit_log_model.dart';
import '../models/report_model.dart';
import '../models/security_event_model.dart';
import '../models/service_order_model.dart';
import '../services/firestore_service.dart';
import '../services/fraud_detection_service.dart';
import '../services/xlsx_builder.dart';
import '../widgets/brand_widgets.dart';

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

  final List<SecurityEventModel> _securityEvents = [];
  final List<BlockedIpModel> _blockedIps = [];
  StreamSubscription<List<AuditLogModel>>? _auditSub;
  StreamSubscription<List<ReportModel>>? _reportsSub;
  StreamSubscription<List<SecurityEventModel>>? _securitySub;
  StreamSubscription<List<BlockedIpModel>>? _blockedIpsSub;

  AdminProvider() {
    _initFirestoreStream();
  }

  void _initFirestoreStream() {
    try {
      _auditSub = FirestoreService().streamAuditLogs().listen((logsFromDb) {
        if (logsFromDb.isNotEmpty) {
          _auditLogs.clear();
          _auditLogs.addAll(logsFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[AdminProvider] Error en stream de auditoría: $e');
      });

      _reportsSub = FirestoreService().streamReports().listen((reportsFromDb) {
        if (reportsFromDb.isNotEmpty) {
          _reports.clear();
          _reports.addAll(reportsFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[AdminProvider] Error en stream de reportes: $e');
      });

      _securitySub = FirestoreService().streamSecurityEvents().listen((eventsFromDb) {
        _securityEvents
          ..clear()
          ..addAll(eventsFromDb);
        notifyListeners();
      }, onError: (e) {
        debugPrint('[AdminProvider] Error en stream de seguridad: $e');
      });

      _blockedIpsSub = FirestoreService().streamBlockedIps().listen((ipsFromDb) {
        _blockedIps
          ..clear()
          ..addAll(ipsFromDb);
        notifyListeners();
      }, onError: (e) {
        debugPrint('[AdminProvider] Error en stream de IPs bloqueadas: $e');
      });
    } catch (e) {
      debugPrint('[AdminProvider] Firestore no disponible: $e');
    }
  }

  @override
  void dispose() {
    _auditSub?.cancel();
    _reportsSub?.cancel();
    _securitySub?.cancel();
    _blockedIpsSub?.cancel();
    super.dispose();
  }

  List<AuditLogModel> get auditLogs => List.unmodifiable(_auditLogs);
  List<ReportModel> get reports => List.unmodifiable(_reports);
  List<SecurityEventModel> get securityEvents =>
      List.unmodifiable(_securityEvents);
  List<BlockedIpModel> get blockedIps => List.unmodifiable(_blockedIps);

  List<SecurityEventModel> get activeSecurityAlerts =>
      _securityEvents.where((e) => !e.isResolved).toList();

  int get failedQrAttemptsCount => _securityEvents
      .where((e) =>
          e.eventType == SecurityEventType.qrFailed ||
          e.eventType == SecurityEventType.qrLockout)
      .length;

  bool isIpBlocked(String? ip) {
    if (ip == null || ip.trim().isEmpty) return false;
    final clean = ip.trim();
    return _blockedIps.any((b) => b.ipAddress.trim() == clean);
  }

  /// Registra un evento de fraude/seguridad en Firestore y, si es de riesgo alto o crítico,
  /// deja constancia automática en el log oficial de auditoría.
  SecurityEventModel recordSecurityEvent({
    required SecurityEventType eventType,
    required SecurityRiskLevel riskLevel,
    required String userId,
    required String userName,
    String? targetOrderId,
    String? attemptedCode,
    required String ipAddress,
    required String details,
  }) {
    final event = SecurityEventModel(
      id: 'sec_${DateTime.now().microsecondsSinceEpoch}',
      eventType: eventType,
      riskLevel: riskLevel,
      userId: userId,
      userName: userName,
      targetOrderId: targetOrderId,
      attemptedCode: attemptedCode,
      ipAddress: ipAddress,
      platform: FraudDetectionService().currentPlatformLabel,
      details: details,
      isResolved: false,
      createdAt: DateTime.now(),
    );

    _securityEvents.insert(0, event);
    notifyListeners();

    try {
      FirestoreService().saveSecurityEvent(event).catchError((Object e) {
        debugPrint('[AdminProvider] Error guardando evento de seguridad: $e');
      });
    } catch (e) {
      debugPrint('[AdminProvider] Firestore no disponible para seguridad: $e');
    }

    if (riskLevel == SecurityRiskLevel.high ||
        riskLevel == SecurityRiskLevel.critical) {
      addAuditLog(
        adminId: 'sistema_antifraude',
        adminName: 'Sistema Antifraude',
        action: 'Alerta ${eventType.label} (${riskLevel.label})',
        target: '$userName (IP: $ipAddress)',
        details: details,
      );
    }

    return event;
  }

  void resolveSecurityEvent(
    String eventId, {
    required String adminName,
    String? resolutionNote,
  }) {
    final idx = _securityEvents.indexWhere((e) => e.id == eventId);
    if (idx == -1) return;
    final current = _securityEvents[idx];
    _securityEvents[idx] = current.copyWith(isResolved: true);
    FraudDetectionService().resetQrFailures(current.userId);
    notifyListeners();

    try {
      FirestoreService().resolveSecurityEvent(eventId, true).catchError((Object e) {
        debugPrint('[AdminProvider] Error resolviendo alerta: $e');
      });
    } catch (_) {}

    addAuditLog(
      adminId: 'admin_active',
      adminName: adminName,
      action: 'Cierre de Alerta Antifraude',
      target: '${current.eventType.label} — ${current.userName}',
      details: resolutionNote ?? 'Alerta revisada y marcada como resuelta (IP: ${current.ipAddress}).',
    );
  }

  void blockIp({
    required String ipAddress,
    required String reason,
    required String adminName,
  }) {
    final clean = ipAddress.trim();
    if (clean.isEmpty || clean == 'local/offline' || clean == 'desconocida') {
      return;
    }
    if (isIpBlocked(clean)) return;

    final model = BlockedIpModel(
      ipAddress: clean,
      reason: reason.trim().isNotEmpty
          ? reason.trim()
          : 'Bloqueo preventivo por actividad fraudulenta.',
      blockedByAdmin: adminName,
      blockedAt: DateTime.now(),
    );
    _blockedIps.insert(0, model);
    notifyListeners();

    try {
      FirestoreService().saveBlockedIp(model).catchError((Object e) {
        debugPrint('[AdminProvider] Error bloqueando IP: $e');
      });
    } catch (_) {}

    addAuditLog(
      adminId: 'admin_active',
      adminName: adminName,
      action: 'Bloqueo de IP Antifraude',
      target: clean,
      details: model.reason,
    );
  }

  void unblockIp({
    required String ipAddress,
    required String adminName,
  }) {
    final clean = ipAddress.trim();
    _blockedIps.removeWhere((b) => b.ipAddress.trim() == clean);
    notifyListeners();

    try {
      FirestoreService().deleteBlockedIp(clean).catchError((Object e) {
        debugPrint('[AdminProvider] Error desbloqueando IP: $e');
      });
    } catch (_) {}

    addAuditLog(
      adminId: 'admin_active',
      adminName: adminName,
      action: 'Desbloqueo de IP',
      target: clean,
      details: 'IP removida de la lista de bloqueo por administración.',
    );
  }

  List<AuditLogModel> getFilteredAuditLogs({
    DateTime? since,
    String query = '',
  }) {
    final cleanQuery = query.trim().toLowerCase();
    return _auditLogs.where((log) {
      if (since != null && log.timestamp.isBefore(since)) return false;
      if (cleanQuery.isNotEmpty) {
        final hay =
            '${log.action} ${log.target} ${log.details} ${log.adminName}'
                .toLowerCase();
        if (!hay.contains(cleanQuery)) return false;
      }
      return true;
    }).toList();
  }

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
      FirestoreService().logAudit(newLog).catchError((Object e) {
        debugPrint('[AdminProvider] Error asíncrono al guardar auditoría: $e');
      });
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

  /// Sanitiza texto para fuentes estándar Type1 (WinAnsi/Latin-1) de PDF
  String _safePdfText(String input) {
    final normalized = input
        .replaceAll('•', '-')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('‘', "'")
        .replaceAll('’', "'");

    final buffer = StringBuffer();
    for (final rune in normalized.runes) {
      if (rune >= 0x20 && rune <= 0xFF) {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString().trim();
  }

  /// Genera un libro Excel real (.xlsx) con 4 hojas estilizadas:
  /// Resumen Ejecutivo, Auditoría de Logs, Órdenes/Precios Reales y Alertas Antifraude.
  Uint8List generateExcelReportBytes({
    required int totalUsers,
    required int totalOffers,
    required int completedOrders,
    int activeOffers = 0,
    int suspendedUsers = 0,
    List<ServiceOrder> orders = const [],
    DateTime? since,
    String adminName = 'Ing. Carlos Guamán',
  }) {
    final now = DateTime.now();
    final filteredLogs = getFilteredAuditLogs(since: since);
    final filteredOrders = since == null
        ? orders
        : orders.where((o) => !o.createdAt.isBefore(since)).toList();
    final filteredAlerts = since == null
        ? _securityEvents
        : _securityEvents.where((e) => !e.createdAt.isBefore(since)).toList();

    final double totalRealRevenue = filteredOrders
        .where((o) => o.status == ServiceOrderStatus.completado)
        .fold(0.0, (acc, o) => acc + o.effectivePrice);

    final summarySheet = XlsxSheetData(
      name: 'Resumen_Ejecutivo',
      headers: ['Sección', 'Indicador', 'Valor', 'Observación'],
      rows: [
        ['Encabezado', 'Plataforma', 'FleaMarket Riobamba', 'Red de Oficios Calificados'],
        ['Encabezado', 'Fecha Generación', now.toIso8601String(), 'Chimborazo, Ecuador'],
        ['Encabezado', 'Responsable', adminName, 'Administración ESPOCH - FIE'],
        ['Operación', 'Usuarios Registrados', totalUsers, 'Clientes, prestadores y admins'],
        ['Operación', 'Cuentas Suspendidas', suspendedUsers, 'Accesos restringidos'],
        ['Operación', 'Ofertas Totales', totalOffers, 'Activas visibles: $activeOffers'],
        ['Operación', 'Servicios Validados QR', completedOrders, 'Órdenes completadas'],
        ['Finanzas', 'Volumen Validado (USD)', double.parse(totalRealRevenue.toStringAsFixed(2)), 'Suma de precios reales finales'],
        ['Moderación', 'Denuncias Totales', _reports.length, 'Pendientes: ${pendingReports.length}'],
        ['Antifraude', 'Alertas de Seguridad', filteredAlerts.length, 'Activas sin resolver: ${activeSecurityAlerts.length}'],
        ['Antifraude', 'Intentos QR Fallidos', failedQrAttemptsCount, 'Eventos QR registrados'],
        ['Antifraude', 'IPs Bloqueadas', _blockedIps.length, 'Bloqueo preventivo activo'],
      ],
    );

    final logsSheet = XlsxSheetData(
      name: 'Auditoria_Logs',
      headers: ['ID', 'Fecha y Hora', 'Acción', 'Objetivo', 'Responsable', 'Detalles'],
      rows: filteredLogs
          .map((log) => [
                log.id,
                log.timestamp.toIso8601String(),
                log.action,
                log.target,
                log.adminName,
                log.details,
              ])
          .toList(),
    );

    final ordersSheet = XlsxSheetData(
      name: 'Ordenes_Servicios',
      headers: [
        'Orden ID',
        'Servicio',
        'Categoría',
        'Cliente',
        'Prestador',
        'Tarifa Mín. (USD)',
        'Precio Real (USD)',
        'Materiales',
        'Estado',
        'QR Validado',
        'Fecha',
      ],
      rows: filteredOrders
          .map((o) => [
                o.id,
                o.offerTitle,
                o.categoryName,
                o.clientName,
                o.providerName,
                double.parse(o.agreedPrice.toStringAsFixed(2)),
                double.parse(o.effectivePrice.toStringAsFixed(2)),
                o.materialsMode?.shortLabel ?? 'Sin especificar',
                o.status.name.toUpperCase(),
                o.isQrValidated ? 'SI' : 'NO',
                o.createdAt.toIso8601String(),
              ])
          .toList(),
    );

    final fraudSheet = XlsxSheetData(
      name: 'Alertas_Fraude',
      headers: [
        'Evento ID',
        'Fecha y Hora',
        'Tipo de Evento',
        'Riesgo',
        'Usuario',
        'IP Registrada',
        'Plataforma',
        'Código Intentado',
        'Estado',
        'Detalles',
      ],
      rows: filteredAlerts
          .map((e) => [
                e.id,
                e.createdAt.toIso8601String(),
                e.eventType.label,
                e.riskLevel.label,
                e.userName,
                e.ipAddress,
                e.platform,
                e.attemptedCode ?? '-',
                e.isResolved ? 'RESUELTA' : 'ACTIVA',
                e.details,
              ])
          .toList(),
    );

    return XlsxWorkbookBuilder.buildWorkbook([
      summarySheet,
      logsSheet,
      ordersSheet,
      fraudSheet,
    ]);
  }

  /// Genera un documento PDF oficial real con métricas, moderación, antifraude y trazabilidad
  Future<Uint8List> generatePdfReport({
    required int totalUsers,
    required int totalOffers,
    required int completedOrders,
    int activeOffers = 0,
    int suspendedUsers = 0,
    DateTime? since,
    String adminName = 'Ing. Carlos Guamán',
  }) async {
    final filteredLogs = getFilteredAuditLogs(since: since);
    final filteredAlerts = since == null
        ? _securityEvents
        : _securityEvents.where((e) => !e.createdAt.isBefore(since)).toList();
    final pdf = pw.Document();
    final now = DateTime.now();
    final formattedDate =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final primaryColor = PdfColor.fromHex('#072B36');
    final accentBg = PdfColor.fromHex('#E4F3F1');
    final borderColor = PdfColor.fromHex('#CFD8DC');

    pw.MemoryImage? officialLogo;
    try {
      final data = await rootBundle.load(BrandLogo.officialAssetPath);
      officialLogo = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      officialLogo = null;
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: primaryColor,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (officialLogo != null) ...[
                    pw.Container(
                      width: 42,
                      height: 42,
                      padding: const pw.EdgeInsets.all(3),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.white,
                        borderRadius: pw.BorderRadius.circular(10),
                      ),
                      child: pw.Image(officialLogo, fit: pw.BoxFit.contain),
                    ),
                    pw.SizedBox(width: 12),
                  ],
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'REPORTE OFICIAL DE GESTION Y AUDITORIA',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 14.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'FleaMarket Riobamba - Chimborazo, Ecuador | ESPOCH - FIE',
                          style: const pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 9.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Responsable: ${_safePdfText(adminName)}',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
                pw.Text(
                  'Fecha de emision: $formattedDate',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              ],
            ),
            pw.Divider(color: borderColor),
          ],
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'Documento Oficial FleaMarket Riobamba - Pagina ${context.pageNumber} de ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          pw.Text(
            '1. RESUMEN DE METRICAS OPERATIVAS',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: primaryColor,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: pw.BoxDecoration(color: primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            border: pw.TableBorder.all(color: borderColor, width: 0.6),
            oddRowDecoration: pw.BoxDecoration(color: accentBg),
            headers: ['Indicador', 'Valor', 'Descripcion'],
            data: [
              ['Usuarios Registrados', '$totalUsers', 'Clientes, prestadores y administradores'],
              ['Cuentas Suspendidas', '$suspendedUsers', 'Usuarios con acceso bloqueado'],
              ['Ofertas Registradas', '$totalOffers', 'Total de servicios publicados en la plataforma'],
              ['Ofertas Activas', '$activeOffers', 'Publicaciones visibles en el mapa de Riobamba'],
              ['Servicios Validados QR', '$completedOrders', 'Trabajos completados con conformidad QR'],
              ['Denuncias Totales', '${_reports.length}', 'Pendientes por atender: ${pendingReports.length}'],
              ['Alertas Antifraude (QR/IP)', '${filteredAlerts.length}', 'Activas: ${activeSecurityAlerts.length} | IPs bloqueadas: ${_blockedIps.length}'],
            ],
          ),
          pw.SizedBox(height: 16),

          pw.Text(
            '2. MODERACION Y DENUNCIAS DE LA COMUNIDAD',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: primaryColor,
            ),
          ),
          pw.SizedBox(height: 6),
          if (_reports.isEmpty)
            pw.Text(
              'No existen denuncias registradas hasta la fecha.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.5,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(color: primaryColor),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              border: pw.TableBorder.all(color: borderColor, width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.2),
                1: const pw.FlexColumnWidth(2.6),
                2: const pw.FlexColumnWidth(1.2),
                3: const pw.FlexColumnWidth(1.4),
              },
              headers: ['Objetivo Reportado', 'Motivo', 'Estado', 'Fecha'],
              data: _reports.map((rep) {
                final f =
                    '${rep.createdAt.day.toString().padLeft(2, '0')}/${rep.createdAt.month.toString().padLeft(2, '0')}/${rep.createdAt.year}';
                return [
                  _safePdfText(rep.targetTitle),
                  _safePdfText(rep.reason),
                  rep.status.name.toUpperCase(),
                  f,
                ];
              }).toList(),
            ),
          pw.SizedBox(height: 16),

          pw.Text(
            '3. DETECCION DE FRAUDE (QR E IPs)',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: primaryColor,
            ),
          ),
          pw.SizedBox(height: 6),
          if (filteredAlerts.isEmpty)
            pw.Text(
              'Sin alertas de fraude registradas en el periodo.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.5,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(color: primaryColor),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              border: pw.TableBorder.all(color: borderColor, width: 0.5),
              headers: ['Evento', 'Riesgo', 'Usuario / IP', 'Estado'],
              data: filteredAlerts.take(20).map((e) {
                return [
                  _safePdfText(e.eventType.label),
                  _safePdfText(e.riskLevel.label),
                  _safePdfText('${e.userName} (${e.ipAddress})'),
                  e.isResolved ? 'RESUELTA' : 'ACTIVA',
                ];
              }).toList(),
            ),
          pw.SizedBox(height: 16),

          pw.Text(
            '4. HISTORIAL DE AUDITORIA Y TRAZABILIDAD',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: primaryColor,
            ),
          ),
          pw.SizedBox(height: 6),
          if (filteredLogs.isEmpty)
            pw.Text(
              'Sin registros de auditoria en el periodo seleccionado.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.5,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(color: primaryColor),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              border: pw.TableBorder.all(color: borderColor, width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(1.4),
                1: const pw.FlexColumnWidth(1.8),
                2: const pw.FlexColumnWidth(2.0),
                3: const pw.FlexColumnWidth(2.8),
              },
              headers: ['Fecha', 'Accion', 'Objetivo', 'Detalles'],
              data: filteredLogs.take(30).map((log) {
                final f =
                    '${log.timestamp.day.toString().padLeft(2, '0')}/${log.timestamp.month.toString().padLeft(2, '0')} '
                    '${log.timestamp.hour.toString().padLeft(2, '0')}:${log.timestamp.minute.toString().padLeft(2, '0')}';
                return [
                  f,
                  _safePdfText(log.action),
                  _safePdfText(log.target),
                  _safePdfText(log.details),
                ];
              }).toList(),
            ),
        ],
      ),
    );

    return pdf.save();
  }
}
