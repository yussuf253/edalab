import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_assets.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/analytics/analytics_events.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/providers/providers.dart';

/// Root shell: a white bottom navigation bar with a border on top.
///
/// Icons are the shipped nav PNGs, tinted with the tab's foreground colour.
/// The active tab gets the green icon and label; inactive tabs are grey.
class AppShell extends StatelessWidget {
  final Widget child;

  const AppShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final path = GoRouterState.of(context).uri.path;
    final cartCount = context.watch<CartProvider>().itemCount;
    // The cart only holds items from the shopping/food/grocery/pharmacy
    // modules (see cart_hub_screen) — when every one of them is disabled,
    // the tab has nothing to show and disappears from the bar.
    final moduleProvider = context.watch<ModuleProvider>();
    // Same enabled set as the home grid: empty while the module
    // configuration is still unknown (slow connection, timeout), so the tab
    // cannot appear for modules the admin may have switched off.
    final activeModules = moduleProvider.enabledModuleIds;
    final showCartTab = activeModules.any(_cartModuleIds.contains);
    final navItems = [
      _NavItem(
        assetPath: AppAssets.navHome,
        label: l10n.t('home.services'),
        path: '/',
      ),
      _NavItem(
        assetPath: AppAssets.navOrders,
        label: l10n.t('module.orders'),
        path: '/orders',
      ),
      if (showCartTab)
        _NavItem(
          assetPath: AppAssets.navCart,
          label: l10n.t('cart.title'),
          path: '/cart',
        ),
      _NavItem(
        assetPath: AppAssets.navMessages,
        label: l10n.t('messages.title'),
        path: '/messages',
      ),
      _NavItem(
        assetPath: AppAssets.navProfile,
        label: l10n.t('profile.account'),
        path: '/profile',
      ),
    ];
    final currentIndex = _indexOfPath(path, navItems);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: child,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
          decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: List.generate(navItems.length, (index) {
              final item = navItems[index];
              return Expanded(
                child: _NavButton(
                  item: item,
                  isActive: currentIndex == index,
                  cartCount: cartCount,
                  onTap: () {
                    AnalyticsService.instance.track(
                      AnalyticsEvents.navigationTabTapped,
                      properties: {
                        'target_path': item.path,
                        'current_path': path,
                        'is_reselect': currentIndex == index,
                        'cart_count': cartCount,
                      },
                    );
                    context.go(item.path);
                  },
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  /// Highlight index derived from the *actual* tab list, so hiding the cart
  /// tab doesn't shift every highlight after it (messages, profile).
  int _indexOfPath(String path, List<_NavItem> items) {
    if (path == '/' || path.startsWith('/search')) return 0;

    for (var index = 0; index < items.length; index++) {
      final navPath = items[index].path;
      if (path == navPath || path.startsWith('$navPath/')) {
        return index;
      }
    }

    return 0;
  }
}

/// Modules whose items the cart hub can show.
const _cartModuleIds = <String>{'shopping', 'food', 'grocery', 'pharmacy'};

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.isActive,
    required this.cartCount,
    required this.onTap,
  });

  final _NavItem item;
  final bool isActive;
  final int cartCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = isActive ? AppColors.primary : AppColors.mediumGrey;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 24,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Center(
                      child: ColorFiltered(
                        colorFilter: ColorFilter.mode(
                          foreground,
                          BlendMode.srcIn,
                        ),
                        child: Image.asset(
                          item.assetPath,
                          width: 22,
                          height: 22,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    if (item.path == '/cart' && cartCount > 0)
                      Positioned(
                        top: -5,
                        right: 6,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            cartCount > 99 ? '99+' : '$cartCount',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.badge.copyWith(fontSize: 8),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
                style: AppTextStyles.labelMedium.copyWith(
                  color: isActive ? AppColors.primary : AppColors.grey,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 11,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.assetPath,
    required this.label,
    required this.path,
  });

  final String assetPath;
  final String label;
  final String path;
}
