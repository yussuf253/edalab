import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/money_format.dart';
import 'medicine_stock_badge.dart';

/// Medicine row used by the pharmacy listing and the pharmacy store page.
///
/// Mirrors the grocery product tile, which is the app's card language: a white
/// surface with one hairline border, a tinted thumbnail plate on the left, the
/// name over a single grey caption, and the price over a compact add button on
/// the right. The surrounding screens only supply the tap and add behaviour, so
/// both pharmacy surfaces stay identical.
class PharmacyMedicineCard extends StatelessWidget {
  const PharmacyMedicineCard({
    super.key,
    required this.medicine,
    required this.onTap,
    required this.onAdd,
    this.margin = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      0,
      AppSpacing.lg,
      AppSpacing.md,
    ),
  });

  final PharmacyModel medicine;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final caption = medicine.category.trim().isNotEmpty
        ? medicine.category.trim()
        : medicine.size.trim();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: margin,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            _MedicineArt(medicine: medicine),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    medicine.name,
                    style: AppTextStyles.labelLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (caption.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      caption,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.grey,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  MedicineStockBadge(medicine: medicine),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'DJF${formatDjf(medicine.price)}',
                  style: AppTextStyles.priceSmall.copyWith(
                    color: AppColors.pharmacy,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                _AddButton(onPressed: onAdd),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tinted plate holding the symptom artwork that ships with the app, or the
/// plain pill glyph when the category has no art of its own.
class _MedicineArt extends StatelessWidget {
  const _MedicineArt({required this.medicine});

  final PharmacyModel medicine;

  @override
  Widget build(BuildContext context) {
    final artwork = _categoryImage(medicine.category);
    return Container(
      width: 64,
      height: 64,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.pharmacyBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: artwork != null
          ? Image.asset(
              artwork,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            )
          : const Center(
              child: Icon(
                LucideIcons.pill,
                color: AppColors.pharmacy,
                size: 26,
              ),
            ),
    );
  }
}

/// The compact add control used across the app's product tiles.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Ink(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.pharmacy,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: const Center(
            child: Icon(LucideIcons.plus, color: AppColors.white, size: 18),
          ),
        ),
      ),
    );
  }
}

/// Symptom art shipped with the app, matched on the medicine category.
String? _categoryImage(String category) {
  final value = category.toLowerCase();
  if (value.contains('cough') || value.contains('cold')) {
    return 'assets/images/medicine/categories/cough.png';
  }
  if (value.contains('head')) {
    return 'assets/images/medicine/categories/headache.png';
  }
  if (value.contains('fever') || value.contains('temperature')) {
    return 'assets/images/medicine/categories/fever.png';
  }
  if (value.contains('skin') || value.contains('derma')) {
    return 'assets/images/medicine/categories/skinCare.png';
  }
  if (value.contains('diabet') || value.contains('sugar')) {
    return 'assets/images/medicine/categories/diabetic.png';
  }
  if (value.contains('digest') ||
      value.contains('stomach') ||
      value.contains('gut')) {
    return 'assets/images/medicine/categories/digestive.png';
  }
  if (value.contains('eye') || value.contains('vision')) {
    return 'assets/images/medicine/categories/eyeCare.png';
  }
  if (value.contains('weak') ||
      value.contains('vitamin') ||
      value.contains('fatigue')) {
    return 'assets/images/medicine/categories/weakness.png';
  }
  if (value.contains('pain') || value.contains('ache')) {
    return 'assets/images/medicine/categories/painReleif.png';
  }
  return null;
}
