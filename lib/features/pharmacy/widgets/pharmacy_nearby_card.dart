import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_shimmer.dart';

/// Nearby pharmacy card, shaped like the hotel and grocery cards: a full-bleed
/// plate with the pharmacy's artwork and its distance riding on top, then the
/// name, the address, a rating row and a circular go-to action — no block
/// button, because the whole card is tappable.
///
/// The card sizes to its own content ([MainAxisSize.min], no [Expanded] or
/// [Spacer] on its own column), so a rail built from it can be as tall as the
/// largest text scale needs instead of clipping inside a fixed-height box.
class PharmacyNearbyCard extends StatelessWidget {
  const PharmacyNearbyCard({
    super.key,
    required this.name,
    required this.distanceLabel,
    required this.rating,
    required this.reviewCount,
    required this.productCount,
    required this.l10n,
    required this.onTap,
    this.address,
    this.imageUrl,
  });

  final String name;
  final String distanceLabel;
  final double rating;
  final int reviewCount;
  final int productCount;
  final AppLocalizations l10n;
  final VoidCallback onTap;
  final String? address;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final hasArtwork = imageUrl != null && imageUrl!.trim().isNotEmpty;
    final hasAddress = address?.trim().isNotEmpty == true;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 268,
        margin: const EdgeInsets.only(right: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  width: double.infinity,
                  height: 70,
                  decoration: BoxDecoration(
                    color: AppColors.pharmacyBg,
                    image: hasArtwork
                        ? DecorationImage(
                            image: NetworkImage(imageUrl!),
                            fit: BoxFit.cover,
                            alignment: Alignment.centerRight,
                          )
                        : null,
                  ),
                  child: hasArtwork
                      ? null
                      : const Center(
                          child: Icon(
                            LucideIcons.pill,
                            size: 26,
                            color: AppColors.pharmacy,
                          ),
                        ),
                ),
                Positioned(
                  top: 10,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusFull,
                      ),
                    ),
                    child: Text(
                      distanceLabel,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.pharmacy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTextStyles.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.mapPin,
                        size: 13,
                        color: AppColors.grey,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          hasAddress
                              ? address!
                              : l10n.t('pharmacy.distance_unknown'),
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.grey,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.star_fill,
                        size: 14,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${rating.toStringAsFixed(1)} ($reviewCount)',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.dark,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        LucideIcons.pillBottle,
                        size: 14,
                        color: AppColors.pharmacy,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          l10n.t(
                            'pharmacy.medicines_count_short',
                            params: {'count': '$productCount'},
                          ),
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.grey,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.t('pharmacy.view_details'),
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.pharmacy,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: AppColors.tile,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.arrowRight,
                          size: 15,
                          color: AppColors.dark,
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
    );
  }
}

/// Shimmering stand-in for [PharmacyNearbyCard], with the same sections so
/// the rail does not jump when the pharmacies arrive.
class PharmacyNearbySkeletonCard extends StatelessWidget {
  const PharmacyNearbySkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 268,
      margin: const EdgeInsets.only(right: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        border: Border.all(color: AppColors.border),
      ),
      child: const AppShimmer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBlock(width: double.infinity, height: 70, radius: 0),
            Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBlock(width: 140, height: 12, radius: 8),
                  SizedBox(height: 6),
                  ShimmerBlock(width: 170, height: 10, radius: 8),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      ShimmerBlock(width: 64, height: 12, radius: 8),
                      SizedBox(width: 8),
                      ShimmerBlock(width: 56, height: 12, radius: 8),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ShimmerBlock(
                          width: double.infinity,
                          height: 10,
                          radius: 8,
                        ),
                      ),
                      SizedBox(width: 8),
                      ShimmerBlock(width: 28, height: 28, radius: 999),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
