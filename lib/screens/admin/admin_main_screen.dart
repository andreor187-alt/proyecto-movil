import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/image_helper.dart';
import '../../core/utils/notification_router.dart';
import '../../models/category_model.dart';
import '../../models/category_suggestion_model.dart';
import '../../models/job_request_model.dart';
import '../../models/report_model.dart';
import '../../models/review_model.dart';
import '../../models/security_event_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/job_requests_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/app_update_service.dart';
import '../../services/content_moderation_service.dart';
import '../../services/fcm_push_service.dart';
import '../../services/report_export_service.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/realtime_push_listener.dart';
import '../../widgets/reviews_summary_card.dart';
import '../../widgets/star_rating_widget.dart';
import '../client/provider_profile_screen.dart';
import '../profile/edit_profile_screen.dart';

class AdminMainScreen extends StatefulWidget {
  const AdminMainScreen({super.key});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  int _currentIndex = 0;

  // Moderation sub-tabs: 0 = Denuncias, 1 = Usuarios
  int _moderationSubTab = 0;
  String _reportStatusFilter = 'todas'; // todas | pendientes | resueltas
  String _userStatusFilter = 'todos'; // todos | activos | suspendidos
  final TextEditingController _userSearchController = TextEditingController();
  String _userSearchQuery = '';

  // Audit sub-tabs: 0 = Logs del Sistema, 1 = Auditoría de Reseñas, 2 = Antifraude (QR / IPs)
  int _auditSubTab = 0;
  String _auditLogFilter = 'todos'; // todos | cuentas | cedulas | fraude | reportes
  String _auditDateRange = 'todo'; // hoy | 7d | 30d | todo
  final TextEditingController _auditSearchController = TextEditingController();
  String _auditSearchQuery = '';
  bool _onlyLowRatingReviews = false;

  DateTime? _resolveSinceForRange(String rangeKey) {
    final now = DateTime.now();
    switch (rangeKey) {
      case 'hoy':
        return DateTime(now.year, now.month, now.day);
      case '7d':
        return now.subtract(const Duration(days: 7));
      case '30d':
        return now.subtract(const Duration(days: 30));
      default:
        return null;
    }
  }

