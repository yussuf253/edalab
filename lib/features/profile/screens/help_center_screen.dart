import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  Future<void> _launchWhatsApp(String phoneNumber) async {
    final uri = Uri.parse('https://wa.me/$phoneNumber');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final faqs = [
      _FAQ(l10n.t('help.faq1_q'), l10n.t('help.faq1_a')),
      _FAQ(l10n.t('help.faq2_q'), l10n.t('help.faq2_a')),
      _FAQ(l10n.t('help.faq3_q'), l10n.t('help.faq3_a')),
      _FAQ(l10n.t('help.faq4_q'), l10n.t('help.faq4_a')),
      _FAQ(l10n.t('help.faq5_q'), l10n.t('help.faq5_a')),
      _FAQ(l10n.t('help.faq6_q'), l10n.t('help.faq6_a')),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          l10n.t('help.title'),
          style: AppTextStyles.h3.copyWith(fontSize: 18),
        ),
        leading: IconButton(
          icon: const Icon(LucideIcons.chevronLeft, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.tile,
            foregroundColor: AppColors.dark,
            shape: const CircleBorder(),
          ),
          onPressed: () => context.pop(),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search help
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.search, color: AppColors.mediumGrey),
                  const SizedBox(width: 10),
                  Text(
                    l10n.t('help.search_hint'),
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.mediumGrey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // FAQs
            Text(l10n.t('help.faq'), style: AppTextStyles.h4),
            const SizedBox(height: 12),
            ...faqs.map(
              (f) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  iconColor: AppColors.dark,
                  collapsedIconColor: AppColors.mediumGrey,
                  shape: const RoundedRectangleBorder(
                    side: BorderSide.none,
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                  ),
                  collapsedShape: const RoundedRectangleBorder(
                    side: BorderSide.none,
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                  ),
                  title: Text(f.question, style: AppTextStyles.labelMedium),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        f.answer,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.grey,
                          height: 1.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Contact info
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: AppColors.primarySurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.headset,
                      color: AppColors.primary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(l10n.t('help.still_need_help'), style: AppTextStyles.h4),
                  const SizedBox(height: 4),
                  Text(
                    l10n.t('help.support_available'),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.grey,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => _launchWhatsApp('25377442343'),
                    icon: const Icon(LucideIcons.messageCircle, size: 18),
                    label: Text(l10n.t('help.contact_support')),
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

class _FAQ {
  final String question, answer;
  _FAQ(this.question, this.answer);
}
