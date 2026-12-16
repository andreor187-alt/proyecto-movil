import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/direct_launcher.dart';
import '../../core/utils/image_helper.dart';
import '../../core/utils/provider_ranking_helper.dart';
import '../../models/report_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/offer_card.dart';
import '../../widgets/reviews_summary_card.dart';
import '../../widgets/star_rating_widget.dart';
import '../common/top_providers_ranking_screen.dart';
import 'offer_detail_screen.dart';
import 'report_modal_sheet.dart';

class ProviderProfileScreen extends StatelessWidget {
  final String providerId;
  final String providerName;
  final String? providerPhone;
  final double? providerRating;
  final bool? providerIsVerified;

  const ProviderProfileScreen({
    super.key,
    required this.providerId,
    required this.providerName,
    this.providerPhone,
    this.providerRating,
    this.providerIsVerified,
  });

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final offersProv = Provider.of<OffersProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);

    final UserModel? providerUser = auth.allUsers
        .where((u) => u.id == providerId)
        .cast<UserModel?>()
        .firstOrNull;

    final displayName = providerUser?.name.isNotEmpty == true
        ? providerUser!.name
        : providerName;
    final displayPhone = providerUser?.phone.isNotEmpty == true
        ? providerUser!.phone
        : (providerPhone ?? '');
    final isVerified = providerUser?.isVerified ?? (providerIsVerified ?? false);
    final displayBio = providerUser?.bio?.isNotEmpty == true
        ? providerUser!.bio!
        : 'Prestador de servicios ocasionales registrado en FleaMarket Riobamba.';
    final avatarProvider = resolveImageProvider(providerUser?.photoUrl);

    final reviews = ordersProv.getReviewsForProvider(providerId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final providerOffers = offersProv.activeOffers
        .where((o) => o.providerId == providerId)
        .toList();

    final completedJobsCount = ordersProv
        .getOrdersByProvider(providerId)
        .where((o) => o.status == ServiceOrderStatus.completado)
        .length;

    final double avgRating = reviews.isNotEmpty
        ? reviews.fold<double>(0.0, (s, r) => s + r.rating) / reviews.length
        : (providerUser?.rating ?? providerRating ?? 5.0);

    final rankEntry = ProviderRankingHelper.findProviderEntry(
      providerId: providerId,
      users: auth.allUsers,
      reviews: ordersProv.reviews,
      orders: ordersProv.orders,
      offers: offersProv.allOffers,
    );

    return Scaffold(
      appBar: BrandGradientAppBar(
        title: 'Portafolio del Técnico',
        subtitle: 'Riobamba, Chimborazo',
        showLogo: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.flag_outlined, color: Colors.white),
            tooltip: 'Reportar Usuario',
            onPressed: () {
              ReportModalSheet.show(
                context,
                targetType: ReportTargetType.usuario,
                targetId: providerId,
                targetTitle: displayName,
                targetUserId: providerId,
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ResponsiveContent(
          maxWidth: 880,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Credential Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        width: 2,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: AppColors.primaryDark,
                      backgroundImage: avatarProvider,
                      child: avatarProvider == null
                          ? Text(
                              displayName.isNotEmpty
                                  ? displayName[0].toUpperCase()
                                  : 'P',
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          displayName,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                      if (isVerified) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.verified_rounded,
                            color: AppColors.primaryOf(context), size: 20),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (rankEntry != null) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const TopProvidersRankingScreen(),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.emoji_events_rounded,
                              size: 14,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Puesto #${rankEntry.rank} • ${rankEntry.recognitionLabel}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFD97706),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      StarRatingWidget(rating: avgRating, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        '${avgRating.toStringAsFixed(1)} (${reviews.length} reseñas)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isVerified
                              ? AppColors.primarySoftOf(context)
                              : AppColors.elevatedOf(context),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isVerified ? '✓ Cédula Verificada' : 'Cédula sin certificar',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isVerified
                                ? AppColors.primaryOf(context)
                                : AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.sandOf(context),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Riobamba, EC',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    displayBio,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondaryOf(context),
                      height: 1.4,
                    ),
                  ),
                  if (displayPhone.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          DirectLauncher.makePhoneCall(
                            context: context,
                            phoneNumber: displayPhone,
                          );
                        },
                        icon: const Icon(Icons.phone_in_talk_rounded, size: 17),
                        label: const Text('Llamar al Técnico'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Metrics strip
            Row(
              children: [
                Expanded(
                  child: _buildStatBox(
                    context: context,
                    label: 'Obras QR',
                    value: '$completedJobsCount',
                    icon: Icons.qr_code_scanner_rounded,
                    color: AppColors.primaryOf(context),
                    softBg: AppColors.primarySoftOf(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildStatBox(
                    context: context,
                    label: 'Ofertas Activas',
                    value: '${providerOffers.length}',
                    icon: Icons.handyman_rounded,
                    color: AppColors.textPrimaryOf(context),
                    softBg: AppColors.sandOf(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildStatBox(
                    context: context,
                    label: 'Reseñas',
                    value: '${reviews.length}',
                    icon: Icons.star_rounded,
                    color: AppColors.secondaryOf(context),
                    softBg: AppColors.secondarySoftOf(context),
                  ),
                ),
              ],
            ),

            // Galería de trabajos terminados del técnico
            if (providerUser != null && providerUser.portfolioUrls.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Galería de Trabajos Realizados (${providerUser.portfolioUrls.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 114,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: providerUser.portfolioUrls.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (ctx, i) {
                    final imgUrl = providerUser.portfolioUrls[i];
                    return GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (dCtx) => Dialog(
                            backgroundColor: AppColors.primaryDark,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Trabajo de $displayName',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () => Navigator.pop(dCtx),
                                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                                      ),
                                    ],
                                  ),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: InteractiveViewer(
                                      minScale: 1.0,
                                      maxScale: 4.0,
                                      child: buildSmartImage(
                                        imgUrl,
                                        height: 320,
                                        width: double.infinity,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: buildSmartImage(
                          imgUrl,
                          width: 136,
                          height: 114,
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),

            ReviewsSummaryCard(
              reviews: reviews,
              fallbackRating: avgRating,
              title: 'Resumen de Reputación y Reseñas',
            ),
            const SizedBox(height: 16),

            Text(
              'Opiniones de Clientes (${reviews.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (reviews.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Text(
                  'Este prestador aún no tiene reseñas verificadas con código QR.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: AppColors.textMutedOf(context)),
                ),
              )
            else
              ...reviews.map((rev) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                rev.clientName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            StarRatingWidget(rating: rev.rating, size: 14),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Servicio: ${rev.offerTitle}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          rev.comment,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          DateFormat('dd/MM/yyyy').format(rev.createdAt),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

            const SizedBox(height: 18),
            Text(
              'Servicios Publicados por $displayName (${providerOffers.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (providerOffers.isEmpty)
              const Text(
                'No tiene otras ofertas activas en este momento.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
              )
            else
              ...providerOffers.map((offer) {
                return OfferCard(
                  offer: offer,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OfferDetailScreen(offer: offer),
                      ),
                    );
                  },
                );
              }),
            const SizedBox(height: 20),
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatBox({
    required BuildContext context,
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required Color softBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: softBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}
