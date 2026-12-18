import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/app_shimmer.dart';
import '../utils/home_service_category_image.dart';
import '../widgets/home_service_category_art.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HomeServiceCategoryScreen extends StatefulWidget {
  final String categorySlug;
  final String? categoryLabel;

  const HomeServiceCategoryScreen({
    super.key,
    required this.categorySlug,
    this.categoryLabel,
  });

  @override
  State<HomeServiceCategoryScreen> createState() =>
      _HomeServiceCategoryScreenState();
}

class _HomeServiceCategoryScreenState extends State<HomeServiceCategoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  HomeServiceCategoryModel? _category;
  List<HomeServiceProviderModel> _providers = const [];
  bool _isLoading = true;

  bool _isHouseHelpSlug(String slug) {
    final value = slug.toLowerCase();
    return value.contains('house-help') ||
        value.contains('house_help') ||
        value.contains('househelp') ||
        (value.contains('house') && value.contains('help')) ||
        value.contains('maid') ||
        value.contains('helper');
  }

  bool _isCleaningSlug(String slug) {
    final value = slug.toLowerCase();
    return value.contains('clean');
  }

  bool _isHouseHelpGroupSlug(String slug) {
    return _isHouseHelpSlug(slug) || _isCleaningSlug(slug);
  }

  bool _isHouseHelpOrCleaningProvider(HomeServiceProviderModel provider) {
    final slug = (provider.categorySlug ?? '').toLowerCase();
    final categoryName = (provider.categoryName ?? '').toLowerCase();
    final title = provider.title.toLowerCase();
    final services = provider.services.join(' ').toLowerCase();
    return _isHouseHelpGroupSlug(slug) ||
        categoryName.contains('house help') ||
        categoryName.contains('maid') ||
        categoryName.contains('clean') ||
        title.contains('house help') ||
        title.contains('maid') ||
        title.contains('clean') ||
        services.contains('house help') ||
        services.contains('maid') ||
        services.contains('clean');
  }

  HomeServiceCategoryModel? _pickHouseHelpCategory(
    List<HomeServiceCategoryModel> categories,
  ) {
    for (final category in categories) {
      if (_isHouseHelpSlug(category.slug)) return category;
    }
    for (final category in categories) {
      if (_isCleaningSlug(category.slug)) return category;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadProviders();
  }

  Future<void> _loadProviders() async {
    try {
      final slug = widget.categorySlug.toLowerCase();
      final isHouseHelpGroup = _isHouseHelpGroupSlug(slug);
      final categoriesResponse = await ApiClient.get(
        '/catalog/home-service-categories',
        forceRefresh: true,
      );
      final endpoint = widget.categorySlug == 'all' || isHouseHelpGroup
          ? '/catalog/home-service-providers'
          : '/catalog/home-service-providers?category=${widget.categorySlug}';
      final response = await ApiClient.get(endpoint, forceRefresh: true);
      final categories = (categoriesResponse as List)
          .map(
            (item) => HomeServiceCategoryModel.fromApi(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
      final items = (response as List)
          .map(
            (item) => HomeServiceProviderModel.fromApi(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
      final providers = isHouseHelpGroup
          ? items.where(_isHouseHelpOrCleaningProvider).toList(growable: false)
          : items;
      if (!mounted) return;
      setState(() {
        _category = widget.categorySlug == 'all'
            ? null
            : isHouseHelpGroup
            ? _pickHouseHelpCategory(categories)
            : categories.cast<HomeServiceCategoryModel?>().firstWhere(
                (item) => item?.slug == widget.categorySlug,
                orElse: () => null,
              );
        _providers = providers;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = _searchController.text.trim().toLowerCase();
    final category = _category;
    final categoryImagePath = category == null
        ? null
        : homeServiceCategoryImage(category.slug, category.name);
    final visibleProviders = _providers.where((provider) {
      if (query.isEmpty) return true;
      return provider.name.toLowerCase().contains(query) ||
          provider.title.toLowerCase().contains(query) ||
          provider.services.any(
            (service) => service.toLowerCase().contains(query),
          );
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.categoryLabel ?? l10n.t('home_category.professionals'),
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
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: AppSearchBar(
                hint: l10n.t('home_category.search_hint'),
                controller: _searchController,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          if (category != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      // Same category artwork as the services grid, on
                      // the plate grey the illustrations ship with.
                      SizedBox(
                        width: 52,
                        height: 52,
                        child: HomeServiceCategoryArt(
                          imagePath: categoryImagePath,
                          borderRadius: BorderRadius.circular(14),
                          fallbackIcon: category.icon,
                          fallbackColor: category.color,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.homeServiceCategoryName(
                                category.slug,
                                category.name,
                              ),
                              style: AppTextStyles.h4,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.homeServiceCategoryDescription(
                                category.slug,
                                category.description,
                              ),
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.grey,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Row(
                children: [
                  Text(
                    l10n.t('home_category.available_professionals'),
                    style: AppTextStyles.h3,
                  ),
                  const Spacer(),
                  Text(
                    l10n.t(
                      'home_category.found_count',
                      params: {'count': visibleProviders.length.toString()},
                    ),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_isLoading)
            const SliverSectionListShimmer(itemCount: 5)
          else
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final provider = visibleProviders[index];
                return GestureDetector(
                  onTap: () =>
                      context.push('/home-services/provider/${provider.id}'),
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: provider.categoryColor.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child:
                              provider.imageUrl != null &&
                                  provider.imageUrl!.trim().isNotEmpty
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.network(
                                    provider.imageUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Icon(
                                      provider.categoryIcon,
                                      color: provider.categoryColor,
                                      size: 30,
                                    ),
                                  ),
                                )
                              : Icon(
                                  provider.categoryIcon,
                                  color: provider.categoryColor,
                                  size: 30,
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      provider.name,
                                      style: AppTextStyles.labelLarge,
                                    ),
                                  ),
                                  if (provider.isVerified)
                                    const Icon(
                                      LucideIcons.verified,
                                      size: 18,
                                      color: AppColors.success,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.homeServiceProviderSubtitle(
                                  categorySlug: provider.categorySlug,
                                  categoryName: provider.categoryName,
                                  fallbackTitle: provider.title,
                                ),
                                style: AppTextStyles.caption,
                              ),
                              if (provider.services.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  provider.services
                                      .take(2)
                                      .map(l10n.homeServiceDynamicLabel)
                                      .join(' • '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.grey,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: provider.bookingModes
                                    .take(2)
                                    .map(
                                      (mode) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primarySurface,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          mode,
                                          style: AppTextStyles.labelSmall
                                              .copyWith(
                                                color: AppColors.homeServices,
                                              ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Icon(
                                    CupertinoIcons.star_fill,
                                    size: 16,
                                    color: AppColors.warning,
                                  ),
                                  const SizedBox(width: 4),
                                  Text('${provider.rating}'),
                                  Text(
                                    ' (${provider.reviewCount})',
                                    style: AppTextStyles.caption,
                                  ),
                                  const Spacer(),
                                  Text(
                                    'DJF ${provider.startingPrice.toInt()}',
                                    style: AppTextStyles.priceSmall.copyWith(
                                      color: provider.categoryColor,
                                    ),
                                  ),
                                  Text(
                                    l10n.t('home_category.start'),
                                    style: AppTextStyles.caption,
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
              }, childCount: visibleProviders.length),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}
