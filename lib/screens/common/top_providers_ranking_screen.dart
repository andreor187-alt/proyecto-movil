import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/image_helper.dart';
import '../../core/utils/provider_ranking_helper.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/star_rating_widget.dart';
import '../client/provider_profile_screen.dart';

/// Ranking Oficial de los Prestadores Mejor Puntuados y Más Confiables de Riobamba.
/// Incluye podio Top 3, filtro por oficio, tarjeta personal de reconocimiento (rol prestador)
/// y acceso directo al portafolio y reseñas verificadas por QR de cada técnico.
class TopProvidersRankingScreen extends StatefulWidget {
  const TopProvidersRankingScreen({super.key});

  @override
  State<TopProvidersRankingScreen> createState() =>
      _TopProvidersRankingScreenState();
}

class _TopProvidersRankingScreenState extends State<TopProvidersRankingScreen> {
  String? _selectedCategoryId;

  Color _medalColor(RankingBadgeTier tier) {
    switch (tier) {
      case RankingBadgeTier.oro:
        return const Color(0xFFF59E0B);
      case RankingBadgeTier.plata:
        return const Color(0xFF94A3B8);
      case RankingBadgeTier.bronce:
        return const Color(0xFFD97706);
      case RankingBadgeTier.altamenteConfiable:
        return AppColors.primary;
      case RankingBadgeTier.destacado:
        return AppColors.textMuted;
    }
  }

