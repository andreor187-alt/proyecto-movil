import '../../models/review_model.dart';
import '../../models/service_offer_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';

/// Niveles oficiales de reconocimiento en el Ranking de Prestadores de Riobamba.
enum RankingBadgeTier {
  oro,
  plata,
  bronce,
  altamenteConfiable,
  destacado,
}

/// Entrada calculada de un prestador en el Ranking Oficial de Confianza.
class ProviderRankingEntry {
  final int rank;
  final UserModel provider;
  final double averageRating;
  final int reviewsCount;
  final int completedJobsCount;
  final int activeOffersCount;
  final String primaryCategoryId;
  final String primaryCategoryName;
  final double trustScore;
  final RankingBadgeTier tier;

  const ProviderRankingEntry({
    required this.rank,
    required this.provider,
    required this.averageRating,
    required this.reviewsCount,
    required this.completedJobsCount,
    required this.activeOffersCount,
    required this.primaryCategoryId,
    required this.primaryCategoryName,
    required this.trustScore,
    required this.tier,
  });

  String get recognitionLabel {
    switch (tier) {
      case RankingBadgeTier.oro:
        return 'Top #1 • Más Confiable';
      case RankingBadgeTier.plata:
        return 'Top #2 • Excelencia';
      case RankingBadgeTier.bronce:
        return 'Top #3 • Destacado';
      case RankingBadgeTier.altamenteConfiable:
        return 'Altamente Confiable';
      case RankingBadgeTier.destacado:
        return 'Prestador Activo';
    }
  }
}

/// Motor centralizado de puntuación y clasificación de los mejores prestadores.
/// Combina calificación ponderada (evita que 0 reseñas superen a técnicos con historial real),
/// obras validadas con código QR y verificación oficial de cédula.
class ProviderRankingHelper {
  /// Calcula el ranking ordenado de mayor a menor confiabilidad.
  /// Si [categoryId] se especifica, filtra únicamente prestadores con ofertas en ese oficio.
  static List<ProviderRankingEntry> buildRanking({
    required List<UserModel> users,
    required List<ReviewModel> reviews,
    required List<ServiceOrder> orders,
    required List<ServiceOffer> offers,
    String? categoryId,
  }) {
    final activeProviders = users
        .where((u) => u.role == UserRole.prestador && !u.isSuspended)
        .toList();

    final rawItems = <_RawRankItem>[];

    for (final provider in activeProviders) {
      final provOffers = offers
          .where((o) => o.providerId == provider.id && o.isActive && !o.isModerated)
          .toList();

      if (categoryId != null && categoryId.isNotEmpty) {
        final hasCat = provOffers.any((o) => o.categoryId == categoryId);
        if (!hasCat) continue;
      }

      final provReviews =
          reviews.where((r) => r.providerId == provider.id).toList();
      final completedJobs = orders
          .where(
            (o) =>
                o.providerId == provider.id &&
                o.status == ServiceOrderStatus.completado,
          )
          .length;

      final int totalReviews = provReviews.isNotEmpty
          ? provReviews.length
          : provider.reviewsCount;
      final double avgRating = provReviews.isNotEmpty
          ? provReviews.fold<double>(0.0, (s, r) => s + r.rating) /
              provReviews.length
          : (totalReviews > 0 ? provider.rating : 0.0);

      // Promedio bayesiano ponderado (prior = 4.0 con peso 2) para premiar
      // consistentemente a técnicos con reseñas verificadas reales.
      final double weightedRating = totalReviews > 0
          ? ((avgRating * totalReviews) + (4.0 * 2)) / (totalReviews + 2)
          : 3.5;

      final double verifiedBonus = provider.isVerified ? 0.25 : 0.0;
      final double qrJobsBonus =
          (completedJobs * 0.05).clamp(0.0, 0.45).toDouble();
      final double trustScore =
          weightedRating + verifiedBonus + qrJobsBonus;

      final String mainCatId =
          provOffers.isNotEmpty ? provOffers.first.categoryId : '';
      final String mainCatName = provOffers.isNotEmpty
          ? provOffers.first.categoryName
          : 'Servicios Generales';

      rawItems.add(
        _RawRankItem(
          provider: provider,
          averageRating: totalReviews > 0 ? avgRating : provider.rating,
          reviewsCount: totalReviews,
          completedJobsCount: completedJobs,
          activeOffersCount: provOffers.length,
          primaryCategoryId: mainCatId,
          primaryCategoryName: mainCatName,
          trustScore: trustScore,
        ),
      );
    }

    rawItems.sort((a, b) {
      final scoreCmp = b.trustScore.compareTo(a.trustScore);
      if (scoreCmp != 0) return scoreCmp;
      final ratingCmp = b.averageRating.compareTo(a.averageRating);
      if (ratingCmp != 0) return ratingCmp;
      final revCmp = b.reviewsCount.compareTo(a.reviewsCount);
      if (revCmp != 0) return revCmp;
      final jobsCmp = b.completedJobsCount.compareTo(a.completedJobsCount);
      if (jobsCmp != 0) return jobsCmp;
      if (a.provider.isVerified != b.provider.isVerified) {
        return b.provider.isVerified ? 1 : -1;
      }
      return a.provider.name.compareTo(b.provider.name);
    });

    final result = <ProviderRankingEntry>[];
    for (int i = 0; i < rawItems.length; i++) {
      final item = rawItems[i];
      final rank = i + 1;
      final RankingBadgeTier tier;
      if (rank == 1) {
        tier = RankingBadgeTier.oro;
      } else if (rank == 2) {
        tier = RankingBadgeTier.plata;
      } else if (rank == 3) {
        tier = RankingBadgeTier.bronce;
      } else if (item.provider.isVerified &&
          item.averageRating >= 4.5 &&
          item.reviewsCount >= 1) {
        tier = RankingBadgeTier.altamenteConfiable;
      } else {
        tier = RankingBadgeTier.destacado;
      }

      result.add(
        ProviderRankingEntry(
          rank: rank,
          provider: item.provider,
          averageRating: double.parse(item.averageRating.toStringAsFixed(1)),
          reviewsCount: item.reviewsCount,
          completedJobsCount: item.completedJobsCount,
          activeOffersCount: item.activeOffersCount,
          primaryCategoryId: item.primaryCategoryId,
          primaryCategoryName: item.primaryCategoryName,
          trustScore: double.parse(item.trustScore.toStringAsFixed(3)),
          tier: tier,
        ),
      );
    }
    return result;
  }

  /// Encuentra la posición y reconocimiento de un prestador específico.
  static ProviderRankingEntry? findProviderEntry({
    required String providerId,
    required List<UserModel> users,
    required List<ReviewModel> reviews,
    required List<ServiceOrder> orders,
    required List<ServiceOffer> offers,
  }) {
    final all = buildRanking(
      users: users,
      reviews: reviews,
      orders: orders,
      offers: offers,
    );
    for (final entry in all) {
      if (entry.provider.id == providerId) return entry;
    }
    return null;
  }
}

class _RawRankItem {
  final UserModel provider;
  final double averageRating;
  final int reviewsCount;
  final int completedJobsCount;
  final int activeOffersCount;
  final String primaryCategoryId;
  final String primaryCategoryName;
  final double trustScore;

  const _RawRankItem({
    required this.provider,
    required this.averageRating,
    required this.reviewsCount,
    required this.completedJobsCount,
    required this.activeOffersCount,
    required this.primaryCategoryId,
    required this.primaryCategoryName,
    required this.trustScore,
  });
}
