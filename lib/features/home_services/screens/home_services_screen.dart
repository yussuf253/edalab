import 'package:flutter/material.dart';

import '../../../core/widgets/module_screen_app_bar.dart';
import 'package:go_router/go_router.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../utils/home_service_category_image.dart';
import '../widgets/home_service_category_art.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HomeServicesScreen extends StatefulWidget {
  const HomeServicesScreen({super.key});

  @override
  State<HomeServicesScreen> createState() => _HomeServicesScreenState();
}

/// Categories shown on the module screen: they ship with the app, so the
/// grid renders on the first frame with no network load or shimmer.
const List<HomeServiceCategoryModel> _defaultCategories = [
  HomeServiceCategoryModel(
    id: 'house-help',
    name: 'House Help',
    slug: 'house-help',
    description: '',
    iconKey: 'house_help',
    colorHex: '#0F9D92',
    providerCount: 0,
  ),
  HomeServiceCategoryModel(
    id: 'cleaning',
    name: 'Cleaning',
    slug: 'cleaning',
    description: '',
    iconKey: 'cleaning',
    colorHex: '#0F9D92',
    providerCount: 0,
  ),
  HomeServiceCategoryModel(
    id: 'plumbing',
    name: 'Plumbing',
    slug: 'plumbing',
    description: '',
    iconKey: 'plumbing',
    colorHex: '#2563EB',
    providerCount: 0,
  ),
  HomeServiceCategoryModel(
    id: 'electrical',
    name: 'Electrical',
    slug: 'electrical',
    description: '',
    iconKey: 'electrical',
    colorHex: '#F59E0B',
    providerCount: 0,
  ),
  HomeServiceCategoryModel(
    id: 'ac-cooling',
    name: 'AC and Cooling',
    slug: 'ac-cooling',
    description: '',
    iconKey: 'ac',
    colorHex: '#0EA5E9',
    providerCount: 0,
  ),
  HomeServiceCategoryModel(
    id: 'beauty-at-home',
    name: 'Beauty at Home',
    slug: 'beauty-at-home',
    description: '',
    iconKey: 'beauty',
    colorHex: '#DB2777',
    providerCount: 0,
  ),
  HomeServiceCategoryModel(
    id: 'handyman',
    name: 'Handyman',
    slug: 'handyman',
    description: '',
    iconKey: 'handyman',
    colorHex: '#0F9D92',
    providerCount: 0,
  ),
  HomeServiceCategoryModel(
    id: 'ecological-cleaning',
    name: 'Ecological Cleaning',
    slug: 'ecological-cleaning',
    description: '',
    iconKey: 'cleaning',
    colorHex: '#16A34A',
    providerCount: 0,
  ),
];

class _HomeServicesScreenState extends State<HomeServicesScreen> {
  static const String _handymanHeaderAsset =
      'assets/images/headers/header_handyman.png';
  final TextEditingController _searchController = TextEditingController();
  final List<HomeServiceCategoryModel> _categories = _defaultCategories;

  bool _isCleaningCategory(HomeServiceCategoryModel category) {
    final slug = category.slug.toLowerCase();
    final name = category.name.toLowerCase();
    return slug.contains('clean') || name.contains('clean');
  }

  bool _isHouseHelpCategory(HomeServiceCategoryModel category) {
    final slug = category.slug.toLowerCase();
    final name = category.name.toLowerCase();
    final description = category.description.toLowerCase();
    final matchesSlug =
        slug.contains('house-help') ||
        slug.contains('house_help') ||
        slug.contains('househelp') ||
        (slug.contains('house') && slug.contains('help')) ||
        slug.contains('maid') ||
        slug.contains('helper');
    final matchesText =
        name.contains('house help') ||
        name.contains('maid') ||
        name.contains('helper') ||
        description.contains('house help') ||
        description.contains('maid');
    return matchesSlug || matchesText;
  }

  bool _isHouseHelpGroupCategory(HomeServiceCategoryModel category) {
    return _isHouseHelpCategory(category) || _isCleaningCategory(category);
  }

  HomeServiceCategoryModel? get _houseHelpCategory {
    for (final category in _categories) {
      if (_isHouseHelpCategory(category)) return category;
    }
    for (final category in _categories) {
      if (_isCleaningCategory(category)) return category;
    }
    return null;
  }

  List<HomeServiceCategoryModel> get _displayCategories {
    final houseHelp = _houseHelpCategory;
    if (houseHelp == null) return _categories;
    return _categories
        .where((category) {
          if (category.id == houseHelp.id) return true;
          if (_isCleaningCategory(category)) return false;
          return true;
        })
        .toList(growable: false);
  }

  void _openHouseHelpCategory(BuildContext context) {
    AnalyticsService.instance.track(
      AnalyticsEvents.filterApplied,
      properties: {
        'module': 'home_services',
        'filter_type': 'category',
        'filter_value': 'house_help',
      },
    );
    context.push('/home-services/book/house-help-zone');
    return;
  }

