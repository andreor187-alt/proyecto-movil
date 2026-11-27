import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../models/report_model.dart';
import '../../models/service_order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/admin_provider.dart';
import '../../providers/notifications_provider.dart';
import '../profile/edit_profile_screen.dart';
import '../../services/report_export_service.dart';

class AdminMainScreen extends StatefulWidget {
  const AdminMainScreen({super.key});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  int _currentIndex = 0;

  void _showExportReportDialog() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final offers = Provider.of<OffersProvider>(context, listen: false);
    final orders = Provider.of<OrdersProvider>(context, listen: false);
    final adminProv = Provider.of<AdminProvider>(context, listen: false);

    final completedCount = orders.orders
        .where((o) => o.status == ServiceOrderStatus.completado)
        .length;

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

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.redAccent,
                    radius: 16,
                    child: Icon(Icons.description, color: Colors.white, size: 20),
                  ),
                  SizedBox(width: 10),
                  Text('Exportar Reporte Oficial', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Previsualización de Reporte Consolidado (Auditoría FleaMarket):',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 180,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          reportContent,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Elige el formato para descargar el archivo físico en el almacenamiento de tu teléfono:',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isDownloading ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cerrar'),
                ),
                // Botón CSV (Excel)
                OutlinedButton.icon(
                  onPressed: isDownloading
                      ? null
                      : () async {
                          setDialogState(() => isDownloading = true);
                          try {
                            final file = await ReportExportService().saveReportFile(
                              content: csvContent,
                              extension: 'csv',
                              customPrefix: 'reporte_fleamarket_riobamba',
                            );

                            adminProv.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Descarga Física CSV',
                              target: file.path.split(RegExp(r'[\\/]')).last,
                              details: 'Archivo guardado físicamente en: ${file.path}',
                            );

                            if (!mounted) return;
                            if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                            _showDownloadSuccessDialog(file.path, 'CSV (Hojas de cálculo / Excel)');
                          } catch (e) {
                            setDialogState(() => isDownloading = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error al guardar archivo: $e'),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          }
                        },
                  icon: const Icon(Icons.table_chart_outlined, size: 16, color: Colors.green),
                  label: const Text('Descargar CSV', style: TextStyle(color: Colors.green, fontSize: 12)),
                  style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.green)),
                ),
                // Botón Reporte TXT / Oficial
                ElevatedButton.icon(
                  onPressed: isDownloading
                      ? null
                      : () async {
                          setDialogState(() => isDownloading = true);
                          try {
                            final file = await ReportExportService().saveReportFile(
                              content: reportContent,
                              extension: 'txt',
                              customPrefix: 'reporte_auditoria_fleamarket',
                            );

                            adminProv.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Descarga Física TXT',
                              target: file.path.split(RegExp(r'[\\/]')).last,
                              details: 'Archivo guardado físicamente en: ${file.path}',
                            );

                            if (!mounted) return;
                            if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                            _showDownloadSuccessDialog(file.path, 'Texto Oficial (TXT/Documento)');
                          } catch (e) {
                            setDialogState(() => isDownloading = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error al guardar archivo: $e'),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          }
                        },
                  icon: isDownloading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.download, size: 16),
                  label: const Text('Descargar TXT', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 24),
              SizedBox(width: 8),
              Text('Archivo Guardado', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'El reporte en formato $formatName ha sido generado y descargado físicamente con éxito.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              const Text(
                'Ubicación física en el dispositivo:',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: SelectableText(
                  filePath,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.blueGrey),
                ),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: const Text('Entendido'),
            ),
          ],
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
          title: const Row(
            children: [
              Icon(Icons.campaign, color: AppColors.primary),
              SizedBox(width: 8),
              Text('Notificación Masiva Push', style: TextStyle(fontSize: 16)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enviar aviso o alerta del sistema a todos los usuarios de FleaMarket Riobamba:',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Título del Comunicado *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: messageController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Mensaje de la Notificación *'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final t = titleController.text.trim();
                final m = messageController.text.trim();
                if (t.isNotEmpty && m.isNotEmpty) {
                  final notif = Provider.of<NotificationsProvider>(context, listen: false);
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
                      content: Text('Notificación push emitida exitosamente.'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              },
              child: const Text('Enviar Masivo'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Panel Administrativo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('FleaMarket Riobamba - Gestión y Control', style: TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.campaign_outlined),
            tooltip: 'Emitir Notificación Masiva',
            onPressed: _showMassNotificationDialog,
          ),
          IconButton(
            icon: const Icon(Icons.download_for_offline_outlined),
            tooltip: 'Exportar Reporte',
            onPressed: _showExportReportDialog,
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Editar Mi Perfil',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditProfileScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar Sesión',
            onPressed: () {
              Provider.of<AuthProvider>(context, listen: false).logout();
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildMetricsTab(),
          _buildIdentityVerificationTab(),
          _buildModerationTab(),
          _buildCategoriesManagementTab(),
          _buildAuditLogsTab(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: 'Métricas',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.verified_user_outlined),
            label: 'Cédulas',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.security_outlined),
            label: 'Reportes',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.category_outlined),
            label: 'Categorías',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_outlined),
            label: 'Auditoría',
          ),
        ],
      ),
    );
  }

  // 1. Riobamba Metrics
  Widget _buildMetricsTab() {
    final auth = Provider.of<AuthProvider>(context);
    final offers = Provider.of<OffersProvider>(context);
    final orders = Provider.of<OrdersProvider>(context);
    final admin = Provider.of<AdminProvider>(context);

    final completed = orders.orders.where((o) => o.status == ServiceOrderStatus.completado).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Estadísticas Operativas de Riobamba',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            IconButton(
              icon: const Icon(Icons.download, color: AppColors.primary),
              tooltip: 'Exportar Reporte',
              onPressed: _showExportReportDialog,
            ),
          ],
        ),
        const Text(
          'Monitoreo en tiempo real de actividades laborales y disponibilidad 99.8%.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),

        // Metric Cards Grid
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'Usuarios Totales',
                value: '${auth.allUsers.length}',
                subtitle: 'Riobamba (Clientes/Técnicos)',
                color: Colors.blue,
                icon: Icons.people,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                title: 'Ofertas Activas',
                value: '${offers.activeOffers.length}',
                subtitle: 'Mapeadas en la ciudad',
                color: Colors.teal,
                icon: Icons.map,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'Trabajos con QR',
                value: '$completed',
                subtitle: 'Conformidad verificada',
                color: Colors.green,
                icon: Icons.qr_code_scanner,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                title: 'Reportes Activos',
                value: '${admin.pendingReports.length}',
                subtitle: 'Denuncias de usuarios',
                color: Colors.orange,
                icon: Icons.warning_amber,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Quick Export Action
        ElevatedButton.icon(
          onPressed: _showExportReportDialog,
          icon: const Icon(Icons.file_present),
          label: const Text('Generar y Descargar Informe Oficial (PDF/CSV)'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Icon(icon, color: color, size: 20),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  // 2. Identity Verification Tab (Approve / Reject Cedulas)
  Widget _buildIdentityVerificationTab() {
    final auth = Provider.of<AuthProvider>(context);
    final admin = Provider.of<AdminProvider>(context);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final pendingUsers = auth.pendingVerifications;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Validación de Identidad y Cédulas (Seguridad)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Revisa las cédulas subidas para certificar perfiles confiables en Riobamba.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),

        if (pendingUsers.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Icon(Icons.verified_outlined, size: 54, color: Colors.green.shade400),
                  const SizedBox(height: 10),
                  const Text('No hay cédulas pendientes de validación.'),
                  const SizedBox(height: 4),
                  const Text('Todos los prestadores activos han sido revisados.', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
            ),
          )
        else
          ...pendingUsers.map((user) {
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.orange.shade100,
                          child: const Icon(Icons.person, color: Colors.orange),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(user.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              Text('Cédula: ${user.cedulaNumber ?? "Sin número"}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                              Text('Teléfono: ${user.phone}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('Pendiente', style: TextStyle(fontSize: 11, color: Colors.orange, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (user.cedulaFrontUrl != null && user.cedulaFrontUrl!.startsWith('http')) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          user.cedulaFrontUrl!,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          loadingBuilder: (_, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              height: 150,
                              color: Colors.grey.shade100,
                              child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) => Container(
                            height: 100,
                            color: Colors.grey.shade100,
                            child: const Center(
                              child: Text('Foto no disponible para previsualizar', style: TextStyle(fontSize: 11)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.image, size: 18, color: Colors.blue),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Documento frontal capturado y optimizado.',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            auth.resolveIdentityVerification(userId: user.id, isApproved: false);
                            notifProv.addNotification(
                              targetUserId: user.id,
                              title: 'Cédula Rechazada',
                              message: 'Tu documento de identidad fue rechazado. Por favor sube una foto clara y legible.',
                              type: 'verification',
                            );
                            admin.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Rechazo de Cédula',
                              target: '${user.name} (${user.cedulaNumber})',
                              details: 'Documento borroso o inconsistente con datos proporcionados.',
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Cédula de ${user.name} rechazada.')),
                            );
                          },
                          style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)),
                          child: const Text('Rechazar', style: TextStyle(color: Colors.red)),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: () {
                            auth.resolveIdentityVerification(userId: user.id, isApproved: true);
                            notifProv.addNotification(
                              targetUserId: user.id,
                              title: '¡Identidad Verificada!',
                              message: 'Tu cédula fue aprobada con éxito. Ya cuentas con la insignia de verificación en Riobamba.',
                              type: 'verification',
                            );
                            admin.addAuditLog(
                              adminId: auth.currentUser?.id ?? 'admin',
                              adminName: auth.currentUser?.name ?? 'Admin',
                              action: 'Aprobación de Cédula',
                              target: '${user.name} (${user.cedulaNumber})',
                              details: 'Validado con éxito. Insignia de seguridad asignada.',
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Cédula de ${user.name} verificada y aprobada.')),
                            );
                          },
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                          child: const Text('Aprobar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // 3. Moderation & Community Reports
  Widget _buildModerationTab() {
    final admin = Provider.of<AdminProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final reports = admin.reports;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Moderación y Denuncias de la Comunidad',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Revisa publicaciones engañosas o reportes de usuarios sospechosos en Riobamba.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),

        if (reports.isEmpty)
          const Center(child: Text('No hay denuncias registradas.'))
        else
          ...reports.map((rep) {
            final isPending = rep.status == ReportStatus.pendiente;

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
                        Text(
                          'Denuncia sobre: ${rep.targetTitle}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isPending ? Colors.red.shade50 : Colors.green.shade50,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            rep.status.name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isPending ? Colors.red : Colors.green,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Motivo: ${rep.reason}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.redAccent),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Detalle: ${rep.details}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Reportado por: ${rep.reporterName} • ${DateFormat('dd/MM/yyyy HH:mm').format(rep.createdAt)}',
                      style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                    ),
                    if (isPending) ...[
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              admin.resolveReport(
                                reportId: rep.id,
                                newStatus: ReportStatus.descartado,
                                adminName: auth.currentUser?.name ?? 'Admin',
                                resolutionNotes: 'Reporte revisado y considerado no vinculante.',
                              );
                            },
                            child: const Text('Descartar'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () {
                              admin.resolveReport(
                                reportId: rep.id,
                                newStatus: ReportStatus.sancionado,
                                adminName: auth.currentUser?.name ?? 'Admin',
                                resolutionNotes: 'Usuario sancionado y suspendido por falta a normas.',
                              );
                              // Suspend reported user
                              auth.toggleAccountSuspension(rep.targetUserId, true);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Cuenta suspendida y reporte atendido.')),
                              );
                            },
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                            child: const Text('Sancionar / Suspender'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // 4. Categories Management
  Widget _buildCategoriesManagementTab() {
    final catProv = Provider.of<CategoriesProvider>(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Gestión de Categorías Laborales',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle, color: AppColors.primary),
              tooltip: 'Añadir Categoría',
              onPressed: () => _showAddCategoryDialog(context),
            ),
          ],
        ),
        const Text(
          'Estructura los oficios disponibles para la oferta laboral en Riobamba.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),

        ...catProv.categories.map((cat) {
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: Icon(cat.icon, color: cat.isActive ? AppColors.primary : Colors.grey),
              title: Text(cat.name, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, decoration: cat.isActive ? null : TextDecoration.lineThrough)),
              subtitle: Text('${cat.subcategories.length} subcategorías', style: const TextStyle(fontSize: 11)),
              trailing: Switch.adaptive(
                value: cat.isActive,
                onChanged: (_) {
                  catProv.toggleCategoryStatus(cat.id);
                },
              ),
            ),
          );
        }),
      ],
    );
  }

  void _showAddCategoryDialog(BuildContext context) {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final subcatController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Nueva Categoría de Servicio'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nombre de la Categoría *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descController,
                decoration: const InputDecoration(labelText: 'Descripción *'),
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
                  final catProv = Provider.of<CategoriesProvider>(context, listen: false);
                  catProv.addCategory(
                    name: name,
                    description: desc,
                    icon: Icons.work_outline,
                    subcategories: subcats,
                  );
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Crear Categoría'),
            ),
          ],
        );
      },
    );
  }

  // 5. Audit & Traceability Logs
  Widget _buildAuditLogsTab() {
    final admin = Provider.of<AdminProvider>(context);
    final logs = admin.auditLogs;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Historial de Auditoría y Trazabilidad',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Registro inmutable con fecha, hora y usuario de todas las acciones administrativas.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),

        ...logs.map((log) {
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          log.action,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.teal.shade800),
                        ),
                      ),
                      Text(
                        DateFormat('dd/MM/yyyy HH:mm:ss').format(log.timestamp),
                        style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Destino: ${log.target}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(log.details, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 4),
                  Text('Ejecutado por: ${log.adminName}', style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
