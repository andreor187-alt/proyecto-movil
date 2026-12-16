import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../models/service_order_model.dart';

/// Estadísticas financieras y de desempeño calculadas para un prestador.
class ProviderEarningsStats {
  final double monthlyRevenue;
  final double totalRevenue;
  final double inProgressRevenue;
  final int monthlyCompletedCount;
  final int completedCount;
  final int cancelledCount;
  final int activeCount;
  final String monthLabel;

  const ProviderEarningsStats({
    required this.monthlyRevenue,
    required this.totalRevenue,
    required this.inProgressRevenue,
    required this.monthlyCompletedCount,
    required this.completedCount,
    required this.cancelledCount,
    required this.activeCount,
    required this.monthLabel,
  });

  /// Porcentaje de trabajos completados frente al total de cierres (completados + cancelados).
  /// Devuelve null si aún no existen trabajos cerrados.
  double? get completionRate {
    final closed = completedCount + cancelledCount;
    if (closed == 0) return null;
    return completedCount / closed;
  }

  static const List<String> _monthsEs = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  static String spanishMonth(int month) {
    if (month < 1 || month > 12) return 'Mes actual';
    return _monthsEs[month - 1];
  }

  factory ProviderEarningsStats.fromOrders(
    List<ServiceOrder> orders, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    double monthlyRev = 0;
    double totalRev = 0;
    double inProgressRev = 0;
    int monthlyComp = 0;
    int comp = 0;
    int canc = 0;
    int active = 0;

    for (final order in orders) {
      switch (order.status) {
        case ServiceOrderStatus.completado:
          comp++;
          totalRev += order.effectivePrice;
          final effectiveDate = order.completedAt ?? order.createdAt;
          if (effectiveDate.year == ref.year &&
              effectiveDate.month == ref.month) {
            monthlyComp++;
            monthlyRev += order.effectivePrice;
          }
          break;
        case ServiceOrderStatus.cancelado:
          canc++;
          break;
        case ServiceOrderStatus.pendiente:
        case ServiceOrderStatus.enProgreso:
          active++;
          inProgressRev += order.effectivePrice;
          break;
      }
    }

    return ProviderEarningsStats(
      monthlyRevenue: monthlyRev,
      totalRevenue: totalRev,
      inProgressRevenue: inProgressRev,
      monthlyCompletedCount: monthlyComp,
      completedCount: comp,
      cancelledCount: canc,
      activeCount: active,
      monthLabel: spanishMonth(ref.month),
    );
  }
}

/// Tarjeta ejecutiva de Resumen de Ingresos del Prestador:
/// - Total acumulado del mes actual, total histórico y monto en curso.
/// - Comparativa visual de trabajos completados vs. cancelados y tasa de cumplimiento.
class ProviderEarningsCard extends StatefulWidget {
  final List<ServiceOrder> orders;
  final bool compactCollapsible;

  const ProviderEarningsCard({
    super.key,
    required this.orders,
    this.compactCollapsible = false,
  });

  @override
  State<ProviderEarningsCard> createState() => _ProviderEarningsCardState();
}

class _ProviderEarningsCardState extends State<ProviderEarningsCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final stats = ProviderEarningsStats.fromOrders(widget.orders);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rate = stats.completionRate;
    final completedFlex = stats.completedCount == 0 && stats.cancelledCount == 0
        ? 1
        : stats.completedCount;
    final cancelledFlex = stats.cancelledCount;

    if (widget.compactCollapsible) {
      return Container(
        margin: const EdgeInsets.fromLTRB(14, 10, 14, 2),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        gradient: AppColors.brandGradientOf(context),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ingresos de ${stats.monthLabel}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                          Text(
                            '\$${stats.monthlyRevenue.toStringAsFixed(2)} USD',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _miniStatPill(
                      icon: Icons.check_circle_rounded,
                      label: '${stats.completedCount}',
                      color: AppColors.successOf(context),
                      bg: AppColors.successSoftOf(context),
                    ),
                    const SizedBox(width: 6),
                    _miniStatPill(
                      icon: Icons.cancel_rounded,
                      label: '${stats.cancelledCount}',
                      color: AppColors.errorOf(context),
                      bg: AppColors.errorSoftOf(context),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textMutedOf(context),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 0, 13, 13),
                child: _buildDetailedBreakdown(
                  stats: stats,
                  rate: rate,
                  completedFlex: completedFlex,
                  cancelledFlex: cancelledFlex,
                  isDark: isDark,
                ),
              ),
          ],
        ),
      );
    }

    // Versión completa para la pestaña Portafolio
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(gradient: AppColors.brandGradientOf(context)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'RESUMEN DE INGRESOS • ${stats.monthLabel.toUpperCase()}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '\$${stats.monthlyRevenue.toStringAsFixed(2)} USD',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stats.monthlyCompletedCount == 1
                            ? '1 obra validada por QR este mes'
                            : '${stats.monthlyCompletedCount} obras validadas por QR este mes',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.trending_up_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: _buildDetailedBreakdown(
              stats: stats,
              rate: rate,
              completedFlex: completedFlex,
              cancelledFlex: cancelledFlex,
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailedBreakdown({
    required ProviderEarningsStats stats,
    required double? rate,
    required int completedFlex,
    required int cancelledFlex,
    required bool isDark,
  }) {
    final closedTotal = stats.completedCount + stats.cancelledCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-métricas financieras
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.elevatedOf(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Acumulado histórico',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '\$${stats.totalRevenue.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.secondarySoftOf(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'En curso (${stats.activeCount})',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.secondaryOf(context),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '\$${stats.inProgressRevenue.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: AppColors.secondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Comparativa Completados vs Cancelados
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Completados vs. Cancelados',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            Text(
              rate != null
                  ? '${(rate * 100).round()}% efectividad'
                  : 'Sin cierres aún',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: rate == null
                    ? AppColors.textMuted
                    : (rate >= 0.75 ? AppColors.success : AppColors.warning),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 9,
            child: closedTotal == 0
                ? Container(
                    color: isDark ? const Color(0xFF1F4B5C) : AppColors.border,
                  )
                : Row(
                    children: [
                      if (completedFlex > 0)
                        Expanded(
                          flex: completedFlex,
                          child: Container(color: AppColors.success),
                        ),
                      if (cancelledFlex > 0)
                        Expanded(
                          flex: cancelledFlex,
                          child: Container(color: AppColors.error),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    size: 14, color: AppColors.success),
                const SizedBox(width: 4),
                Text(
                  '${stats.completedCount} completados',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.cancel_rounded,
                    size: 14, color: AppColors.error),
                const SizedBox(width: 4),
                Text(
                  '${stats.cancelledCount} cancelados',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _miniStatPill({
    required IconData icon,
    required String label,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
