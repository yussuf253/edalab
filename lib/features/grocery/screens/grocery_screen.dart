import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/widgets/module_screen_app_bar.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/models.dart';
import '../../../core/config/zone_scope.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/providers.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/app_shimmer.dart';
import '../../../core/utils/money_format.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class GroceryScreen extends StatefulWidget {
  const GroceryScreen({super.key});

  @override
  State<GroceryScreen> createState() => _GroceryScreenState();
}

class _GroceryScreenState extends State<GroceryScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<GroceryModel> _items = const [];
  List<GroceryCategory> _categories = const [];
  bool _isLoading = true;
  String _searchQuery = '';
  Timer? _searchDebounce;
  String _lastTrackedSearch = '';

  @override
  void initState() {
    super.initState();
    _loadItems();
    // Saved data shows at once; this brings in fresh data when it arrives.
    unawaited(_refreshQuietly());
  }

  Future<void> _refreshQuietly() async {
    try {
      final response = await ApiClient.get(
        '/catalog/products?moduleType=grocery',
        forceRefresh: true,
      );
      final items = (response as List)
          .map(
            (item) =>
                GroceryModel.fromApi(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      List<GroceryCategory>? cats;
      try {
        final catResp = await ApiClient.get(
          ZoneScope.appendZone('/catalog/categories?moduleType=grocery'),
          forceRefresh: true,
        );
        cats = (catResp as List)
            .map(
              (c) => GroceryCategory(
                id: c['id']?.toString() ?? '',
                name: c['name']?.toString() ?? '',
                imageUrl: c['imageUrl']?.toString(),
              ),
            )
            .toList();
      } catch (_) {
        // Keep the categories already shown.
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        if (cats != null) _categories = cats;
        _isLoading = false;
      });
    } catch (_) {
      // Keep the saved data already on screen.
    }
  }

  Future<void> _loadItems() async {
    try {
      final response = await ApiClient.get(
        '/catalog/products?moduleType=grocery',
      );
      final items = (response as List)
          .map(
            (item) =>
                GroceryModel.fromApi(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      // Fetch categories from backend
      try {
        final catResp = await ApiClient.get(
          ZoneScope.appendZone('/catalog/categories?moduleType=grocery'),
        );
        final cats = (catResp as List)
            .map(
              (c) => GroceryCategory(
                id: c['id']?.toString() ?? '',
                name: c['name']?.toString() ?? '',
                imageUrl: c['imageUrl']?.toString(),
              ),
            )
            .toList();
        if (mounted) {
          setState(() => _categories = cats);
        }
      } catch (_) {
        // Keep currently loaded categories on failure
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'grocery',
          'entity_type': 'product',
          'result_count': _items.length,
          'source': 'remote',
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'grocery',
          'entity_type': 'product',
          'result_count': _items.length,
          'source': 'error',
        },
      );
    }
  }

  void _onSearchChanged(String value) {
    setState(() => _searchQuery = value);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), () {
      final normalizedQuery = value.trim().toLowerCase();
      if (normalizedQuery == _lastTrackedSearch) return;
      _lastTrackedSearch = normalizedQuery;
      if (normalizedQuery.isNotEmpty && normalizedQuery.length < 2) return;

      final resultCount = _items.where((item) {
        if (normalizedQuery.isEmpty) return true;
        return item.name.toLowerCase().contains(normalizedQuery) ||
            item.description.toLowerCase().contains(normalizedQuery) ||
            (item.categoryName ?? '').toLowerCase().contains(normalizedQuery);
      }).length;
      AnalyticsService.instance.track(
        AnalyticsEvents.searchPerformed,
        properties: {
          'module': 'grocery',
          'query': normalizedQuery,
          'query_length': normalizedQuery.length,
          'result_count': resultCount,
        },
      );
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cartProvider = context.watch<CartProvider>();
    final cartItemCount = cartProvider.getModuleItemCount('grocery');
    final moduleTotal = cartProvider.getModuleSubtotal('grocery');
    final query = _searchQuery.trim().toLowerCase();
    final filteredItems = _items.where((item) {
      if (query.isEmpty) return true;
      return item.name.toLowerCase().contains(query) ||
          item.description.toLowerCase().contains(query) ||
          (item.categoryName ?? '').toLowerCase().contains(query);
    }).toList();

    final categoryMap = <String, GroceryCategory>{};
    // Prefer server-provided categories when available
    final categories = _categories.isNotEmpty
        ? _categories
        : () {
            for (final item in _items) {
              categoryMap[item.categoryId] ??= GroceryCategory(
                id: item.categoryId,
                name: item.categoryName ?? item.categoryId,
              );
            }
            return categoryMap.values.toList();
          }();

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
          title: l10n.t('grocery.title'),
          search: AppSearchBar(
            hint: l10n.t('grocery.search_hint'),
            controller: _searchController,
            onChanged: _onSearchChanged,
          ),
          actions: [
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(LucideIcons.shoppingBag),
                  onPressed: () {
                    AnalyticsService.instance.track(
                      AnalyticsEvents.viewCartTapped,
                      properties: {
                        'module': 'grocery',
                        'source': 'grocery_screen_appbar',
                        'cart_item_count': cartItemCount,
                      },
                    );
                    context.push('/grocery/cart');
                  },
                ),
                if (cartItemCount > 0)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '$cartItemCount',
                          style: AppTextStyles.badge.copyWith(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: AppSpacing.moduleHeroPadding,
                child: Container(
                  height: 132,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    image: const DecorationImage(
                      image: AssetImage(
                        'assets/images/headers/header_grocery.png',
                      ),
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                  ),
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              l10n.t('grocery.hero_title'),
                              style: AppTextStyles.h4,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.t('grocery.hero_subtitle'),
                              style: AppTextStyles.bodySmall,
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
            SliverToBoxAdapter(
              child: Padding(
                padding: AppSpacing.moduleSectionHeaderPadding,
                child: Text(
                  l10n.t('grocery.categories'),
                  style: AppTextStyles.h4,
                ),
              ),
            ),
            if (_isLoading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: AppShimmer(
                    child: SizedBox(
                      height: 108,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            _GroceryCategoryShimmer(),
                            _GroceryCategoryShimmer(),
                            _GroceryCategoryShimmer(),
                            _GroceryCategoryShimmer(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: SizedBox(
                    height: 108,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: categories
                          .map(
                            (category) => _GroceryCategoryCard(
                              symbol: _groceryCategorySymbol(category.name),
                              imagePath: _groceryCategoryImage(category.name),
                              imageUrl: category.imageUrl,
                              name: category.name,
                              color: _groceryCategoryColor(category.name),
                              onTap: () {
                                AnalyticsService.instance.track(
                                  AnalyticsEvents.filterApplied,
                                  properties: {
                                    'module': 'grocery',
                                    'filter_type': 'category',
                                    'filter_value': category.id,
                                  },
                                );
                                context.push(
                                  '/grocery/category/${category.id}',
                                );
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: AppSpacing.moduleSectionHeaderPadding,
                child: Text(
                  l10n.t('grocery.popular_items'),
                  style: AppTextStyles.h4,
                ),
              ),
            ),
            if (_isLoading)
              const SliverSectionGridShimmer(itemCount: 6)
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final item = filteredItems[index];
                    final itemIcon = _groceryCategoryIcon(
                      item.categoryName ?? item.categoryId,
                    );
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        AnalyticsService.instance.track(
                          AnalyticsEvents.entityOpened,
                          properties: {
                            'module': 'grocery',
                            'entity_type': 'product',
                            'entity_id': item.id,
                            'source': 'grocery_grid',
                          },
                        );
                        context.push('/grocery/product/${item.id}');
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                                child: Container(
                                  width: double.infinity,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: AppColors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child:
                                      item.imageUrl != null &&
                                          item.imageUrl!.trim().isNotEmpty
                                      ? Image.network(
                                          item.imageUrl!,
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          height: double.infinity,
                                          errorBuilder: (_, _, _) => Center(
                                            child: Icon(
                                              itemIcon,
                                              size: 36,
                                              color: AppColors.primary
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: Icon(
                                            itemIcon,
                                            size: 36,
                                            color: AppColors.primary.withValues(
                                              alpha: 0.55,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  9,
                                  10,
                                  8,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: AppTextStyles.labelMedium,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.isOrganic
                                          ? l10n.t('grocery.organic_pick')
                                          : l10n.t('grocery.fresh_daily'),
                                      style: AppTextStyles.caption,
                                    ),
                                    const Spacer(),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'DJF${money(item.price)}',
                                                style: AppTextStyles.priceSmall
                                                    .copyWith(
                                                      color: AppColors.primary,
                                                      fontSize: 13,
                                                    ),
                                              ),
                                              Text(
                                                l10n.t(
                                                  'grocery.per_unit',
                                                  params: {'unit': item.unit},
                                                ),
                                                style: AppTextStyles.caption,
                                              ),
                                            ],
                                          ),
                                        ),
                                        _GroceryAddButton(
                                          onPressed: () {
                                            AnalyticsService.instance.track(
                                              AnalyticsEvents
                                                  .cartAdjustmentInitiated,
                                              properties: {
                                                'module': 'grocery',
                                                'source': 'grocery_grid',
                                                'action': 'add',
                                                'entity_type': 'product',
                                                'entity_id': item.id,
                                              },
                                            );
                                            context
                                                .read<CartProvider>()
                                                .addItem(
                                                  CartItem(
                                                    id: item.id,
                                                    name: item.name,
                                                    price: item.price,
                                                    moduleType: 'grocery',
                                                    brand: item.unit,
                                                    imageUrl: item.imageUrl,
                                                  ),
                                                );
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }, childCount: filteredItems.length),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
        floatingActionButton: cartItemCount > 0
            ? SizedBox(
                width: MediaQuery.of(context).size.width - 40,
                child: FloatingActionButton.extended(
                  onPressed: () {
                    AnalyticsService.instance.track(
                      AnalyticsEvents.viewCartTapped,
                      properties: {
                        'module': 'grocery',
                        'source': 'grocery_screen_fab',
                        'cart_item_count': cartItemCount,
                      },
                    );
                    context.push('/grocery/cart');
                  },
                  backgroundColor: AppColors.grocery,
                  label: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$cartItemCount',
                          style: AppTextStyles.badge,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l10n.t('grocery.view_cart'),
                        style: AppTextStyles.button,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'DJF${money(moduleTotal)}',
                        style: AppTextStyles.button,
                      ),
                    ],
                  ),
                ),
              )
            : null,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      ),
    );
  }
}

String? _groceryCategoryImage(String value) {
  final normalized = value.toLowerCase();
  if (normalized.contains('fruit')) {
    return 'assets/images/grocery/grocery_fruits.png';
  }
  if (normalized.contains('veg') || normalized.contains('salad')) {
    return 'assets/images/grocery/grocery_vegetable.png';
  }
  if (normalized.contains('dairy') ||
      normalized.contains('egg') ||
      normalized.contains('milk')) {
    return 'assets/images/grocery/grocery_dairy.png';
  }
  if (normalized.contains('bakery') || normalized.contains('bread')) {
    return 'assets/images/grocery/grocery_bakery.png';
  }
  if (normalized.contains('biscuit')) {
    return 'assets/images/grocery/grocery_biscuits.png';
  }
  if (normalized.contains('snack')) {
    return 'assets/images/grocery/grocery_snacks.png';
  }
  if (normalized.contains('frozen')) {
    return 'assets/images/grocery/grocery_frozen.png';
  }
  if (normalized.contains('house') || normalized.contains('clean')) {
    return 'assets/images/grocery/grocery_household.png';
  }
  if (normalized.contains('grain') || normalized.contains('rice')) {
    return 'assets/images/grocery/grocery_grains.png';
  }
  if (normalized.contains('personal') || normalized.contains('care')) {
    return 'assets/images/grocery/grocery_personalcare.png';
  }
  return null;
}

IconData _groceryCategoryIcon(String value) {
  final normalized = value.toLowerCase();
  if (normalized.contains('fruit') || normalized.contains('veg')) {
    return LucideIcons.apple;
  }
  if (normalized.contains('dairy') || normalized.contains('egg')) {
    return LucideIcons.egg;
  }
  if (normalized.contains('meat') || normalized.contains('seafood')) {
    return LucideIcons.utensils;
  }
  if (normalized.contains('bakery') || normalized.contains('bread')) {
    return LucideIcons.croissant;
  }
  if (normalized.contains('beverage') || normalized.contains('drink')) {
    return LucideIcons.cupSoda;
  }
  if (normalized.contains('snack')) {
    return LucideIcons.cookie;
  }
  return LucideIcons.shoppingBasket;
}

String _groceryCategorySymbol(String value) {
  final normalized = value.toLowerCase();
  if (normalized.contains('fruit')) return '🍎';
  if (normalized.contains('veg') || normalized.contains('salad')) return '🥬';
  if (normalized.contains('dairy')) return '🥛';
  if (normalized.contains('egg')) return '🥚';
  if (normalized.contains('meat')) return '🥩';
  if (normalized.contains('seafood')) return '🐟';
  if (normalized.contains('bakery') || normalized.contains('bread')) {
    return '🥖';
  }
  if (normalized.contains('beverage') || normalized.contains('drink')) {
    return '🥤';
  }
  if (normalized.contains('snack')) return '🍪';
  return '🧺';
}

Color _groceryCategoryColor(String value) {
  final normalized = value.toLowerCase();
  if (normalized.contains('fruit')) return AppColors.food;
  if (normalized.contains('veg') || normalized.contains('salad')) {
    return AppColors.grocery;
  }
  if (normalized.contains('dairy') || normalized.contains('egg')) {
    return AppColors.secondary;
  }
  if (normalized.contains('meat') || normalized.contains('seafood')) {
    return AppColors.shopping;
  }
  if (normalized.contains('bakery') || normalized.contains('bread')) {
    return AppColors.primary;
  }
  if (normalized.contains('beverage') || normalized.contains('drink')) {
    return AppColors.homeServices;
  }
  if (normalized.contains('snack')) return AppColors.doctor;
  return AppColors.grocery;
}

class _GroceryCategoryShimmer extends StatelessWidget {
  const _GroceryCategoryShimmer();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(right: 14),
      child: Column(
        children: [
          ShimmerBlock(width: 60, height: 60, radius: 18),
          SizedBox(height: 6),
          ShimmerBlock(width: 52, height: 12, radius: 10),
        ],
      ),
    );
  }
}

class _GroceryAddButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _GroceryAddButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Icon(LucideIcons.plus, color: AppColors.white, size: 18),
          ),
        ),
      ),
    );
  }
}

class _GroceryCategoryCard extends StatelessWidget {
  final String symbol;
  final String? imagePath;
  final String? imageUrl;
  final String name;
  final Color color;
  final VoidCallback onTap;

  const _GroceryCategoryCard({
    required this.symbol,
    this.imagePath,
    this.imageUrl,
    required this.name,
    required this.color,
    required this.onTap,
  });

  Widget _fallbackImage() {
    final path = imagePath;
    if (path != null) {
      return Image.asset(
        path,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Center(
          child: Text(symbol, style: const TextStyle(fontSize: 24)),
        ),
      );
    }
    return Center(
      child: Text(symbol, style: const TextStyle(fontSize: 24)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: url != null && url.trim().isNotEmpty
                  ? Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _fallbackImage(),
                    )
                  : _fallbackImage(),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: 68,
              child: Text(
                name,
                style: AppTextStyles.labelSmall.copyWith(color: AppColors.dark),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
