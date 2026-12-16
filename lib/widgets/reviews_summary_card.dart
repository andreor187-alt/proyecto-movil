import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../models/review_model.dart';
import 'star_rating_widget.dart';

/// Tarjeta reutilizable con el resumen estadístico de reseñas (promedio y distribución 1-5 estrellas).
class ReviewsSummaryCard extends StatelessWidget {
  final List<ReviewModel> reviews;
  final double? fallbackRating;
  final String title;

  const ReviewsSummaryCard({
    super.key,
    required this.reviews,
    this.fallbackRating,
    this.title = 'Resumen de Reseñas',
  });

  @override
  Widget build(BuildContext context) {
    final total = reviews.length;
    final double average = total > 0
        ? reviews.fold<double>(0.0, (sum, r) => sum + r.rating) / total
        : (fallbackRating ?? 0.0);

    final Map<int, int> distribution = {5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    for (final rev in reviews) {
      final bucket = rev.rating.round().clamp(1, 5);
      distribution[bucket] = (distribution[bucket] ?? 0) + 1;
    }

    final textPrimary = AppColors.textPrimaryOf(context);
    final textSecondary = AppColors.textSecondaryOf(context);
    final textMuted = AppColors.textMutedOf(context);
    final primaryCol = AppColors.primaryOf(context);
    final borderCol = AppColors.borderOf(context);
    final elevatedBg = AppColors.elevatedOf(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primarySoftOf(context),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.qr_code_2_rounded, size: 13, color: primaryCol),
                    const SizedBox(width: 4),
                    Text(
                      'Verificadas QR',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: primaryCol,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                  decoration: BoxDecoration(
                    color: elevatedBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    children: [
                      Text(
                        average > 0 ? average.toStringAsFixed(1) : 'S/C',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: textPrimary,
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: 6),
                      StarRatingWidget(rating: average, size: 14),
                      const SizedBox(height: 4),
                      Text(
                        total == 1 ? '1 reseña' : '$total reseñas',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 7,
                child: Column(
                  children: [5, 4, 3, 2, 1].map((star) {
                    final count = distribution[star] ?? 0;
                    final ratio = total > 0 ? count / total : 0.0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2.5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            child: Text(
                              '$star★',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 7,
                                backgroundColor: elevatedBg,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  star >= 4
                                      ? primaryCol
                                      : star == 3
                                          ? AppColors.secondaryOf(context)
                                          : AppColors.errorOf(context),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 18,
                            child: Text(
                              '$count',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