  void _openProviderProfile(ProviderRankingEntry entry) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderProfileScreen(
          providerId: entry.provider.id,
          providerName: entry.provider.name,
          providerPhone: entry.provider.phone,
          providerRating: entry.averageRating,
          providerIsVerified: entry.provider.isVerified,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final offersProv = Provider.of<OffersProvider>(context);
    final catProv = Provider.of<CategoriesProvider>(context);
    final currentUser = auth.currentUser;

    final ranking = ProviderRankingHelper.buildRanking(
      users: auth.allUsers,
      reviews: ordersProv.reviews,
      orders: ordersProv.orders,
      offers: offersProv.allOffers,
      categoryId: _selectedCategoryId,
    );

    final myEntry = currentUser?.role == UserRole.prestador
        ? ProviderRankingHelper.findProviderEntry(
            providerId: currentUser!.id,
            users: auth.allUsers,
            reviews: ordersProv.reviews,
            orders: ordersProv.orders,
            offers: offersProv.allOffers,
          )
        : null;

    final top3 = ranking.take(3).toList();
    final rest = ranking.length > 3 ? ranking.sublist(3) : <ProviderRankingEntry>[];

    return Scaffold(
      appBar: const BrandGradientAppBar(
        title: 'Ranking de Prestadores',
        subtitle: 'Los técnicos mejor puntuados y más confiables',
        showLogo: false,
      ),
      body: ResponsiveContent(
        maxWidth: 940,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            // Banner informativo de confianza verificada
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                gradient: AppColors.brandGradientOf(context),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryDark.withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: const Color(0xFFFBBF24).withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Icon(
                      Icons.emoji_events_rounded,
                      color: Color(0xFFFBBF24),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Cuadro de Honor • FleaMarket Riobamba',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Calculado con reseñas reales, trabajos validados por código QR y cédula verificada.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: 11.5,
                            height: 1.32,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tarjeta personal de reconocimiento si quien entra es Prestador
            if (myEntry != null) ...[
              _buildMyProviderRecognitionCard(context, myEntry, ranking.length),
              const SizedBox(height: 12),
            ],

            // Filtro por oficio
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _catChip(
                    context,
                    label: 'Todos los oficios',
                    selected: _selectedCategoryId == null,
                    onTap: () => setState(() => _selectedCategoryId = null),
                  ),
                  ...catProv.activeCategories.map((cat) {
                    final style = CategoryVisualStyle.resolve(
                      '${cat.id} ${cat.name}',
                      customIcon: cat.icon,
                    );
                    final sel = _selectedCategoryId == cat.id;
                    return Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _catChip(
                        context,
                        label: cat.name,
                        icon: style.icon,
                        selected: sel,
                        onTap: () => setState(
                          () => _selectedCategoryId = sel ? null : cat.id,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (ranking.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.emoji_events_outlined,
                      size: 46,
                      color: AppColors.primaryOf(context),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Aún no hay prestadores en este oficio',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Prueba seleccionando "Todos los oficios" para ver el ranking general de Riobamba.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              // Podio Top 3
              if (top3.isNotEmpty) ...[
                Text(
                  'PODIO DE CONFIANZA',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
                const SizedBox(height: 10),
                _buildPodium(context, top3),
                const SizedBox(height: 18),
              ],

              // Detalle del listado completo (Top 3 detallado + #4 en adelante)
              Text(
                rest.isNotEmpty
                    ? 'CLASIFICACIÓN COMPLETA (${ranking.length})'
                    : 'DETALLE DE RECONOCIMIENTOS (${ranking.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 10),
              ...ranking.map(
                (entry) => _buildLeaderboardCard(
                  context,
                  entry,
                  isMe: currentUser?.id == entry.provider.id,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMyProviderRecognitionCard(
    BuildContext context,
    ProviderRankingEntry me,
    int totalProviders,
  ) {
    final medalCol = _medalColor(me.tier);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: medalCol.withValues(alpha: 0.55), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: medalCol.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              '#${me.rank}',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: medalCol,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tu Reconocimiento: ${me.recognitionLabel}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Puesto #${me.rank} de $totalProviders técnicos • ★ ${me.averageRating.toStringAsFixed(1)} (${me.reviewsCount} reseñas) • ${me.completedJobsCount} obras QR',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
                if (!me.provider.isVerified) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Tip: Verifica tu cédula y valida obras con QR para subir más rápido al Top 3.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondaryOf(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPodium(BuildContext context, List<ProviderRankingEntry> top3) {
    final first = top3[0];
    final second = top3.length > 1 ? top3[1] : null;
    final third = top3.length > 2 ? top3[2] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (second != null)
          Expanded(
            child: _podiumColumn(
              context,
              entry: second,
              podiumHeight: 72,
              medalColor: const Color(0xFF94A3B8),
              medalEmoji: '🥈',
            ),
          )
        else
          const Spacer(),
        const SizedBox(width: 8),
        Expanded(
          flex: 12,
          child: _podiumColumn(
            context,
            entry: first,
            podiumHeight: 96,
            medalColor: const Color(0xFFF59E0B),
            medalEmoji: '👑',
            isChampion: true,
          ),
        ),
        const SizedBox(width: 8),
        if (third != null)
          Expanded(
            child: _podiumColumn(
              context,
              entry: third,
              podiumHeight: 58,
              medalColor: const Color(0xFFD97706),
              medalEmoji: '🥉',
            ),
          )
        else
          const Spacer(),
      ],
    );
  }

  Widget _podiumColumn(
    BuildContext context, {
    required ProviderRankingEntry entry,
    required double podiumHeight,
    required Color medalColor,
    required String medalEmoji,
    bool isChampion = false,
  }) {
    final avatar = resolveImageProvider(entry.provider.photoUrl);

    return GestureDetector(
      onTap: () => _openProviderProfile(entry),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(medalEmoji, style: TextStyle(fontSize: isChampion ? 22 : 18)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: medalColor, width: isChampion ? 3 : 2.2),
            ),
            child: CircleAvatar(
              radius: isChampion ? 30 : 24,
              backgroundColor: AppColors.primaryDark,
              backgroundImage: avatar,
              child: avatar == null
                  ? Text(
                      entry.provider.name.isNotEmpty
                          ? entry.provider.name[0].toUpperCase()
                          : 'P',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isChampion ? 21 : 17,
                        fontWeight: FontWeight.w900,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            entry.provider.name.split(' ').first,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isChampion ? 13 : 12,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
          Text(
            '★ ${entry.averageRating.toStringAsFixed(1)} (${entry.reviewsCount})',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: medalColor,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: podiumHeight,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  medalColor.withValues(alpha: isChampion ? 0.30 : 0.20),
                  AppColors.surfaceOf(context),
                ],
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border.all(color: medalColor.withValues(alpha: 0.55)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '#${entry.rank}',
                  style: TextStyle(
                    fontSize: isChampion ? 22 : 17,
                    fontWeight: FontWeight.w900,
                    color: medalColor,
                  ),
                ),
                Text(
                  '${entry.completedJobsCount} QR',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardCard(
    BuildContext context,
    ProviderRankingEntry entry, {
    bool isMe = false,
  }) {
    final medalCol = _medalColor(entry.tier);
    final avatar = resolveImageProvider(entry.provider.photoUrl);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isMe
              ? AppColors.primaryOf(context)
              : entry.rank <= 3
                  ? medalCol.withValues(alpha: 0.45)
                  : AppColors.borderOf(context),
          width: (isMe || entry.rank <= 3) ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openProviderProfile(entry),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              // Posición / Medalla
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: medalCol.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  '#${entry.rank}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: medalCol,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primaryDark,
                backgroundImage: avatar,
                child: avatar == null
                    ? Text(
                        entry.provider.name.isNotEmpty
                            ? entry.provider.name[0].toUpperCase()
                            : 'P',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${entry.provider.name}${isMe ? " (Tú)" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ),
                        if (entry.provider.isVerified) ...[
                          const SizedBox(width: 5),
                          Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: AppColors.primaryOf(context),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: medalCol.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            entry.recognitionLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: medalCol,
                            ),
                          ),
                        ),
                        Text(
                          entry.primaryCategoryName,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        StarRatingWidget(rating: entry.averageRating, size: 13),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '${entry.averageRating.toStringAsFixed(1)} • ${entry.reviewsCount} reseñas • ${entry.completedJobsCount} obras QR',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ),
                      ],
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
    );
  }

  Widget _catChip(
    BuildContext context, {
    required String label,
    IconData? icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isDark = AppColors.isDark(context);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
              : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
                : AppColors.borderOf(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected
                    ? (isDark ? const Color(0xFF05181F) : Colors.white)
                    : AppColors.primaryOf(context),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: selected
                    ? (isDark ? const Color(0xFF05181F) : Colors.white)
                    : AppColors.textPrimaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
