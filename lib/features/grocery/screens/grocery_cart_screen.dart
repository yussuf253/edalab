import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_shimmer.dart';
import '../../../core/providers/providers.dart';
import '../../../core/utils/auth_gate.dart';
import '../../../core/utils/money_format.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class GroceryCartScreen extends StatefulWidget {
  const GroceryCartScreen({super.key});

  @override
  State<GroceryCartScreen> createState() => _GroceryCartScreenState();
}

class _GroceryCartScreenState extends State<GroceryCartScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CartProvider>().refreshFromStorage();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cartProvider = context.watch<CartProvider>();
    if (cartProvider.isHydrating) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(l10n.t('grocery_cart.title')),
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
        body: const ModuleCartShimmer(),
      );
    }

    final items = cartProvider.getModuleItems('grocery');
    final subtotal = cartProvider.getModuleSubtotal('grocery');
    final deliveryFee = items.isEmpty ? 0.0 : 3.99;
    final total = subtotal + deliveryFee;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.t('grocery_cart.title')),
        leading: IconButton(
          icon: const Icon(LucideIcons.chevronLeft, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.tile,
            foregroundColor: AppColors.dark,
            shape: const CircleBorder(),
          ),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () {
                AnalyticsService.instance.track(
                  AnalyticsEvents.cartAdjustmentInitiated,
                  properties: {
                    'module': 'grocery',
                    'source': 'grocery_cart',
                    'action': 'clear_module_cart',
                    'item_count': items.fold<int>(
                      0,
                      (sum, item) => sum + item.quantity,
                    ),
                  },
                );
                cartProvider.clearModuleCart('grocery');
              },
              child: Text(
                l10n.t('cart.clear'),
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.error,
                ),
              ),
            ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    LucideIcons.shoppingBasket,
                    size: 80,
                    color: AppColors.lightGrey,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.t('grocery_cart.empty_title'),
                    style: AppTextStyles.h3.copyWith(color: AppColors.grey),
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    text: l10n.t('grocery_cart.browse'),
                    width: 200,
                    color: AppColors.grocery,
                    onPressed: () {
                      AnalyticsService.instance.track(
                        AnalyticsEvents.entityOpened,
                        properties: {
                          'module': 'grocery',
                          'entity_type': 'catalog',
                          'entity_id': 'grocery_home',
                          'source': 'grocery_cart_empty',
                        },
                      );
                      context.pop();
                    },
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _ItemRow(
                        name: item.name,
                        qty: '${item.quantity} ${item.brand ?? ''}',
                        price: item.price * item.quantity,
                        quantity: item.quantity,
                        onIncrement: () => cartProvider.updateQuantity(
                          item.id,
                          item.quantity + 1,
                        ),
                        onDecrement: () => cartProvider.updateQuantity(
                          item.id,
                          item.quantity - 1,
                        ),
                        onTrackIncrement: () {
                          AnalyticsService.instance.track(
                            AnalyticsEvents.cartAdjustmentInitiated,
                            properties: {
                              'module': 'grocery',
                              'source': 'grocery_cart',
                              'action': 'increment',
                              'entity_type': 'product',
                              'entity_id': item.id,
                            },
                          );
                        },
                        onTrackDecrement: () {
                          AnalyticsService.instance.track(
                            AnalyticsEvents.cartAdjustmentInitiated,
                            properties: {
                              'module': 'grocery',
                              'source': 'grocery_cart',
                              'action': 'decrement',
                              'entity_type': 'product',
                              'entity_id': item.id,
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SumRow(
                          l10n.t('cart.subtotal'),
                          'DJF ${money(subtotal)}',
                        ),
                        _SumRow(
                          l10n.t('cart.delivery'),
                          'DJF ${money(deliveryFee)}',
                        ),
                        const Divider(height: 20),
                        _SumRow(
                          l10n.t('cart.total'),
                          'DJF ${money(total)}',
                          bold: true,
                        ),
                        const SizedBox(height: 16),
                        AppButton(
                          text: l10n.t(
                            'cart.checkout_amount',
                            params: {'amount': money(total)},
                          ),
                          color: AppColors.grocery,
                          onPressed: () async {
                            AnalyticsService.instance.track(
                              AnalyticsEvents.checkoutEntryTapped,
                              properties: {
                                'module': 'grocery',
                                'source': 'grocery_cart',
                                'subtotal': subtotal,
                                'delivery': deliveryFee,
                                'total': total,
                                'item_count': items.fold<int>(
                                  0,
                                  (sum, item) => sum + item.quantity,
                                ),
                              },
                            );
                            final allowed = await requireLoggedIn(
                              context,
                              message: l10n.t('cart.login_required'),
                            );
                            if (!context.mounted || !allowed) return;
                            context.push(
                              '/checkout',
                              extra: {
                                'moduleType': 'grocery',
                                'moduleName': l10n.t('module.grocery'),
                                'source': 'grocery_cart',
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final String name, qty;
  final double price;
  final int quantity;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onTrackIncrement;
  final VoidCallback onTrackDecrement;

  const _ItemRow({
    required this.name,
    required this.qty,
    required this.price,
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
    required this.onTrackIncrement,
    required this.onTrackDecrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(LucideIcons.leaf, color: AppColors.grocery),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTextStyles.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(qty, style: AppTextStyles.caption),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.extraLightGrey,
              borderRadius: BorderRadius.circular(8),
            ),
            margin: const EdgeInsets.only(right: 12),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    onTrackDecrement();
                    onDecrement();
                  },
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: Icon(LucideIcons.minus, size: 16),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('$quantity', style: AppTextStyles.labelMedium),
                ),
                GestureDetector(
                  onTap: () {
                    onTrackIncrement();
                    onIncrement();
                  },
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: Icon(LucideIcons.plus, size: 16),
                  ),
                ),
              ],
            ),
          ),
          Text('DJF ${money(price)}', style: AppTextStyles.labelLarge),
        ],
      ),
    );
  }
}

class _SumRow extends StatelessWidget {
  final String label, value;
  final bool bold;
  const _SumRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: bold
                ? AppTextStyles.labelLarge
                : AppTextStyles.bodyMedium.copyWith(color: AppColors.grey),
          ),
          Text(
            value,
            style: bold
                ? AppTextStyles.priceSmall.copyWith(color: AppColors.grocery)
                : AppTextStyles.labelMedium,
          ),
        ],
      ),
    );
  }
}
