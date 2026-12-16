import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/brand_widgets.dart';

class SuspendedAccountScreen extends StatelessWidget {
  const SuspendedAccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final hasTempExpiry = user?.suspendedUntil != null;
    final reasonText = (user?.suspensionReason != null &&
            user!.suspensionReason!.trim().isNotEmpty)
        ? user.suspensionReason!.trim()
        : 'Cuenta (${user?.email ?? ""}) en revisión por reportes comunitarios o alertas de seguridad. Mientras esté suspendida no podrás publicar ni contratar.';

    return Scaffold(
      backgroundColor: AppColors.bgOf(context),
      appBar: BrandGradientAppBar(
        subtitle: 'Control de Seguridad Comunitaria',
        actions: [
          TextButton.icon(
            onPressed: () => auth.logout(),
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            icon:
                const Icon(Icons.logout_rounded, size: 16, color: Colors.white),
            label: const Text(
              'Salir',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ResponsiveContent(
              maxWidth: 500,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.borderOf(context)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x22041218),
                          blurRadius: 16,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: AppColors.errorSoftOf(context),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.errorOf(context)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Icon(
                            Icons.shield_outlined,
                            size: 36,
                            color: AppColors.errorOf(context),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.errorSoftOf(context),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            hasTempExpiry
                                ? 'SUSPENSIÓN TEMPORAL ACTIVA'
                                : 'CUENTA SUSPENDIDA POR MODERACIÓN',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: AppColors.errorOf(context),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Acceso Restringido',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Hola ${user?.name ?? "Usuario"}, tu cuenta fue pausada por el equipo de seguridad de FleaMarket Riobamba.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondaryOf(context),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.errorSoftOf(context),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.errorOf(context)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MOTIVO REGISTRADO',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: AppColors.errorOf(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                reasonText,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimaryOf(context),
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 15,
                                    color: AppColors.errorOf(context),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      hasTempExpiry
                                          ? 'Vigente hasta: ${DateFormat('dd/MM/yyyy HH:mm').format(user!.suspendedUntil!)}'
                                          : 'Duración: Indefinida (sujeta a revisión administrativa)',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.errorOf(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.support_agent_rounded,
                            color: AppColors.primaryOf(context), size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Si consideras que es un error, solicita revisión administrativa escribiendo a soporte@fleamarket-riobamba.ec indicando tu correo (${user?.email ?? ""}).',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondaryOf(context),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: () => auth.logout(),
                      icon: Icon(Icons.logout_rounded,
                          size: 18, color: AppColors.textPrimaryOf(context)),
                      label: const Text('Cerrar Sesión'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.surfaceOf(context),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
