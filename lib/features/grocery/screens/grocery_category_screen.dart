import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/models.dart';
import '../../../core/config/zone_scope.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/providers.dart';
import '../../../core/widgets/app_shimmer.dart';
import '../../../core/utils/money_format.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class GroceryCategoryScreen extends StatelessWidget {
  final String categoryId;
  const GroceryCategoryScreen({super.key, required this.categoryId});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cartProvider = context.watch<CartProvider>();
    final cartItemCount = cartProvider.getModuleItemCount('grocery');
    final moduleTotal = cartProvider.getModuleSubtotal('grocery');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.t('grocery_category.title')),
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
      body: FutureBuilder<List<dynamic>>(
        future: Future.wait([
          ApiClient.get(
            ZoneScope.appendZone(
              '/catalog/products?moduleType=grocery&categoryId=$categoryId',
            ),
          ),
          ApiClient.get(
            ZoneScope.appendZone('/catalog/categories?moduleType=grocery'),
          ),
        ]),
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;

          final productsData = snapshot.hasData ? snapshot.data![0] : null;
          final categoriesData = snapshot.hasData && snapshot.data!.length > 1
              ? snapshot.data![1]
              : null;

          final items = productsData != null
              ? ((productsData as List)
                    .map(
                      (item) => GroceryModel.fromApi(
                        Map<String, dynamic>.from(item as Map),
                      ),
                    )
                    .toList())
              : <GroceryModel>[];

          // Build categories list from server result when available
          final serverCategories = categoriesData != null
              ? (categoriesData as List)
                    .map(
                      (c) => GroceryCategory(
                        id: c['id']?.toString() ?? '',
                        name: c['name']?.toString() ?? '',
                        imageUrl: c['imageUrl']?.toString(),
                      ),
                    )
                    .toList()
              : <GroceryCategory>[];

          final title = items.isNotEmpty
              ? (items.first.categoryName ?? items.first.categoryId)
              : serverCategories
                    .firstWhere(
                      (category) => category.id == categoryId,
                      orElse: () => GroceryCategory(id: '', name: ''),
                    )
                    .name;

          if (loading) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppShimmer(child: ShimmerBlock(width: 140, height: 24)),
                  SizedBox(height: 20),
                  Expanded(
                    child: InlineSectionGridShimmer(
                      itemCount: 6,
                      childAspectRatio: 0.72,
                    ),
                  ),
                ],
              ),
            );
          }

          if (items.isEmpty) {
            return Center(
              child: Text(
                l10n.t('grocery_category.empty'),
                style: AppTextStyles.bodyMedium,
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Text(title, style: AppTextStyles.h3),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(20),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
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
                            'source': 'grocery_category_grid',
                            'category_id': categoryId,
                          },
                        );
                        context.push('/grocery/product/${item.id}');
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(14),
                                  ),
                                ),
                                child:
                                    item.imageUrl != null &&
                                        item.imageUrl!.trim().isNotEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: Image.network(
                                          item.imageUrl!,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, _, _) => Center(
                                            child: Icon(
                                              itemIcon,
                                              size: 36,
                                              color: AppColors.grocery
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Icon(
                                          itemIcon,
                                          size: 36,
                                          color: AppColors.grocery.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: AppTextStyles.labelMedium,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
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
                                                      color: AppColors.grocery,
                                                      fontSize: 13,
                                                    ),
                                              ),
                                              Text(
                                                l10n.t(
                                                  'grocery_category.per_unit',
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
                                                'source':
                                                    'grocery_category_grid',
                                                'action': 'add',
                                                'entity_type': 'product',
                                                'entity_id': item.id,
                                                'category_id': categoryId,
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
                  },
                ),
              ),
            ],
          );
        },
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
                      'source': 'grocery_category_screen',
                      'cart_item_count': cartItemCount,
                      'category_id': categoryId,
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
                      child: Text('$cartItemCount', style: AppTextStyles.badge),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      l10n.t('grocery_category.view_cart'),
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
            color: AppColors.grocery,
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
