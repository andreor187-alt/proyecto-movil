import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/direct_launcher.dart';
import '../models/service_offer_model.dart';
import '../providers/auth_provider.dart';
import '../providers/offers_provider.dart';
import '../services/location_service.dart';
import 'brand_widgets.dart';

class OfferCard extends StatelessWidget {
  final ServiceOffer offer;
  final VoidCallback onTap;

  const OfferCard({
    super.key,
    required this.offer,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final locationService = Provider.of<LocationService>(context);
    final offersProv = Provider.of<OffersProvider?>(context);
    final isFav = offersProv?.isFavorite(offer.id) ?? false;
    final distanceMeters = locationService.calculateDistanceTo(offer.latitude, offer.longitude);
    final formattedDistance = locationService.formatDistance(distanceMeters);
    final catStyle = CategoryVisualStyle.resolve('${offer.categoryId} ${offer.categoryName}');
    final textPrimary = AppColors.textPrimaryOf(context);
    final textSecondary = AppColors.textSecondaryOf(context);
    final primaryColor = AppColors.primaryOf(context);
    final secondaryColor = AppColors.secondaryOf(context);
    final elevatedBg = AppColors.elevatedOf(context);
    final borderColor = AppColors.borderOf(context);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Vector Category Badge & Terracotta Price Pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: catStyle.adaptiveAccent(context),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(catStyle.icon, color: Colors.white, size: 16),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            offer.categoryName.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (offersProv != null) ...[
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () {
                            final authProv = Provider.of<AuthProvider?>(
                              context,
                              listen: false,
                            );
                            if (authProv?.currentUser != null) {
                              authProv!.toggleFavoriteOffer(offer.id);
                            } else {
                              offersProv.toggleFavorite(offer.id);
                            }
                          },
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isFav
                                  ? AppColors.errorSoftOf(context)
                                  : elevatedBg,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isFav
                                    ? AppColors.errorOf(context).withValues(alpha: 0.45)
                                    : borderColor,
                              ),
                            ),
                            child: Icon(
                              isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 17,
                              color: isFav
                                  ? AppColors.errorOf(context)
                                  : textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySoftOf(context),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: secondaryColor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: 'Desde ',
                                style: TextStyle(
                                  color: secondaryColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 10,
                                ),
                              ),
                              TextSpan(
                                text: '\$${offer.priceRef.toStringAsFixed(0)}',
                                style: TextStyle(
                                  color: secondaryColor,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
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
              const SizedBox(height: 10),

              // Title
              Text(
                offer.title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                  height: 1.25,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),

              // Description snippet
              Text(
                offer.description,
                style: TextStyle(
                  fontSize: 12.5,
                  color: textSecondary,
                  height: 1.35,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),

              // Clean Pills for Sector + Distance & Schedule (no ugly manual truncation)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: elevatedBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.place_rounded, size: 13, color: secondaryColor),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            formattedDistance.isNotEmpty
                                ? '${offer.sectorName} • $formattedDistance'
                                : offer.sectorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: elevatedBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.access_time_rounded, size: 13, color: textSecondary),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            offer.schedule,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1),
              ),

              // Footer: Verified Provider + Tactile Action Pills (40dp comfortable touch targets)
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.primaryDark,
                      child: Text(
                        offer.providerName.isNotEmpty ? offer.providerName[0].toUpperCase() : 'P',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                offer.providerName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: textPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (offer.providerIsVerified) ...[
                              const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoftOf(context),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  '✓ C.I.',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: primaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, size: 14, color: Colors.amber),
                            const SizedBox(width: 2),
                            Text(
                              offer.providerRating.toStringAsFixed(1),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.isDark(context)
                                    ? AppColors.darkWarning
                                    : const Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Tactile In-App Chat / Detail Pill
                  Material(
                    color: AppColors.primarySoftOf(context),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.forum_outlined, size: 15, color: primaryColor),
                            const SizedBox(width: 4),
                            Text(
                              'Ver / Chat',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Tactile Phone Call Pill
                  Material(
                    color: AppColors.isDark(context)
                        ? AppColors.darkElevated
                        : AppColors.primaryDark.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        DirectLauncher.makePhoneCall(
                          context: context,
                          phoneNumber: offer.providerPhone,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Icon(
                          Icons.phone_in_talk_rounded,
                          size: 16,
                          color: AppColors.primaryInkOf(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