  void _openCategory(BuildContext context, HomeServiceCategoryModel category) {
    final l10n = context.l10n;
    if (_isHouseHelpGroupCategory(category)) {
      _openHouseHelpCategory(context);
      return;
    }
    AnalyticsService.instance.track(
      AnalyticsEvents.filterApplied,
      properties: {
        'module': 'home_services',
        'filter_type': 'category',
        'filter_value': category.slug,
      },
    );
    context.push(
      '/home-services/category/${category.slug}',
      extra: {
        'label': l10n.homeServiceCategoryName(category.slug, category.name),
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !context.canPop()) {
          context.go('/');
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: ModuleScreenAppBar(
          embedded: ModuleScreenScope.embeddedOf(context),
          title: l10n.t('home_services.title'),
          search: AppSearchBar(
            hint: l10n.t('home_services.search_hint'),
            controller: _searchController,
            readOnly: true,
            onTap: () {
              AnalyticsService.instance.track(
                AnalyticsEvents.entityOpened,
                properties: {
                  'module': 'home_services',
                  'entity_type': 'category_browser',
                  'entity_id': 'all',
                  'source': 'home_services_search_bar',
                },
              );
              context.push('/home-services/category/all');
            },
          ),
        ),
        body: CustomScrollView(
          slivers: [
            // Module hero, matching grocery / pharmacy: 132-high rounded plate
            // with the handyman header artwork right-aligned behind the copy.
            SliverToBoxAdapter(
              child: Padding(
                padding: AppSpacing.moduleHeroPadding,
                child: GestureDetector(
                  onTap: () => _openHouseHelpCategory(context),
                  child: Container(
                    height: 132,
                    clipBehavior: Clip.antiAlias,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.homeServicesBg,
                      image: const DecorationImage(
                        image: AssetImage(_handymanHeaderAsset),
                        fit: BoxFit.cover,
                        alignment: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                l10n.t('home_services.hero_title'),
                                style: AppTextStyles.h4,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.t('home_services.hero_subtitle'),
                                style: AppTextStyles.bodySmall,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 96),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: AppSpacing.moduleSectionHeaderPadding,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.t('home_services.popular_categories'),
                        style: AppTextStyles.h3,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        AnalyticsService.instance.track(
                          AnalyticsEvents.filterApplied,
                          properties: {
                            'module': 'home_services',
                            'filter_type': 'category',
                            'filter_value': 'all',
                            'source': 'popular_categories_see_all',
                          },
                        );
                        context.push('/home-services/category/all');
                      },
                      child: Text(l10n.t('home_services.see_all')),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: LayoutBuilder(
                    builder: (context, constraints) {
                      final cardWidth = (constraints.maxWidth - 24) / 3;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: _displayCategories
                            .map((category) {
                              final imagePath = homeServiceCategoryImage(
                                category.slug,
                                category.name,
                              );
                              return SizedBox(
                                width: cardWidth,
                                child: GestureDetector(
                                  onTap: () => _openCategory(context, category),
                                  child: Container(
                                    clipBehavior: Clip.antiAlias,
                                    decoration: BoxDecoration(
                                      color: homeServiceCategoryPlateColor,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Square picture at full tile width:
                                        // the artwork fills the plate.
                                        // Square picture area; the shared art
                                        // widget clips the artwork's empty left
                                        // and bottom margins so the figure is
                                        // centred and the label sits close.
                                        AspectRatio(
                                          aspectRatio: 1,
                                          child: HomeServiceCategoryArt(
                                            imagePath: imagePath,
                                            fallbackIcon: category.icon,
                                            fallbackColor: category.color,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            6,
                                            0,
                                            6,
                                            8,
                                          ),
                                          child: Text(
                                            l10n.homeServiceCategoryName(
                                              category.slug,
                                              category.name,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: AppTextStyles.labelLarge
                                                .copyWith(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  height: 1.15,
                                                  color: AppColors.dark,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            })
                            .toList(growable: false),
                      );
                    },
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: AppSpacing.shadowSm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.t('home_services.why_people_use'),
                        style: AppTextStyles.h4,
                      ),
                      const SizedBox(height: 14),
                      _TrustRow(
                        icon: LucideIcons.shieldCheck,
                        title: l10n.t('home_services.verified_title'),
                        subtitle: l10n.t('home_services.verified_subtitle'),
                      ),
                      const SizedBox(height: 12),
                      _TrustRow(
                        icon: LucideIcons.clock,
                        title: l10n.t('home_services.scheduling_title'),
                        subtitle: l10n.t('home_services.scheduling_subtitle'),
                      ),
                      const SizedBox(height: 12),
                      _TrustRow(
                        icon: LucideIcons.banknote,
                        title: l10n.t('home_services.pricing_title'),
                        subtitle: l10n.t('home_services.pricing_subtitle'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }
}

class _TrustRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _TrustRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.homeServicesBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.homeServices, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.labelLarge),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.grey,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