  @override
  void dispose() {
    _userSearchController.dispose();
    _auditSearchController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DIÁLOGOS EJECUTIVOS (EXPORTACIÓN PDF/CSV/TXT, PUSH MASIVO, SANCIONES)
  // ═══════════════════════════════════════════════════════════════════════════

  void _showExportReportDialog() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final offers = Provider.of<OffersProvider>(context, listen: false);
    final orders = Provider.of<OrdersProvider>(context, listen: false);
    final adminProv = Provider.of<AdminProvider>(context, listen: false);

    final completedCount = orders.orders
        .where((o) => o.status == ServiceOrderStatus.completado)
        .length;
    final suspendedCount = auth.allUsers.where((u) => u.isSuspended).length;

    final reportContent = adminProv.generateExportReport(
      totalUsers: auth.allUsers.length,
      totalOffers: offers.allOffers.length,
      completedOrders: completedCount,
    );

    final csvContent = adminProv.generateCsvReport(
      totalUsers: auth.allUsers.length,
      totalOffers: offers.allOffers.length,
      completedOrders: completedCount,
    );

    bool isDownloading = false;
    String exportPeriod = _auditDateRange;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> runExport({
              required String formatLabel,
              required String auditAction,
              required Future<String> Function() exportFn,
            }) async {
              setDialogState(() => isDownloading = true);
              try {
                final savedLocation = await exportFn();

                adminProv.addAuditLog(
                  adminId: auth.currentUser?.id ?? 'admin',
                  adminName: auth.currentUser?.name ?? 'Admin',
                  action: auditAction,
                  target: savedLocation.split(RegExp(r'[\\/]')).last,
                  details: 'Archivo guardado físicamente en: $savedLocation',
                );

                if (!mounted) return;
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                _showDownloadSuccessDialog(savedLocation, formatLabel);
              } catch (e) {
                if (dialogCtx.mounted) {
                  setDialogState(() => isDownloading = false);
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error al guardar archivo: $e'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              }
            }

            return AlertDialog(
              title: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.secondarySoftOf(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: AppColors.secondary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Exportar Reporte Oficial',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Previsualización del consolidado de auditoría (FleaMarket Riobamba):',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 175,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedOf(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          reportContent,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Período del informe:',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in const [
                          ('todo', 'Todo'),
                          ('hoy', 'Hoy'),
                          ('7d', '7 días'),
                          ('30d', '30 días'),
                        ])
                          ChoiceChip(
                            label: Text(entry.$2, style: const TextStyle(fontSize: 11)),
                            selected: exportPeriod == entry.$1,
                            onSelected: (_) => setDialogState(() => exportPeriod = entry.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Selecciona el formato físico para guardar en tu dispositivo:',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: isDownloading
                            ? null
                            : () => runExport(
                                  formatLabel: 'PDF Oficial (.pdf)',
                                  auditAction: 'Descarga Física PDF',
                                  exportFn: () async {
                                    final pdfBytes =
                                        await adminProv.generatePdfReport(
                                      totalUsers: auth.allUsers.length,
                                      totalOffers: offers.allOffers.length,
                                      completedOrders: completedCount,
                                      activeOffers: offers.activeOffers.length,
                                      suspendedUsers: suspendedCount,
                                      since: _resolveSinceForRange(exportPeriod),
                                      adminName: auth.currentUser?.name ??
                                          'Ing. Carlos Guamán',
                                    );
                                    return ReportExportService()
                                        .saveReportBytes(
                                      bytes: pdfBytes,
                                      extension: 'pdf',
                                      customPrefix:
                                          'reporte_oficial_fleamarket',
                                    );
                                  },
                                ),
                        icon: isDownloading
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: const Text(
                          'Descargar PDF Oficial',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: isDownloading
                            ? null
                            : () => runExport(
                                  formatLabel: 'Excel Real (.xlsx — 4 hojas)',
                                  auditAction: 'Descarga Física Excel (.xlsx)',
                                  exportFn: () async {
                                    final xlsxBytes =
                                        adminProv.generateExcelReportBytes(
                                      totalUsers: auth.allUsers.length,
                                      totalOffers: offers.allOffers.length,
                                      completedOrders: completedCount,
                                      activeOffers: offers.activeOffers.length,
                                      suspendedUsers: suspendedCount,
                                      orders: orders.orders,
                                      since: _resolveSinceForRange(exportPeriod),
                                      adminName: auth.currentUser?.name ??
                                          'Ing. Carlos Guamán',
                                    );
                                    return ReportExportService()
                                        .saveReportBytes(
                                      bytes: xlsxBytes,
                                      extension: 'xlsx',
                                      customPrefix:
                                          'reporte_excel_fleamarket',
                                    );
                                  },
                                ),
                        icon: const Icon(Icons.grid_on_rounded, size: 18),
                        label: const Text(
                          'Descargar Excel (.xlsx · 4 hojas)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.success,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isDownloading
                                ? null
                                : () => runExport(
                                      formatLabel:
                                          'CSV (Hojas de cálculo)',
                                      auditAction: 'Descarga Física CSV',
                                      exportFn: () => ReportExportService()
                                          .saveReportText(
                                        content: csvContent,
                                        extension: 'csv',
                                        customPrefix:
                                            'reporte_fleamarket_riobamba',
                                      ),
                                    ),
                            icon: const Icon(
                              Icons.table_chart_rounded,
                              size: 16,
                              color: AppColors.success,
                            ),
                            label: const Text(
                              'CSV',
                              style: TextStyle(
                                color: AppColors.success,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.success),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isDownloading
                                ? null
                                : () => runExport(
                                      formatLabel: 'Texto Plano (TXT)',
                                      auditAction: 'Descarga Física TXT',
                                      exportFn: () => ReportExportService()
                                          .saveReportText(
                                        content: reportContent,
                                        extension: 'txt',
                                        customPrefix:
                                            'reporte_auditoria_fleamarket',
                                      ),
                                    ),
                            icon: const Icon(
                              Icons.description_outlined,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            label: const Text(
                              'Texto (TXT)',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.primary),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isDownloading ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cerrar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDownloadSuccessDialog(String filePath, String formatName) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppColors.success, size: 24),
              SizedBox(width: 8),
              Text(
                'Archivo Guardado',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'El reporte en formato $formatName fue generado y descargado físicamente con éxito.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              Text(
                'Ubicación física en el dispositivo:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.elevatedOf(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: SelectableText(
                  filePath,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Entendido'),
            ),
          ],
        );
      },
    );
  }

  void _showSuspendUserDialog(BuildContext context, UserModel user) {
    final reasonController = TextEditingController(
      text: 'Incumplimiento de las normas comunitarias de Riobamba.',
    );
    final formKey = GlobalKey<FormState>();
    String selectedDurationKey = 'indefinida';

    Duration? resolveDuration(String key) {
      switch (key) {
        case '24h':
          return const Duration(hours: 24);
        case '7d':
          return const Duration(days: 7);
        case '30d':
          return const Duration(days: 30);
        default:
          return null;
      }
    }

    String durationLabel(String key) {
      switch (key) {
        case '24h':
          return '24 horas';
        case '7d':
          return '7 días';
        case '30d':
          return '30 días';
        default:
          return 'Indefinida';
      }
    }

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.block_rounded,
                        color: AppColors.error, size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Suspender Cuenta',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '¿Deseas bloquear el acceso a ${user.name}?',
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${user.email} • Rol: ${user.role.name.toUpperCase()}',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondaryOf(context)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'El usuario verá el motivo y duración en la pantalla restrictiva y sus ofertas se ocultarán del mapa.',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMutedOf(context)),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Duración de la suspensión:',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final key in const [
                            '24h',
                            '7d',
                            '30d',
                            'indefinida'
                          ])
                            ChoiceChip(
                              label: Text(durationLabel(key),
                                  style: const TextStyle(fontSize: 11)),
                              selected: selectedDurationKey == key,
                              onSelected: (_) => setDialogState(
                                  () => selectedDurationKey = key),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: reasonController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Motivo de la sanción *',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Ingresa un motivo'
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;
                    final reason = reasonController.text.trim();
                    final dur = resolveDuration(selectedDurationKey);
                    final durText = durationLabel(selectedDurationKey);

                    final auth =
                        Provider.of<AuthProvider>(context, listen: false);
                    final offers =
                        Provider.of<OffersProvider>(context, listen: false);
                    final admin =
                        Provider.of<AdminProvider>(context, listen: false);
                    final notif = Provider.of<NotificationsProvider>(context,
                        listen: false);

                    auth.toggleAccountSuspension(
                      user.id,
                      true,
                      reason: reason,
                      duration: dur,
                    );
                    offers.hideOffersByProvider(user.id, true);

                    admin.addAuditLog(
                      adminId: auth.currentUser?.id ?? 'admin',
                      adminName: auth.currentUser?.name ?? 'Admin',
                      action: 'Suspensión de Cuenta ($durText)',
                      target: '${user.name} (${user.email})',
                      details: 'Motivo: $reason',
                    );

                    notif.addNotification(
                      targetUserId: user.id,
                      title: 'Cuenta Suspendida ($durText)',
                      message:
                          'Tu cuenta en FleaMarket Riobamba ha sido bloqueada ($durText). Motivo: $reason',
                      type: 'suspension',
                    );

                    Navigator.pop(dialogCtx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'Cuenta de ${user.name} suspendida ($durText).'),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Suspender Ahora'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showReactivateUserDialog(BuildContext context, UserModel user) {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.lock_open_rounded,
                  color: AppColors.success,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Reactivar Cuenta',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Reactivar la cuenta de ${user.name}?',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${user.email} • Rol: ${user.role.name.toUpperCase()}',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondaryOf(context)),
              ),
              const SizedBox(height: 10),
              Text(
                'El usuario recuperará el acceso inmediato a la app y sus ofertas volverán a estar visibles en el mapa y listado de Riobamba.',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondaryOf(context)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final auth = Provider.of<AuthProvider>(context, listen: false);
                final offers = Provider.of<OffersProvider>(context, listen: false);
                final admin = Provider.of<AdminProvider>(context, listen: false);
                final notif =
                    Provider.of<NotificationsProvider>(context, listen: false);

                auth.toggleAccountSuspension(user.id, false);
                offers.hideOffersByProvider(user.id, false);

                admin.addAuditLog(
                  adminId: auth.currentUser?.id ?? 'admin',
                  adminName: auth.currentUser?.name ?? 'Admin',
                  action: 'Reactivación de Cuenta',
                  target: '${user.name} (${user.email})',
                  details: 'Cuenta reactivada tras apelación o resolución.',
                );

                notif.addNotification(
                  targetUserId: user.id,
                  title: '¡Cuenta Reactivada!',
                  message:
                      'Tu cuenta en FleaMarket Riobamba ha sido reactivada. Ya puedes volver a usar la aplicación.',
                  type: 'reactivation',
                );

                Navigator.pop(dialogCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Cuenta de ${user.name} reactivada con éxito.'),
                    backgroundColor: AppColors.success,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
              ),
              child: const Text('Reactivar'),
            ),
          ],
        );
      },
    );
  }

  String _roleDisplayLabel(UserRole role) {
    switch (role) {
      case UserRole.cliente:
        return 'Cliente';
      case UserRole.prestador:
        return 'Prestador';
      case UserRole.admin:
        return 'Administrador';
    }
  }

  String _roleDescription(UserRole role) {
    switch (role) {
      case UserRole.cliente:
        return 'Puede solicitar servicios, comparar ofertas y calificar trabajos.';
      case UserRole.prestador:
        return 'Puede publicar servicios, ver solicitudes de sus oficios y cotizar.';
      case UserRole.admin:
        return 'Acceso total al panel de moderación, métricas, auditoría y roles.';
    }
  }

  IconData _roleIcon(UserRole role) {
    switch (role) {
      case UserRole.cliente:
        return Icons.person_rounded;
      case UserRole.prestador:
        return Icons.engineering_rounded;
      case UserRole.admin:
        return Icons.admin_panel_settings_rounded;
    }
  }

  void _showChangeUserRoleDialog(BuildContext context, UserModel user) {
    UserRole selectedRole = user.role;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final isPromotingToAdmin =
                selectedRole == UserRole.admin && user.role != UserRole.admin;
            final hasChanges = selectedRole != user.role;

            return AlertDialog(
              title: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.manage_accounts_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Cambiar Rol de Usuario',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${user.email} • Actual: ${_roleDisplayLabel(user.role)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Selecciona el nuevo rol:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final role in UserRole.values) ...[
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setDialogState(() => selectedRole = role),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: selectedRole == role
                                ? (role == UserRole.admin
                                    ? const Color(0xFF6A1B9A)
                                        .withValues(alpha: 0.08)
                                    : AppColors.primarySoftOf(context))
                                : AppColors.surfaceOf(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selectedRole == role
                                  ? (role == UserRole.admin
                                      ? const Color(0xFF6A1B9A)
                                      : AppColors.primary)
                                  : AppColors.borderOf(context),
                              width: selectedRole == role ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _roleIcon(role),
                                size: 20,
                                color: role == UserRole.admin
                                    ? const Color(0xFF6A1B9A)
                                    : AppColors.primaryDark,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _roleDisplayLabel(role),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _roleDescription(role),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color:
                                            AppColors.textSecondaryOf(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                selectedRole == role
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                size: 20,
                                color: selectedRole == role
                                    ? (role == UserRole.admin
                                        ? const Color(0xFF6A1B9A)
                                        : AppColors.primary)
                                    : AppColors.textMutedOf(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (isPromotingToAdmin) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Estás otorgando permisos de Administrador. Esta cuenta podrá moderar usuarios, aprobar identidades y gestionar roles.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textPrimaryOf(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: !hasChanges
                      ? null
                      : () {
                          final auth =
                              Provider.of<AuthProvider>(context, listen: false);
                          final admin = Provider.of<AdminProvider>(context,
                              listen: false);
                          final notif = Provider.of<NotificationsProvider>(
                            context,
                            listen: false,
                          );

                          final previousLabel = _roleDisplayLabel(user.role);
                          final newLabel = _roleDisplayLabel(selectedRole);
                          final changed =
                              auth.updateUserRole(user.id, selectedRole);

                          if (changed) {
                            admin.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Cambio de Rol',
                              target: '${user.name} (${user.email})',
                              details:
                                  'Rol actualizado de $previousLabel a $newLabel.',
                            );
                            notif.addNotification(
                              targetUserId: user.id,
                              title: 'Rol de cuenta actualizado',
                              message:
                                  'Un administrador cambió tu rol en FleaMarket Riobamba de $previousLabel a $newLabel.',
                              type: 'system',
                            );
                          }

                          Navigator.pop(dialogCtx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                changed
                                    ? 'Rol de ${user.name} actualizado a $newLabel.'
                                    : 'No se pudo actualizar el rol de ${user.name}.',
                              ),
                              backgroundColor:
                                  changed ? AppColors.success : AppColors.error,
                            ),
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: selectedRole == UserRole.admin
                        ? const Color(0xFF6A1B9A)
                        : AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Guardar Rol'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showMassNotificationDialog() {
    final titleController = TextEditingController();
    final messageController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primarySoftOf(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.campaign_rounded,
                  color: AppColors.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Comunicado Masivo Push',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Emite un comunicado oficial instantáneo a todos los clientes y prestadores activos en Riobamba:',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondaryOf(context)),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Título del Comunicado *',
                    prefixIcon: Icon(Icons.title_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Mensaje de la Notificación *',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                final t = titleController.text.trim();
                final m = messageController.text.trim();
                if (t.isNotEmpty && m.isNotEmpty) {
                  final notif =
                      Provider.of<NotificationsProvider>(context, listen: false);
                  final admin = Provider.of<AdminProvider>(context, listen: false);
                  final auth = Provider.of<AuthProvider>(context, listen: false);

                  notif.addNotification(title: t, message: m, targetUserId: 'all');
                  admin.addAuditLog(
                    adminId: auth.currentUser?.id ?? 'admin',
                    adminName: auth.currentUser?.name ?? 'Admin',
                    action: 'Emisión de Notificación Masiva',
                    target: 'Todos los Usuarios (Riobamba)',
                    details: t,
                  );

                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Comunicado push emitido a toda la comunidad.'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('Emitir Ahora'),
            ),
          ],
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SCAFFOLD PRINCIPAL (BRAND HEADER + MATERIAL 3 NAVIGATION BAR)
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final admin = Provider.of<AdminProvider>(context);
    final catProv = Provider.of<CategoriesProvider>(context);
    final notifProv = Provider.of<NotificationsProvider>(context);
    final adminUserId = auth.currentUser?.id ?? 'admin';
    final unreadNotifs = notifProv.getUnreadCount(adminUserId);
    final pendingCedulasCount = auth.pendingVerifications.length;
    final pendingReportsCount = admin.pendingReports.length;
    final pendingSuggestionsCount = catProv.pendingSuggestions.length;

    return RealtimePushListener(
      userId: adminUserId,
      role: UserRole.admin,
      onSelectTab: (idx) => setState(() => _currentIndex = idx),
      child: AdaptiveRoleScaffold(
      appBar: BrandGradientAppBar(
        title: 'FLEAMARKET RIOBAMBA',
        subtitle: 'Centro de Control • Administración',
        actions: [
          IconButton(
            onPressed: _showMassNotificationDialog,
            tooltip: 'Emitir Comunicado Masivo',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              minimumSize: const Size(38, 38),
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(
              Icons.campaign_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 6),
          NotificationBellButton(
            unreadCount: unreadNotifs,
            onPressed: () => UnifiedNotificationsSheet.show(
              context,
              adminUserId,
              onNotificationTap: (n) => NotificationRouter.handleTap(
                context: context,
                notification: n,
                role: UserRole.admin,
                userId: adminUserId,
                onSelectTab: (idx) => setState(() => _currentIndex = idx),
              ),
            ),
          ),
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            tooltip: 'Menú Administrativo',
            offset: const Offset(0, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (value) {
              if (value == 'export') {
                _showExportReportDialog();
              } else if (value == 'theme') {
                final tp = Provider.of<ThemeProvider>(context, listen: false);
                tp.toggleDarkMode(!tp.isDarkMode);
              } else if (value == 'profile') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                );
              } else if (value == 'publish_update') {
                _showPublishAppUpdateDialog();
              } else if (value == 'logout') {
                Provider.of<AuthProvider>(context, listen: false).logout();
              }
            },
            itemBuilder: (_) {
              final isDark = Provider.of<ThemeProvider>(context, listen: false).isDarkMode;
              return [
                const PopupMenuItem(
                  value: 'export',
                  child: Row(
                    children: [
                      Icon(Icons.picture_as_pdf_rounded,
                          size: 19, color: AppColors.secondary),
                      SizedBox(width: 10),
                      Text('Exportar Reporte (PDF/Excel)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'publish_update',
                  child: Row(
                    children: [
                      Icon(Icons.system_update_rounded,
                          size: 19, color: AppColors.primary),
                      SizedBox(width: 10),
                      Text('Publicar Actualización APK',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'theme',
                  child: Row(
                    children: [
                      Icon(
                        isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                        size: 19,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        isDark ? 'Cambiar a Modo Claro' : 'Cambiar a Modo Oscuro',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'profile',
                  child: Row(
                    children: [
                      Icon(Icons.manage_accounts_rounded,
                          size: 19, color: AppColors.primaryDark),
                      SizedBox(width: 10),
                      Text('Editar Mi Perfil',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded, size: 19, color: AppColors.error),
                      SizedBox(width: 10),
                      Text(
                        'Cerrar Sesión',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ];
            },
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35),
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.admin_panel_settings_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
          ),
        ],
      ),
      body: ResponsiveContent(
        maxWidth: 1120,
        child: IndexedStack(
          index: _currentIndex,
          children: [
            _buildMetricsTab(),
            _buildIdentityVerificationTab(),
            _buildModerationTab(),
            _buildCategoriesManagementTab(),
            _buildAuditLogsTab(),
          ],
        ),
      ),
      currentIndex: _currentIndex,
      onDestinationSelected: (index) {
        setState(() => _currentIndex = index);
      },
      items: [
        const AdaptiveNavItem(
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard_rounded,
          label: 'Panel',
        ),
        AdaptiveNavItem(
          icon: Icons.badge_outlined,
          selectedIcon: Icons.badge_rounded,
          label: 'Cédulas',
          badgeCount: pendingCedulasCount,
          badgeColor: AppColors.secondary,
        ),
        AdaptiveNavItem(
          icon: Icons.shield_outlined,
          selectedIcon: Icons.shield_rounded,
          label: 'Moderación',
          badgeCount: pendingReportsCount,
          badgeColor: AppColors.error,
        ),
        AdaptiveNavItem(
          icon: Icons.category_outlined,
          selectedIcon: Icons.category_rounded,
          label: 'Oficios',
          badgeCount: pendingSuggestionsCount,
          badgeColor: AppColors.secondary,
        ),
        const AdaptiveNavItem(
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long_rounded,
          label: 'Bitácora',
        ),
      ],
    ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 1: PANEL EJECUTIVO & MÉTRICAS DE RIOBAMBA
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildMetricsTab() {
    final auth = Provider.of<AuthProvider>(context);
    final offers = Provider.of<OffersProvider>(context);
    final orders = Provider.of<OrdersProvider>(context);
    final admin = Provider.of<AdminProvider>(context);
    final catProv = Provider.of<CategoriesProvider>(context);

    final completed = orders.orders
        .where((o) => o.status == ServiceOrderStatus.completado)
        .length;
    final verifiedProviders = auth.allUsers
        .where((u) => u.role == UserRole.prestador && u.isVerified)
        .length;
    final activeOffersList = offers.activeOffers;
    final totalActiveOffers = activeOffersList.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // Hero Executive Summary Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: AppColors.brandGradientOf(context),
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x220A3845),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -6,
                bottom: -10,
                width: 140,
                height: 70,
                child: CustomPaint(
                  painter: ChimborazoSilhouettePainter(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, color: Color(0xFF4ADE80), size: 8),
                            SizedBox(width: 6),
                            Text(
                              '99.8% Operativo • Riobamba',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        DateFormat('dd MMM yyyy').format(DateTime.now()),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Hola, ${auth.currentUser?.name ?? "Administrador"}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$verifiedProviders técnicos con C.I. verificada y $completed servicios cerrados mediante QR.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2x2 Bento KPI Grid
        Row(
          children: [
            Expanded(
              child: _buildBentoKpiCard(
                title: 'Usuarios',
                value: '${auth.allUsers.length}',
                subtitle: 'Clientes y técnicos',
                accent: AppColors.primaryDark,
                softBg: const Color(0xFFE6EEF2),
                icon: Icons.groups_rounded,
                onTap: () => setState(() {
                  _currentIndex = 2;
                  _moderationSubTab = 1;
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildBentoKpiCard(
                title: 'Ofertas Activas',
                value: '$totalActiveOffers',
                subtitle: 'Geolocalizadas',
                accent: AppColors.primary,
                softBg: AppColors.primarySoftOf(context),
                icon: Icons.person_pin_circle_rounded,
                onTap: () => setState(() => _currentIndex = 3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildBentoKpiCard(
                title: 'Validados QR',
                value: '$completed',
                subtitle: 'Conformidad 100%',
                accent: AppColors.success,
                softBg: const Color(0xFFE7F6EC),
                icon: Icons.qr_code_scanner_rounded,
                onTap: () => setState(() {
                  _currentIndex = 4;
                  _auditSubTab = 1;
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildBentoKpiCard(
                title: 'Denuncias',
                value: '${admin.pendingReports.length}',
                subtitle: 'Por resolver',
                accent: AppColors.secondary,
                softBg: AppColors.secondarySoftOf(context),
                icon: Icons.gpp_maybe_rounded,
                onTap: () => setState(() {
                  _currentIndex = 2;
                  _moderationSubTab = 0;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Native Horizontal Distribution Bars by Category
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.borderOf(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.bar_chart_rounded,
                        color: AppColors.primaryDark,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Oferta Laboral por Especialidad',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.sandOf(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$totalActiveOffers activas',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...catProv.categories.take(6).map((cat) {
                final count = activeOffersList
                    .where((o) =>
                        o.categoryId == cat.id ||
                        o.categoryName.toLowerCase() == cat.name.toLowerCase())
                    .length;
                final ratio =
                    totalActiveOffers > 0 ? count / totalActiveOffers : 0.0;
                final style = CategoryVisualStyle.resolve(
                  '${cat.id} ${cat.name}',
                  customIcon: cat.icon,
                );

                return Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: style.adaptiveSoftBg(context),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              style.icon,
                              size: 14,
                              color: style.adaptiveAccent(context),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              cat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimaryOf(context),
                              ),
                            ),
                          ),
                          Text(
                            '$count (${(ratio * 100).round()}%)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: ratio.clamp(0.04, 1.0),
                          minHeight: 7,
                          backgroundColor: AppColors.elevatedOf(context),
                          valueColor:
                              AlwaysStoppedAnimation<Color>(style.adaptiveAccent(context)),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Quick Audit Card for QR Verified Reviews
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            setState(() {
              _currentIndex = 4;
              _auditSubTab = 1;
            });
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.secondarySoftOf(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: AppColors.secondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reseñas Verificadas QR (${orders.reviews.length})',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Auditar calificaciones y comentarios reales de clientes',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMutedOf(context),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Primary Official Export CTA
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _showExportReportDialog,
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
            label: const Text(
              'Exportar Informe Oficial (PDF / CSV)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBentoKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required Color accent,
    required Color softBg,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: softBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: accent, size: 19),
                ),
                Container(
                  width: 6,
                  height: 24,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w900,
                color: accent,
                height: 1.05,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 2: EXPEDIENTES DE VERIFICACIÓN DE CÉDULAS (ZOOM INTERACTIVO)
  // ═══════════════════════════════════════════════════════════════════════════

  void _showCedulaZoomDialog(UserModel user) {
    showDialog(
      context: context,
      builder: (imgCtx) => Dialog(
        backgroundColor: AppColors.primaryDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.badge_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'C.I. ${user.cedulaNumber ?? "Sin número"} • Pellizca para hacer zoom',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.76),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(imgCtx),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  color: Colors.black,
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: buildSmartImage(
                      user.cedulaFrontUrl,
                      height: 320,
                      width: double.infinity,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIdentityVerificationTab() {
    final auth = Provider.of<AuthProvider>(context);
    final admin = Provider.of<AdminProvider>(context);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final pendingUsers = auth.pendingVerifications;
    final verifiedCount =
        auth.allUsers.where((u) => u.isVerified).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // Status header card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.borderOf(context)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primarySoftOf(context),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
                  color: AppColors.primary,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Validación de Cédulas (C.I.)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${pendingUsers.length} expedientes por revisar • $verifiedCount técnicos certificados',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (pendingUsers.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 46, horizontal: 24),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoftOf(context),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    size: 34,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Bandeja al día',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'No existen cédulas pendientes de validación en Riobamba.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
              ],
            ),
          )
        else
          ...pendingUsers.map((user) {
            final hasImage = user.cedulaFrontUrl != null &&
                (user.cedulaFrontUrl!.startsWith('http') ||
                    user.cedulaFrontUrl!.startsWith('data:image'));

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.secondarySoftOf(context),
                        child: Text(
                          user.name.isNotEmpty
                              ? user.name[0].toUpperCase()
                              : 'U',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: AppColors.secondary,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: AppColors.textPrimaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _buildMetaBadge(
                                  icon: Icons.badge_outlined,
                                  text: 'C.I. ${user.cedulaNumber ?? "S/N"}',
                                  bg: AppColors.sandOf(context),
                                  fg: AppColors.primaryDark,
                                ),
                                if (user.phone.isNotEmpty)
                                  _buildMetaBadge(
                                    icon: Icons.phone_outlined,
                                    text: user.phone,
                                    bg: AppColors.elevatedOf(context),
                                    fg: AppColors.textSecondaryOf(context),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySoftOf(context),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'PENDIENTE',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (hasImage)
                    SmartPhotoPreview(
                      source: user.cedulaFrontUrl,
                      height: 185,
                      borderRadius: 14,
                      onTap: () => _showCedulaZoomDialog(user),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedOf(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.fact_check_outlined,
                            size: 19,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Documento frontal capturado (sin vista previa remota adjunta).',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondaryOf(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            auth.resolveIdentityVerification(
                              userId: user.id,
                              isApproved: false,
                            );
                            notifProv.addNotification(
                              targetUserId: user.id,
                              title: 'Cédula Rechazada',
                              message:
                                  'Tu documento de identidad fue rechazado. Por favor sube una foto clara y legible.',
                              type: 'verification',
                            );
                            admin.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Rechazo de Cédula',
                              target: '${user.name} (${user.cedulaNumber})',
                              details:
                                  'Documento borroso o inconsistente con datos proporcionados.',
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content:
                                    Text('Cédula de ${user.name} rechazada.'),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 17,
                            color: AppColors.error,
                          ),
                          label: const Text(
                            'Rechazar',
                            style: TextStyle(
                              color: AppColors.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.error),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            auth.resolveIdentityVerification(
                              userId: user.id,
                              isApproved: true,
                            );
                            notifProv.addNotification(
                              targetUserId: user.id,
                              title: '¡Identidad Verificada!',
                              message:
                                  'Tu cédula fue aprobada con éxito. Ya cuentas con la insignia de verificación en Riobamba.',
                              type: 'verification',
                            );
                            admin.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Aprobación de Cédula',
                              target: '${user.name} (${user.cedulaNumber})',
                              details:
                                  'Validado con éxito. Insignia de seguridad asignada.',
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Cédula de ${user.name} verificada y aprobada.',
                                ),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          },
                          icon: const Icon(Icons.verified_rounded, size: 17),
                          label: const Text(
                            'Aprobar C.I.',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 3: MODERACIÓN SEGMENTADA (DENUNCIAS | DIRECTORIO DE USUARIOS + BUSCADOR)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildModerationTab() {
    final admin = Provider.of<AdminProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final allReports = admin.reports;
    final otherUsers =
        auth.allUsers.where((u) => u.id != auth.currentUser?.id).toList();

    final filteredReports = allReports.where((rep) {
      if (_reportStatusFilter == 'pendientes') {
        return rep.status == ReportStatus.pendiente;
      }
      if (_reportStatusFilter == 'resueltas') {
        return rep.status != ReportStatus.pendiente;
      }
      return true;
    }).toList();

    final query = _userSearchQuery.trim().toLowerCase();
    final filteredUsers = otherUsers.where((u) {
      if (_userStatusFilter == 'activos' && u.isSuspended) return false;
      if (_userStatusFilter == 'suspendidos' && !u.isSuspended) return false;
      if (_userStatusFilter == 'admins' && u.role != UserRole.admin) {
        return false;
      }
      if (query.isEmpty) return true;
      return u.name.toLowerCase().contains(query) ||
          u.email.toLowerCase().contains(query) ||
          u.phone.toLowerCase().contains(query) ||
          u.role.name.toLowerCase().contains(query) ||
          _roleDisplayLabel(u.role).toLowerCase().contains(query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // Top Segmented Switcher: Denuncias | Publicaciones | Usuarios
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.sandOf(context),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildSegmentPill(
                  selected: _moderationSubTab == 0,
                  icon: Icons.gpp_maybe_rounded,
                  label: 'Denuncias (${allReports.length})',
                  onTap: () => setState(() => _moderationSubTab = 0),
                ),
              ),
              Expanded(
                child: _buildSegmentPill(
                  selected: _moderationSubTab == 2,
                  icon: Icons.fact_check_rounded,
                  label: 'Publicaciones',
                  onTap: () => setState(() => _moderationSubTab = 2),
                ),
              ),
              Expanded(
                child: _buildSegmentPill(
                  selected: _moderationSubTab == 1,
                  icon: Icons.manage_accounts_rounded,
                  label: 'Usuarios (${otherUsers.length})',
                  onTap: () => setState(() => _moderationSubTab = 1),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (_moderationSubTab == 0) ...[
          // Filter chips for Reports
          Wrap(
            spacing: 8,
            children: [
              _buildFilterPill(
                label: 'Todas (${allReports.length})',
                selected: _reportStatusFilter == 'todas',
                onTap: () => setState(() => _reportStatusFilter = 'todas'),
              ),
              _buildFilterPill(
                label: 'Pendientes (${admin.pendingReports.length})',
                selected: _reportStatusFilter == 'pendientes',
                onTap: () => setState(() => _reportStatusFilter = 'pendientes'),
              ),
              _buildFilterPill(
                label:
                    'Resueltas (${allReports.length - admin.pendingReports.length})',
                selected: _reportStatusFilter == 'resueltas',
                onTap: () => setState(() => _reportStatusFilter = 'resueltas'),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (filteredReports.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.shield_rounded,
                    size: 42,
                    color: AppColors.primary,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Sin denuncias en esta vista',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'La comunidad de FleaMarket Riobamba opera con normalidad.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            )
          else
            ...filteredReports.map((rep) {
              final isPending = rep.status == ReportStatus.pendiente;
              final isSanctioned = rep.status == ReportStatus.sancionado;
              final statusColor = isPending
                  ? AppColors.secondary
                  : (isSanctioned ? AppColors.error : AppColors.primary);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isPending
                        ? AppColors.secondary.withValues(alpha: 0.4)
                        : AppColors.borderOf(context),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Icons.report_problem_rounded,
                            color: statusColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rep.targetTitle,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: AppColors.textPrimaryOf(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Reportado por ${rep.reporterName} • ${DateFormat('dd/MM/yyyy HH:mm').format(rep.createdAt)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMutedOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            rep.status.name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedOf(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Motivo: ${rep.reason}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.secondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            rep.details,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isPending) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              admin.resolveReport(
                                reportId: rep.id,
                                newStatus: ReportStatus.descartado,
                                adminName: auth.currentUser?.name ?? 'Admin',
                                resolutionNotes:
                                    'Reporte revisado y considerado no vinculante.',
                              );
                            },
                            child: const Text('Descartar'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () {
                              admin.resolveReport(
                                reportId: rep.id,
                                newStatus: ReportStatus.sancionado,
                                adminName: auth.currentUser?.name ?? 'Admin',
                                resolutionNotes:
                                    'Usuario sancionado y suspendido por falta a normas.',
                              );
                              auth.toggleAccountSuspension(
                                rep.targetUserId,
                                true,
                              );
                              Provider.of<OffersProvider>(
                                context,
                                listen: false,
                              ).hideOffersByProvider(rep.targetUserId, true);
                              Provider.of<NotificationsProvider>(
                                context,
                                listen: false,
                              ).addNotification(
                                targetUserId: rep.targetUserId,
                                title: 'Cuenta Suspendida',
                                message:
                                    'Tu cuenta ha sido bloqueada por la administración de Riobamba debido a un reporte comprobado.',
                                type: 'suspension',
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Cuenta suspendida, ofertas ocultadas y reporte atendido.',
                                  ),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            },
                            icon: const Icon(Icons.gavel_rounded, size: 16),
                            label: const Text('Sancionar y Suspender'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.error,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
        ] else if (_moderationSubTab == 2) ...[
          ..._buildPublicationsModerationSection(context, admin, auth),
        ] else ...[
          // User Directory Search Bar
          TextField(
            controller: _userSearchController,
            onChanged: (v) => setState(() => _userSearchQuery = v),
            decoration: InputDecoration(
              hintText: 'Buscar por nombre, correo, teléfono o rol...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _userSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _userSearchController.clear();
                        setState(() => _userSearchQuery = '');
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildFilterPill(
                label: 'Todos (${otherUsers.length})',
                selected: _userStatusFilter == 'todos',
                onTap: () => setState(() => _userStatusFilter = 'todos'),
              ),
              _buildFilterPill(
                label:
                    'Activos (${otherUsers.where((u) => !u.isSuspended).length})',
                selected: _userStatusFilter == 'activos',
                onTap: () => setState(() => _userStatusFilter = 'activos'),
              ),
              _buildFilterPill(
                label:
                    'Suspendidos (${otherUsers.where((u) => u.isSuspended).length})',
                selected: _userStatusFilter == 'suspendidos',
                onTap: () => setState(() => _userStatusFilter = 'suspendidos'),
              ),
              _buildFilterPill(
                label:
                    'Admins (${otherUsers.where((u) => u.role == UserRole.admin).length})',
                selected: _userStatusFilter == 'admins',
                onTap: () => setState(() => _userStatusFilter = 'admins'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (filteredUsers.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Text(
                'No se encontraron usuarios con ese criterio.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondaryOf(context)),
              ),
            )
          else
            ...filteredUsers.map((u) {
              final isSuspended = u.isSuspended;
              final isProvider = u.role == UserRole.prestador;
              final isAdmin = u.role == UserRole.admin;
              const adminColor = Color(0xFF6A1B9A);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSuspended
                        ? AppColors.error.withValues(alpha: 0.45)
                        : (isAdmin
                            ? adminColor.withValues(alpha: 0.35)
                            : AppColors.borderOf(context)),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 21,
                      backgroundColor: isSuspended
                          ? AppColors.error.withValues(alpha: 0.12)
                          : (isAdmin
                              ? adminColor.withValues(alpha: 0.12)
                              : (isProvider
                                  ? AppColors.primarySoftOf(context)
                                  : AppColors.sandOf(context))),
                      child: Icon(
                        isSuspended
                            ? Icons.person_off_rounded
                            : _roleIcon(u.role),
                        color: isSuspended
                            ? AppColors.error
                            : (isAdmin ? adminColor : AppColors.primaryDark),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: isProvider
                            ? () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProviderProfileScreen(
                                      providerId: u.id,
                                      providerName: u.name,
                                    ),
                                  ),
                                );
                              }
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    u.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: AppColors.textPrimaryOf(context),
                                    ),
                                  ),
                                ),
                                if (u.isVerified) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 14,
                                    color: AppColors.primary,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              u.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _buildMetaBadge(
                                  text: _roleDisplayLabel(u.role).toUpperCase(),
                                  bg: isAdmin
                                      ? adminColor.withValues(alpha: 0.12)
                                      : (isProvider
                                          ? AppColors.primarySoftOf(context)
                                          : AppColors.sandOf(context)),
                                  fg: isAdmin
                                      ? adminColor
                                      : AppColors.primaryDark,
                                ),
                                _buildMetaBadge(
                                  text: isSuspended ? 'SUSPENDIDO' : 'ACTIVO',
                                  bg: isSuspended
                                      ? AppColors.error.withValues(alpha: 0.12)
                                      : const Color(0xFFE7F6EC),
                                  fg: isSuspended
                                      ? AppColors.error
                                      : AppColors.success,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showChangeUserRoleDialog(context, u),
                          icon: const Icon(
                            Icons.manage_accounts_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          label: const Text(
                            'Rol',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: AppColors.primary.withValues(alpha: 0.55),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (isSuspended)
                          ElevatedButton(
                            onPressed: () =>
                                _showReactivateUserDialog(context, u),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Reactivar',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        else
                          OutlinedButton(
                            onPressed: () =>
                                _showSuspendUserDialog(context, u),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.error),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Suspender',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.error,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ],
    );
  }

  List<Widget> _buildPublicationsModerationSection(
    BuildContext context,
    AdminProvider admin,
    AuthProvider auth,
  ) {
    final offersProv = Provider.of<OffersProvider>(context);
    final jobReqProv = Provider.of<JobRequestsProvider>(context);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final aiReady = ContentModerationService().isAiConfigured;

    final allOffers = offersProv.allOffers;
    final openReqs = jobReqProv.openRequests;

    return [
      // Banner de estado del motor de moderación automática
      Container(
        padding: const EdgeInsets.all(13),
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: aiReady
              ? AppColors.successSoftOf(context)
              : AppColors.primarySoftOf(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: (aiReady
                    ? AppColors.successOf(context)
                    : AppColors.primaryOf(context))
                .withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Icon(
              aiReady ? Icons.auto_awesome_rounded : Icons.shield_outlined,
              color: aiReady
                  ? AppColors.successOf(context)
                  : AppColors.primaryOf(context),
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                aiReady
                    ? 'Firebase AI Logic (Gemini 2.5 Flash para texto + imágenes) y filtro local activos en todas las publicaciones.'
                    : 'Filtro automático local activo. Inicia sesión con Firebase conectado para activar Firebase AI Logic (Gemini 2.5 Flash).',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ),
          ],
        ),
      ),

      Text(
        'Solicitudes abiertas en mapa (${openReqs.length})',
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimaryOf(context),
        ),
      ),
      const SizedBox(height: 8),
      if (openReqs.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'No hay necesidades abiertas en el mapa por revisar.',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
        )
      else
        ...openReqs.map((JobRequest req) {
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          req.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        req.categoryName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.secondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Cliente: ${req.clientName} • ${req.addressReference.isNotEmpty ? req.addressReference : "Punto GPS exacto"}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    req.description,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  if (req.photoUrl != null && req.photoUrl!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SmartPhotoPreview(
                      source: req.photoUrl,
                      height: 170,
                      borderRadius: 12,
                      showZoomBadge: false,
                    ),
                  ],
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        jobReqProv.cancelRequest(req.id);
                        notifProv.addNotification(
                          targetUserId: req.clientId,
                          title: 'Solicitud retirada por moderación',
                          message:
                              'Tu solicitud "${req.title}" fue retirada del mapa por incumplir las normas de contenido.',
                          type: 'system',
                        );
                        admin.addAuditLog(
                          adminId: auth.currentUser?.id ?? 'admin',
                          adminName: auth.currentUser?.name ?? 'Admin',
                          action: 'Moderación de Solicitud',
                          target: req.title,
                          details: 'Solicitud de ${req.clientName} retirada del mapa.',
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Solicitud retirada y cliente notificado.'),
                            backgroundColor: AppColors.warning,
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                      ),
                      icon: const Icon(Icons.visibility_off_rounded, size: 16),
                      label: const Text('Retirar del mapa'),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),

      const SizedBox(height: 10),
      Text(
        'Ofertas del catálogo (${allOffers.length})',
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimaryOf(context),
        ),
      ),
      const SizedBox(height: 8),
      ...allOffers.map((offer) {
        final isHidden = offer.isModerated || !offer.isActive;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        offer.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isHidden
                            ? AppColors.errorSoftOf(context)
                            : AppColors.successSoftOf(context),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        offer.isModerated
                            ? 'Retirada'
                            : offer.isActive
                                ? 'Activa'
                                : 'Pausada',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: isHidden
                              ? AppColors.errorOf(context)
                              : AppColors.successOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${offer.providerName} • ${offer.categoryName} • ${offer.sectorName} • \$${offer.priceRef.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  offer.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (offer.isModerated)
                      ElevatedButton.icon(
                        onPressed: () {
                          offersProv.updateOffer(
                            offer.copyWith(isModerated: false, isActive: true),
                          );
                          admin.addAuditLog(
                            adminId: auth.currentUser?.id ?? 'admin',
                            adminName: auth.currentUser?.name ?? 'Admin',
                            action: 'Restauración de Oferta',
                            target: offer.title,
                            details: 'Oferta de ${offer.providerName} restaurada.',
                          );
                        },
                        icon: const Icon(Icons.check_circle_outline_rounded,
                            size: 16),
                        label: const Text('Aprobar y Restaurar'),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: () {
                          offersProv.updateOffer(
                            offer.copyWith(isModerated: true, isActive: false),
                          );
                          notifProv.addNotification(
                            targetUserId: offer.providerId,
                            title: 'Publicación retirada por moderación',
                            message:
                                'Tu oferta "${offer.title}" fue ocultada del catálogo por revisión de contenido.',
                            type: 'system',
                          );
                          admin.addAuditLog(
                            adminId: auth.currentUser?.id ?? 'admin',
                            adminName: auth.currentUser?.name ?? 'Admin',
                            action: 'Moderación de Oferta',
                            target: offer.title,
                            details: 'Oferta de ${offer.providerName} ocultada.',
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                        ),
                        icon: const Icon(Icons.block_rounded, size: 16),
                        label: const Text('Retirar oferta'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      }),
    ];
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 4: GESTIÓN DE OFICIOS Y SUBCATEGORÍAS
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildCategoriesManagementTab() {
    final catProv = Provider.of<CategoriesProvider>(context);
    final pendingSuggestions = catProv.pendingSuggestions;
    final reviewedSuggestions = catProv.suggestions
        .where((s) => s.status != CategorySuggestionStatus.pendiente)
        .take(5)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Catálogo de Oficios y Especialidades',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Activa categorías, revisa sugerencias de prestadores y administra subcategorías.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: () => _showAddCategoryDialog(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nuevo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Sección de Sugerencias de Nuevos Oficios enviadas por Prestadores
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: pendingSuggestions.isNotEmpty
                  ? AppColors.secondary.withValues(alpha: 0.45)
                  : AppColors.borderOf(context),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: pendingSuggestions.isNotEmpty
                          ? AppColors.secondarySoftOf(context)
                          : AppColors.primarySoftOf(context),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.lightbulb_rounded,
                      size: 19,
                      color: pendingSuggestions.isNotEmpty
                          ? AppColors.secondaryOf(context)
                          : AppColors.primaryOf(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sugerencias de Prestadores (${pendingSuggestions.length} pendientes)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        Text(
                          'Verifica y aprueba nuevos oficios propuestos para expandir el catálogo.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (pendingSuggestions.isEmpty)
                Text(
                  'No hay sugerencias pendientes por revisar en este momento.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondaryOf(context),
                  ),
                )
              else
                ...pendingSuggestions.map((s) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.elevatedOf(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.suggestedName,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimaryOf(context),
                                ),
                              ),
                            ),
                            _buildMetaBadge(
                              text: 'PENDIENTE',
                              bg: AppColors.warningSoftOf(context),
                              fg: AppColors.warningOf(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Sugerido por ${s.providerName} • ${DateFormat("dd/MM/yyyy").format(s.createdAt)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.description,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                        if (s.sampleTasks.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            children: s.sampleTasks
                                .map(
                                  (task) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceOf(context),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.borderOf(context),
                                      ),
                                    ),
                                    child: Text(
                                      task,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimaryOf(context),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton(
                              onPressed: () =>
                                  _showRejectSuggestionDialog(context, s),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.error),
                                foregroundColor: AppColors.error,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                              ),
                              child: const Text(
                                'Rechazar',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: () => _showAddCategoryDialog(
                                context,
                                suggestion: s,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.success,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                              ),
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'Revisar y Crear',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              if (reviewedSuggestions.isNotEmpty) ...[
                const SizedBox(height: 6),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Text(
                  'Historial reciente',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
                const SizedBox(height: 6),
                ...reviewedSuggestions.map((s) {
                  final approved =
                      s.status == CategorySuggestionStatus.aprobada;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.suggestedName} (${s.providerName})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildMetaBadge(
                          text: approved ? 'APROBADA' : 'RECHAZADA',
                          bg: approved
                              ? AppColors.successSoftOf(context)
                              : AppColors.errorSoftOf(context),
                          fg: approved
                              ? AppColors.successOf(context)
                              : AppColors.errorOf(context),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),

        ...catProv.categories.map((cat) {
          final style = CategoryVisualStyle.resolve(
                  '${cat.id} ${cat.name}',
                  customIcon: cat.icon,
                );

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: cat.isActive
                    ? AppColors.borderOf(context)
                    : AppColors.borderOf(context).withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: cat.isActive ? style.adaptiveSoftBg(context) : AppColors.elevatedOf(context),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        style.icon,
                        color: cat.isActive ? style.adaptiveAccent(context) : AppColors.textMutedOf(context),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: cat.isActive
                                  ? AppColors.textPrimaryOf(context)
                                  : AppColors.textMutedOf(context),
                              decoration: cat.isActive
                                  ? null
                                  : TextDecoration.lineThrough,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            cat.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _showEditCategoryDialog(context, cat),
                      tooltip: 'Editar oficio',
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 19,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    Switch.adaptive(
                      value: cat.isActive,
                      activeTrackColor: AppColors.primary,
                      onChanged: (_) => catProv.toggleCategoryStatus(cat.id),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...cat.subcategories.map(
                      (sub) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.elevatedOf(context),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderOf(context)),
                        ),
                        child: Text(
                          sub,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _showAddSubcategoryDialog(context, cat),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftOf(context),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded,
                                size: 13, color: AppColors.primary),
                            SizedBox(width: 3),
                            Text(
                              'Subcategoría',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  void _showAddSubcategoryDialog(BuildContext context, ServiceCategory cat) {
    final subController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Añadir a ${cat.name}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: subController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nueva Subcategoría *',
            hintText: 'Ej. Urgencias 24 horas',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final sub = subController.text.trim();
              if (sub.isNotEmpty) {
                Provider.of<CategoriesProvider>(context, listen: false)
                    .addSubcategory(cat.id, sub);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  void _showEditCategoryDialog(BuildContext context, ServiceCategory cat) {
    final nameController = TextEditingController(text: cat.name);
    final descController = TextEditingController(text: cat.description);
    final subcatController =
        TextEditingController(text: cat.subcategories.join(', '));
    final currentResolved = CategoryVisualStyle.resolve(
      '${cat.id} ${cat.name}',
      customIcon: cat.icon,
    );
    IconData selectedIcon = currentResolved.icon;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final selectedLabel = CategoryVisualStyle.tradeIconCatalog
                  .where((o) => o.icon == selectedIcon)
                  .firstOrNull
                  ?.label ??
              'Personalizado';

          return AlertDialog(
            title: const Text(
              'Editar Categoría',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ícono del oficio: $selectedLabel',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildIconPickerWrap(
                    selectedIcon: selectedIcon,
                    onSelected: (ic) => setModalState(() => selectedIcon = ic),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameController,
                    decoration:
                        const InputDecoration(labelText: 'Nombre del Oficio *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descController,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'Descripción *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: subcatController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Subcategorías (separadas por coma) *',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () {
                  final name = nameController.text.trim();
                  final desc = descController.text.trim();
                  final subcats = subcatController.text
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList();
                  if (name.isNotEmpty && subcats.isNotEmpty) {
                    Provider.of<CategoriesProvider>(context, listen: false)
                        .updateCategory(
                      cat.copyWith(
                        name: name,
                        description: desc,
                        icon: selectedIcon,
                        subcategories: subcats,
                      ),
                    );
                    Navigator.pop(ctx);
                  }
                },
                child: const Text('Actualizar'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildIconPickerWrap({
    required IconData selectedIcon,
    required ValueChanged<IconData> onSelected,
  }) {
    return SizedBox(
      width: 340,
      child: Wrap(
        spacing: 7,
        runSpacing: 7,
        children: CategoryVisualStyle.tradeIconCatalog.map((option) {
          final isSel = option.icon == selectedIcon;
          return Tooltip(
            message: option.label,
            child: InkWell(
              onTap: () => onSelected(option.icon),
              borderRadius: BorderRadius.circular(11),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isSel ? AppColors.primary : AppColors.elevatedOf(context),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: isSel ? AppColors.primary : AppColors.borderOf(context),
                    width: isSel ? 1.6 : 1,
                  ),
                ),
                child: Icon(
                  option.icon,
                  size: 20,
                  color: isSel ? Colors.white : AppColors.textSecondaryOf(context),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _showAddCategoryDialog(
    BuildContext context, {
    CategorySuggestion? suggestion,
  }) {
    final nameController = TextEditingController(
      text: suggestion?.suggestedName ?? '',
    );
    final descController = TextEditingController(
      text: suggestion?.description ?? '',
    );
    final subcatController = TextEditingController(
      text: suggestion != null ? suggestion.sampleTasks.join(', ') : '',
    );
    IconData selectedIcon = CategoryVisualStyle.tradeIconCatalog.last.icon;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final selectedLabel = CategoryVisualStyle.tradeIconCatalog
                    .where((o) => o.icon == selectedIcon)
                    .firstOrNull
                    ?.label ??
                'Mantenimiento';

            return AlertDialog(
              title: Text(
                suggestion != null
                    ? 'Aprobar y Crear Oficio'
                    : 'Nueva Categoría de Servicio',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (suggestion != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftOf(context),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Sugerido por ${suggestion.providerName}. Puedes ajustar el ícono, nombre o tareas antes de publicarlo en el catálogo.',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ],
                    Text(
                      'Ícono seleccionado: $selectedLabel',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildIconPickerWrap(
                      selectedIcon: selectedIcon,
                      onSelected: (ic) =>
                          setModalState(() => selectedIcon = ic),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nombre de la Categoría *',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descController,
                      decoration:
                          const InputDecoration(labelText: 'Descripción *'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: subcatController,
                      decoration: const InputDecoration(
                        labelText: 'Subcategorías (separadas por coma) *',
                        hintText: 'Ej. Instalación, Reparación, Mantenimiento',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    final desc = descController.text.trim();
                    final subcats = subcatController.text
                        .split(',')
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toList();

                    if (name.isNotEmpty && subcats.isNotEmpty) {
                      final catProv = Provider.of<CategoriesProvider>(
                        context,
                        listen: false,
                      );
                      final auth =
                          Provider.of<AuthProvider>(context, listen: false);
                      final admin =
                          Provider.of<AdminProvider>(context, listen: false);
                      final notif = Provider.of<NotificationsProvider>(
                        context,
                        listen: false,
                      );

                      if (suggestion != null) {
                        final created = catProv.approveSuggestion(
                          suggestionId: suggestion.id,
                          finalName: name,
                          finalDescription: desc,
                          icon: selectedIcon,
                          subcategories: subcats,
                        );
                        if (created != null) {
                          admin.addAuditLog(
                            adminId: auth.currentUser?.id ?? 'admin',
                            adminName: auth.currentUser?.name ?? 'Admin',
                            action: 'Aprobación de Oficio Sugerido',
                            target: name,
                            details:
                                'Sugerido por ${suggestion.providerName}. Subcategorías: ${subcats.join(", ")}.',
                          );
                          notif.addNotification(
                            targetUserId: suggestion.providerId,
                            title: '¡Tu sugerencia de oficio fue aprobada!',
                            message:
                                'El administrador creó el nuevo oficio "$name". Ya puedes publicar tus servicios en esta categoría.',
                            type: 'category_suggestion',
                            relatedId: created.id,
                          );
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Oficio "$name" creado y prestador notificado.',
                              ),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      } else {
                        catProv.addCategory(
                          name: name,
                          description: desc,
                          icon: selectedIcon,
                          subcategories: subcats,
                        );
                      }
                      Navigator.pop(ctx);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: suggestion != null
                        ? AppColors.success
                        : AppColors.secondary,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    suggestion != null
                        ? 'Aprobar y Crear'
                        : 'Crear Categoría',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showRejectSuggestionDialog(
    BuildContext context,
    CategorySuggestion suggestion,
  ) {
    final reasonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text(
            'Rechazar Sugerencia de Oficio',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Rechazar el oficio "${suggestion.suggestedName}" sugerido por ${suggestion.providerName}?',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Motivo (opcional)',
                  hintText: 'Ej. Ya existe dentro de otra categoría similar.',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final reason = reasonCtrl.text.trim();
                final catProv =
                    Provider.of<CategoriesProvider>(context, listen: false);
                final auth = Provider.of<AuthProvider>(context, listen: false);
                final admin =
                    Provider.of<AdminProvider>(context, listen: false);
                final notif =
                    Provider.of<NotificationsProvider>(context, listen: false);

                final rejected = catProv.rejectSuggestion(
                  suggestionId: suggestion.id,
                  adminNotes: reason.isNotEmpty ? reason : null,
                );
                if (rejected) {
                  admin.addAuditLog(
                    adminId: auth.currentUser?.id ?? 'admin',
                    adminName: auth.currentUser?.name ?? 'Admin',
                    action: 'Rechazo de Sugerencia de Oficio',
                    target: suggestion.suggestedName,
                    details: reason.isNotEmpty
                        ? 'Motivo: $reason'
                        : 'Sugerencia rechazada por el administrador.',
                  );
                  notif.addNotification(
                    targetUserId: suggestion.providerId,
                    title: 'Sugerencia de oficio revisada',
                    message: reason.isNotEmpty
                        ? 'Tu sugerencia "${suggestion.suggestedName}" no fue aprobada. Motivo: $reason'
                        : 'Tu sugerencia "${suggestion.suggestedName}" no fue aprobada por el administrador.',
                    type: 'category_suggestion',
                    relatedId: suggestion.id,
                  );
                }

                Navigator.pop(dialogCtx);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Sugerencia "${suggestion.suggestedName}" rechazada.',
                    ),
                    backgroundColor: AppColors.error,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              child: const Text('Rechazar'),
            ),
          ],
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TAB 5: BITÁCORA VERTICAL DE AUDITORÍA & RESEÑAS VERIFICADAS QR
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildAuditLogsTab() {
    final admin = Provider.of<AdminProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final sinceDate = _resolveSinceForRange(_auditDateRange);
    final allLogs = admin.getFilteredAuditLogs(
      since: sinceDate,
      query: _auditSearchQuery,
    );
    final allReviews = ordersProv.reviews.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final filteredLogs = allLogs.where((log) {
      final act = log.action.toLowerCase();
      if (_auditLogFilter == 'cuentas') {
        return act.contains('cuenta') ||
            act.contains('suspens') ||
            act.contains('reactiv');
      }
      if (_auditLogFilter == 'cedulas') {
        return act.contains('cédula') || act.contains('cedula');
      }
      if (_auditLogFilter == 'fraude') {
        return act.contains('alerta') ||
            act.contains('fraude') ||
            act.contains('ip') ||
            act.contains('qr');
      }
      if (_auditLogFilter == 'reportes') {
        return act.contains('descarga') ||
            act.contains('reporte') ||
            act.contains('reseña');
      }
      return true;
    }).toList();

    final displayedReviews = _onlyLowRatingReviews
        ? allReviews.where((r) => r.rating <= 3.0).toList()
        : allReviews;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // Top Segmented Switcher: Bitácora | Reseñas QR | Antifraude (QR / IPs)
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.sandOf(context),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildSegmentPill(
                  selected: _auditSubTab == 0,
                  icon: Icons.timeline_rounded,
                  label: 'Logs (${allLogs.length})',
                  onTap: () => setState(() => _auditSubTab = 0),
                ),
              ),
              Expanded(
                child: _buildSegmentPill(
                  selected: _auditSubTab == 1,
                  icon: Icons.reviews_rounded,
                  label: 'Reseñas (${allReviews.length})',
                  onTap: () => setState(() => _auditSubTab = 1),
                ),
              ),
              Expanded(
                child: _buildSegmentPill(
                  selected: _auditSubTab == 2,
                  icon: Icons.security_rounded,
                  label: 'Fraude (${admin.activeSecurityAlerts.length})',
                  onTap: () => setState(() => _auditSubTab = 2),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (_auditSubTab == 0) ...[
          TextField(
            controller: _auditSearchController,
            onChanged: (v) => setState(() => _auditSearchQuery = v),
            decoration: InputDecoration(
              hintText: 'Buscar en logs (usuario, IP, acción, cédula)...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _auditSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _auditSearchController.clear();
                        setState(() => _auditSearchQuery = '');
                      },
                    )
                  : null,
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in const [
                  ('todo', 'Todo el historial'),
                  ('hoy', 'Hoy'),
                  ('7d', 'Últimos 7 días'),
                  ('30d', 'Últimos 30 días'),
                ]) ...[
                  _buildFilterPill(
                    label: entry.$2,
                    selected: _auditDateRange == entry.$1,
                    onTap: () => setState(() => _auditDateRange = entry.$1),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterPill(
                  label: 'Todos (${allLogs.length})',
                  selected: _auditLogFilter == 'todos',
                  onTap: () => setState(() => _auditLogFilter = 'todos'),
                ),
                const SizedBox(width: 8),
                _buildFilterPill(
                  label: 'Cuentas',
                  selected: _auditLogFilter == 'cuentas',
                  onTap: () => setState(() => _auditLogFilter = 'cuentas'),
                ),
                const SizedBox(width: 8),
                _buildFilterPill(
                  label: 'Cédulas',
                  selected: _auditLogFilter == 'cedulas',
                  onTap: () => setState(() => _auditLogFilter = 'cedulas'),
                ),
                const SizedBox(width: 8),
                _buildFilterPill(
                  label: 'Antifraude',
                  selected: _auditLogFilter == 'fraude',
                  onTap: () => setState(() => _auditLogFilter = 'fraude'),
                ),
                const SizedBox(width: 8),
                _buildFilterPill(
                  label: 'Exportaciones y Reseñas',
                  selected: _auditLogFilter == 'reportes',
                  onTap: () => setState(() => _auditLogFilter = 'reportes'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (filteredLogs.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Text(
                'No hay eventos de auditoría en este filtro.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondaryOf(context)),
              ),
            )
          else
            ...List.generate(filteredLogs.length, (index) {
              final log = filteredLogs[index];
              final isLast = index == filteredLogs.length - 1;
              final semanticColor = _resolveAuditColor(log.action);

              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Vertical Timeline Rail
                    SizedBox(
                      width: 26,
                      child: Column(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            margin: const EdgeInsets.only(top: 16),
                            decoration: BoxDecoration(
                              color: semanticColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: semanticColor.withValues(alpha: 0.3),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                          if (!isLast)
                            Expanded(
                              child: Container(
                                width: 2,
                                color: AppColors.borderOf(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Timeline Event Card
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceOf(context),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.borderOf(context)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          semanticColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      log.action,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: semanticColor,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  DateFormat('dd/MM HH:mm')
                                      .format(log.timestamp),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textMutedOf(context),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              log.target,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: AppColors.textPrimaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              log.details,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  Icons.admin_panel_settings_outlined,
                                  size: 13,
                                  color: AppColors.textMutedOf(context),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  log.adminName,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textMutedOf(context),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ] else if (_auditSubTab == 2) ...[
          ..._buildFraudMonitorSection(context, admin, auth),
        ] else ...[
          ReviewsSummaryCard(
            reviews: allReviews,
            title: 'Resumen Global de Reseñas en Riobamba',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              _buildFilterPill(
                label: 'Todas (${allReviews.length})',
                selected: !_onlyLowRatingReviews,
                onTap: () => setState(() => _onlyLowRatingReviews = false),
              ),
              _buildFilterPill(
                label:
                    'Baja calificación ≤ 3★ (${allReviews.where((r) => r.rating <= 3.0).length})',
                selected: _onlyLowRatingReviews,
                onTap: () => setState(() => _onlyLowRatingReviews = true),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (displayedReviews.isEmpty)
            Container(
              padding: const EdgeInsets.all(26),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Text(
                'No hay reseñas que coincidan con este filtro.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondaryOf(context)),
              ),
            )
          else
            ...displayedReviews.map((rev) {
              final providerUser = auth.allUsers
                  .where((u) => u.id == rev.providerId)
                  .cast<UserModel?>()
                  .firstOrNull;
              final providerLabel = providerUser?.name ?? rev.providerId;
              final isLow = rev.rating <= 3.0;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isLow
                        ? AppColors.error.withValues(alpha: 0.4)
                        : AppColors.borderOf(context),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            rev.offerTitle,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isLow
                                ? AppColors.error.withValues(alpha: 0.1)
                                : AppColors.secondarySoftOf(context),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StarRatingWidget(rating: rev.rating, size: 13),
                              const SizedBox(width: 4),
                              Text(
                                rev.rating.toStringAsFixed(1),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: isLow
                                      ? AppColors.error
                                      : AppColors.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Cliente: ${rev.clientName}  •  Prestador: $providerLabel',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedOf(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '"${rev.comment}"',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textPrimaryOf(context),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Orden #${rev.orderId} • ${DateFormat('dd/MM/yyyy HH:mm').format(rev.createdAt)}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textMutedOf(context),
                      ),
                    ),
                    const Divider(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProviderProfileScreen(
                                  providerId: rev.providerId,
                                  providerName: providerLabel,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.person_outline_rounded,
                              size: 16),
                          label: const Text(
                            'Ver Prestador',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            admin.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Auditoría de Reseña',
                              target:
                                  '${rev.offerTitle} (${rev.rating.toStringAsFixed(1)}★)',
                              details:
                                  'Reseña #${rev.id} de ${rev.clientName} hacia $providerLabel verificada conforme.',
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Revisión de reseña registrada en la bitácora.',
                                ),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.fact_check_outlined,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          label: const Text(
                            'Validar',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.primary),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showDeleteReviewAuditDialog(rev, providerLabel),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 15,
                            color: AppColors.error,
                          ),
                          label: const Text(
                            'Eliminar',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ],
    );
  }

  void _showDeleteReviewAuditDialog(ReviewModel rev, String providerName) {
    final reasonController = TextEditingController(
      text: 'Comentario inapropiado o no verificable en auditoría.',
    );

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text(
          'Eliminar Reseña en Auditoría',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reseña de ${rev.clientName} sobre $providerName (${rev.rating.toStringAsFixed(1)}★).',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Motivo de eliminación *',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              final reason = reasonController.text.trim();
              if (reason.isEmpty) return;

              final ordersProv =
                  Provider.of<OrdersProvider>(context, listen: false);
              final admin = Provider.of<AdminProvider>(context, listen: false);
              final auth = Provider.of<AuthProvider>(context, listen: false);

              await ordersProv.deleteReviewForAudit(rev.id);

              admin.addAuditLog(
                adminId: auth.currentUser?.id ?? 'admin',
                adminName: auth.currentUser?.name ?? 'Admin',
                action: 'Eliminación de Reseña',
                target: '${rev.offerTitle} (Por ${rev.clientName})',
                details: 'Motivo: $reason',
              );

              if (!mounted) return;
              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content:
                      Text('Reseña eliminada y acción registrada en bitácora.'),
                  backgroundColor: AppColors.error,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Eliminar Reseña'),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // COMPONENTES AUXILIARES DE UI
  // ═══════════════════════════════════════════════════════════════════════════

  Color _resolveAuditColor(String action) {
    final lower = action.toLowerCase();
    if (lower.contains('rechaz') ||
        lower.contains('suspens') ||
        lower.contains('sancion') ||
        lower.contains('elimin')) {
      return AppColors.error;
    }
    if (lower.contains('aprob') ||
        lower.contains('reactiv') ||
        lower.contains('valid')) {
      return AppColors.success;
    }
    if (lower.contains('descarga') || lower.contains('masiva')) {
      return AppColors.secondary;
    }
    return AppColors.primary;
  }

  Widget _buildSegmentPill({
    required bool selected,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryDark : Colors.transparent,
          borderRadius: BorderRadius.circular(13),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x1F0A3845),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : AppColors.textSecondaryOf(context),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.textSecondaryOf(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderOf(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textSecondaryOf(context),
          ),
        ),
      ),
    );
  }

  Widget _buildMetaBadge({
    IconData? icon,
    required String text,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  void _showPublishAppUpdateDialog() async {
    final existing = await AppUpdateService().fetchLatestRelease();
    if (!mounted) return;

    final versionCtrl = TextEditingController(
      text: existing?.latestVersion ?? '1.0.1',
    );
    final buildCtrl = TextEditingController(
      text: ((existing?.latestBuildNumber ??
                  AppUpdateService.currentBuildNumber) +
              (existing == null ? 1 : 0))
          .toString(),
    );
    final urlCtrl = TextEditingController(text: existing?.downloadUrl ?? '');
    final notesCtrl = TextEditingController(
      text: existing?.releaseNotes ??
          'Mejoras de rendimiento, estabilidad y nuevas funciones.',
    );
    bool forceUpdate = existing?.forceUpdate ?? false;
    bool notifyAll = true;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22)),
              title: const Row(
                children: [
                  Icon(Icons.system_update_rounded, color: AppColors.primary),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Publicar Actualización APK',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Versión instalada actualmente: v${AppUpdateService.currentVersion} (Build #${AppUpdateService.currentBuildNumber}). Sube tu nuevo APK a GitHub Releases, Drive o Firebase Storage y pega aquí su enlace.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondaryOf(ctx),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: TextField(
                            controller: versionCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nueva versión *',
                              hintText: '1.0.1',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 4,
                          child: TextField(
                            controller: buildCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Build # *',
                              hintText: '2',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: urlCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'URL de descarga del APK *',
                        hintText: 'https://github.com/.../app-arm64-v8a-release.apk',
                        prefixIcon: Icon(Icons.link_rounded),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Novedades para los usuarios',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Actualización obligatoria',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                      subtitle: const Text(
                          'Oculta el botón "Más tarde" hasta actualizar',
                          style: TextStyle(fontSize: 11)),
                      value: forceUpdate,
                      onChanged: (v) => setDialogState(() => forceUpdate = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Avisar a todos los usuarios',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                      value: notifyAll,
                      onChanged: (v) => setDialogState(() => notifyAll = v),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final ver = versionCtrl.text.trim();
                          final buildNum = int.tryParse(buildCtrl.text.trim());
                          final url = urlCtrl.text.trim();
                          if (ver.isEmpty ||
                              buildNum == null ||
                              !url.startsWith('http')) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Completa versión, número de build y un enlace https válido al APK.',
                                ),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          setDialogState(() => isSaving = true);
                          final config = AppReleaseConfig(
                            latestVersion: ver,
                            latestBuildNumber: buildNum,
                            downloadUrl: url,
                            releaseNotes: notesCtrl.text.trim(),
                            forceUpdate: forceUpdate,
                            updatedAt: DateTime.now(),
                          );
                          final ok =
                              await AppUpdateService().publishRelease(config);
                          if (!mounted) return;
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);

                          if (ok) {
                            final auth = Provider.of<AuthProvider>(context,
                                listen: false);
                            final adminProv = Provider.of<AdminProvider>(
                                context,
                                listen: false);
                            final notifProv =
                                Provider.of<NotificationsProvider>(context,
                                    listen: false);
                            adminProv.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Publicación de Versión APK v$ver',
                              target: 'Build #$buildNum',
                              details: 'URL: $url',
                            );
                            if (notifyAll) {
                              notifProv.addNotification(
                                targetUserId: 'all',
                                type: 'system',
                                title: '¡Nueva versión FleaMarket v$ver!',
                                message: notesCtrl.text.trim().isNotEmpty
                                    ? notesCtrl.text.trim()
                                    : 'Abre la app o Perfil → Buscar actualizaciones para descargarla.',
                              );
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Actualización v$ver (#$buildNum) publicada. Los usuarios la verán al abrir la app.',
                                ),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'No se pudo publicar la actualización en Firestore.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Publicar Ahora'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      versionCtrl.dispose();
      buildCtrl.dispose();
      urlCtrl.dispose();
      notesCtrl.dispose();
    });
  }

  Color _riskColor(SecurityRiskLevel level) {
    switch (level) {
      case SecurityRiskLevel.critical:
      case SecurityRiskLevel.high:
        return AppColors.error;
      case SecurityRiskLevel.medium:
        return AppColors.secondary;
      case SecurityRiskLevel.low:
        return AppColors.primary;
    }
  }

  List<Widget> _buildFraudMonitorSection(
    BuildContext context,
    AdminProvider admin,
    AuthProvider auth,
  ) {
    final events = admin.securityEvents;
    final blockedIps = admin.blockedIps;
    final activeCount = admin.activeSecurityAlerts.length;
    final qrFailures = admin.failedQrAttemptsCount;
    final fcmToken = FcmPushService().currentToken ?? auth.currentUser?.fcmToken;
    final adminName = auth.currentUser?.name ?? 'Administrador';

    Widget statTile(String label, String value, IconData icon, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderOf(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return [
      Row(
        children: [
          statTile('Alertas Activas', '$activeCount',
              Icons.warning_amber_rounded, AppColors.error),
          const SizedBox(width: 8),
          statTile('Fallos QR', '$qrFailures', Icons.qr_code_scanner_rounded,
              AppColors.secondary),
          const SizedBox(width: 8),
          statTile('IPs Bloqueadas', '${blockedIps.length}',
              Icons.public_off_rounded, AppColors.primary),
        ],
      ),
      const SizedBox(height: 10),

      // Estado de Firebase Cloud Messaging (FCM) + copia rápida del token del dispositivo
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.primarySoftOf(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.primaryOf(context).withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.notifications_active_rounded,
                size: 18, color: AppColors.primaryOf(context)),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fcmToken != null && fcmToken.isNotEmpty
                        ? 'FCM Activo en este dispositivo'
                        : 'FCM listo (abre en Android/Web con permisos)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryInkOf(context),
                    ),
                  ),
                  Text(
                    fcmToken != null && fcmToken.isNotEmpty
                        ? '${fcmToken.substring(0, fcmToken.length > 28 ? 28 : fcmToken.length)}...'
                        : 'El token se sincroniza automáticamente en Firestore.',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            ),
            if (fcmToken != null && fcmToken.isNotEmpty)
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: fcmToken));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Token FCM copiado para pruebas en Firebase Console.'),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('Token', style: TextStyle(fontSize: 11.5)),
              ),
          ],
        ),
      ),

      if (blockedIps.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(
          'IPs Bloqueadas (${blockedIps.length})',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimaryOf(context),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: blockedIps.map((b) {
            return InputChip(
              avatar: const Icon(Icons.block_rounded,
                  size: 15, color: AppColors.error),
              label: Text(
                b.ipAddress,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                ),
              ),
              deleteButtonTooltipMessage: 'Desbloquear IP',
              onDeleted: () {
                admin.unblockIp(
                  ipAddress: b.ipAddress,
                  adminName: adminName,
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('IP ${b.ipAddress} desbloqueada.')),
                );
              },
            );
          }).toList(),
        ),
      ],

      const SizedBox(height: 14),
      if (events.isEmpty)
        Container(
          padding: const EdgeInsets.all(24),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderOf(context)),
          ),
          child: Column(
            children: [
              Icon(Icons.verified_user_rounded,
                  size: 38, color: AppColors.successOf(context)),
              const SizedBox(height: 8),
              Text(
                'Sin alertas antifraude activas',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'El monitor detecta automáticamente intentos fallidos de QR (bloqueo tras 3 fallos), auto-validación desde la misma IP, múltiples cuentas por IP y ráfagas de acceso.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
            ],
          ),
        )
      else
        ...events.map((evt) {
          final color = _riskColor(evt.riskLevel);
          final targetUser =
              auth.allUsers.where((u) => u.id == evt.userId).firstOrNull;
          final canBlockIp = evt.ipAddress.isNotEmpty &&
              evt.ipAddress != 'local/offline' &&
              evt.ipAddress != 'desconocida' &&
              evt.ipAddress != 'app' &&
              !admin.isIpBlocked(evt.ipAddress);

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: evt.isResolved
                    ? AppColors.borderOf(context)
                    : color.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildMetaBadge(
                      icon: Icons.gpp_maybe_rounded,
                      text: evt.riskLevel.label,
                      bg: color.withValues(alpha: 0.14),
                      fg: color,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        evt.eventType.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    Text(
                      DateFormat('dd/MM HH:mm').format(evt.createdAt),
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textMutedOf(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _buildMetaBadge(
                      icon: Icons.person_outline_rounded,
                      text: evt.userName,
                      bg: AppColors.elevatedOf(context),
                      fg: AppColors.textPrimaryOf(context),
                    ),
                    _buildMetaBadge(
                      icon: Icons.language_rounded,
                      text: 'IP: ${evt.ipAddress}',
                      bg: AppColors.elevatedOf(context),
                      fg: AppColors.primaryInkOf(context),
                    ),
                    if (evt.attemptedCode != null &&
                        evt.attemptedCode!.isNotEmpty)
                      _buildMetaBadge(
                        icon: Icons.qr_code_rounded,
                        text: evt.attemptedCode!,
                        bg: AppColors.secondarySoftOf(context),
                        fg: AppColors.secondaryOf(context),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  evt.details,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondaryOf(context),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                if (evt.isResolved)
                  Text(
                    '✓ Revisada y cerrada',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.successOf(context),
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (targetUser != null && !targetUser.isCurrentlySuspended)
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showSuspendUserDialog(context, targetUser),
                          icon: const Icon(Icons.block_rounded,
                              size: 14, color: AppColors.error),
                          label: const Text(
                            'Suspender',
                            style:
                                TextStyle(fontSize: 11, color: AppColors.error),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.error),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                          ),
                        ),
                      if (canBlockIp)
                        OutlinedButton.icon(
                          onPressed: () {
                            admin.blockIp(
                              ipAddress: evt.ipAddress,
                              reason:
                                  '${evt.eventType.label}: ${evt.details}',
                              adminName: adminName,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'IP ${evt.ipAddress} bloqueada preventivamente.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                          },
                          icon: const Icon(Icons.public_off_rounded, size: 14),
                          label: const Text('Bloquear IP',
                              style: TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                          ),
                        ),
                      ElevatedButton.icon(
                        onPressed: () {
                          admin.resolveSecurityEvent(
                            evt.id,
                            adminName: adminName,
                          );
                        },
                        icon: const Icon(Icons.check_rounded, size: 14),
                        label: const Text('Marcar resuelta',
                            style: TextStyle(fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );
        }),
    ];
  }
}
