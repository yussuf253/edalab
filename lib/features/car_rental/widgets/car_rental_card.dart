import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../services/car_rental_service.dart';

/// The car card the rental module shows: photo plate with availability and
/// badge chips, name, spec row and the daily price. Shared by the car-rental
/// screen and the ride screen's Rent tab so both read identically.
class CarRentalCard extends StatelessWidget {
  const CarRentalCard({super.key, required this.car, required this.onTap});

  final CarRentalCar car;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Hero(
                  tag: 'rental-car-${car.id}',
                  child: _CarImage(car: car, height: 190),
                ),
                if (car.badge != null && car.badge!.isNotEmpty)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        car.badge!,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: car.available
                          ? AppColors.successLight
                          : AppColors.errorLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      l10n.t(
                        car.available
                            ? 'car_rental.available'
                            : 'car_rental.unavailable',
                      ),
                      style: AppTextStyles.labelSmall.copyWith(
                        color: car.available
                            ? AppColors.primaryDark
                            : AppColors.error,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(car.name, style: AppTextStyles.h4),
                  const SizedBox(height: 4),
                  Text(
                    '${car.year > 0 ? '${car.year} · ' : ''}${car.type}',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.grey,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      _CarSpec(
                        icon: LucideIcons.users,
                        text: l10n.t(
                          'car_rental.seat_count',
                          params: {'count': '${car.seats}'},
                        ),
                      ),
                      if (car.transmission.isNotEmpty)
                        _CarSpec(
                          icon: LucideIcons.settings,
                          text: car.transmission,
                        ),
                      if (car.fuelType.isNotEmpty)
                        _CarSpec(icon: LucideIcons.fuel, text: car.fuelType),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'DJF ${car.pricePerDay} / ${l10n.t('common.day')}',
                          style: AppTextStyles.labelLarge.copyWith(
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const Icon(
                        LucideIcons.arrowRight,
                        color: AppColors.primary,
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

class _CarImage extends StatelessWidget {
  const _CarImage({required this.car, required this.height});

  final CarRentalCar car;
  final double height;

  @override
  Widget build(BuildContext context) {
    final image = car.imageUrl;
    if (image == null || image.trim().isEmpty) return _placeholder();
    return Image.network(
      image,
      width: double.infinity,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _placeholder(),
    );
  }

  Widget _placeholder() {
    return Container(
      width: double.infinity,
      height: height,
      color: AppColors.primarySurface,
      alignment: Alignment.center,
      child: const Icon(LucideIcons.car, size: 76, color: AppColors.primary),
    );
  }
}

class _CarSpec extends StatelessWidget {
  const _CarSpec({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.grey),
        const SizedBox(width: 5),
        Text(
          text,
          style: AppTextStyles.caption.copyWith(color: AppColors.grey),
        ),
      ],
    );
  }
}
