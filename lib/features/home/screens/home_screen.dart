import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_shimmer.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/models.dart';
import '../../../core/config/zone_scope.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/providers/providers.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/module_screen_app_bar.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../food/screens/food_screen.dart';
import '../../doctor/screens/doctor_screen.dart';
import '../../shopping/screens/shopping_screen.dart';
import '../../ride/screens/ride_screen.dart';
import '../../parcel/screens/parcel_screen.dart';
import '../../pharmacy/screens/pharmacy_screen.dart';
import '../../hotel/screens/hotel_screen.dart';
import '../../home_services/screens/home_services_screen.dart';
import '../../laundry/screens/laundry_screen.dart';
import '../../grocery/screens/grocery_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<UserLocationProvider>().ensureCurrentLocation(
        requestPermission: true,
      );
      // Warm the catalog caches at startup so the home sections do not start
      // loading only when they scroll into view.
      unawaited(
        ApiClient.get(ZoneScope.appendZone('/catalog/restaurants?limit=3')),
      );
      unawaited(ApiClient.get(ZoneScope.appendZone('/catalog/doctors')));
      unawaited(
        ApiClient.get(ZoneScope.appendZone('/catalog/home-service-providers')),
      );
      if (context.read<ModuleProvider>().isEnabled('shopping')) {
        final aliExpress = context.read<AliExpressProvider?>();
        if (aliExpress != null &&
            aliExpress.feedProducts.isEmpty &&
            !aliExpress.isLoadingFeed) {
          unawaited(aliExpress.loadFeed(refresh: true));
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;
    final locationProvider = context.watch<UserLocationProvider>();
    final moduleProvider = context.watch<ModuleProvider>();
    final enabledModuleIds = moduleProvider.enabledModuleIds;
    final locationTitle = locationProvider.location?.title;
    final locationSubtitle = locationProvider.location?.subtitle;
    final displayName = user != null && user.fullName.trim().isNotEmpty
        ? user.fullName
        : l10n.t('profile.guest');
    final locationDisplay = locationProvider.isLoading
        ? l10n.t('home.detecting_location')
        : (locationSubtitle ??
              locationTitle ??
              l10n.t('ride.current_location'));
    // Special Offers section is disabled for now.
    // final hasEnabledOfferModules =
    //     moduleProvider.isEnabled('grocery') ||
    //     moduleProvider.isEnabled('pharmacy') ||
    //     moduleProvider.isEnabled('ride');
    final offerBannerModules = _offerBannerModuleIds
        .where(moduleProvider.isEnabled)
        .toList();

    // ── Config-unknown guard ────────────────────────────────────────────
    // The enabled set is only trustworthy once a real configuration is known;
    // until then it is empty, never the all-active defaults, so a slow,
    // timed-out or failed `/modules` call cannot light up switched-off modules.
    // A config restored from storage applies before the first frame, so the
    // home renders immediately from that last known set while the sync
    // revalidates. The shimmer is only for a fresh install with no last known
    // set whose first fetch is still in flight.
    final isConfigPending =
        !moduleProvider.hasKnownConfig &&
        (moduleProvider.isLoading || !moduleProvider.hasSyncedOnce);
    if (!moduleProvider.isReady || isConfigPending) {
      return _buildInitialSyncShimmer(
        user: user,
        displayName: displayName,
        locationDisplay: locationDisplay,
        enabledModuleIds: enabledModuleIds,
        moduleProvider: moduleProvider,
      );
    }
    // ──────────────────────────────────────────────────────────────────────

    // ── Single-module fast-path ──────────────────────────────────────────────
    // When exactly one module is active, render its screen directly so the
    // user lands straight into the service without an extra tap.
    // The home AppBar is preserved; [ModuleScreenScope] tells the hosted
    // module screen to drop its own title/back header, so the screen name and
    // back button no longer repeat underneath the home bar.
    if (enabledModuleIds.length == 1) {
      Widget? moduleScreen;
      switch (enabledModuleIds.first) {
        case 'food':
          moduleScreen = const FoodScreen();
        case 'doctor':
          moduleScreen = const DoctorScreen();
        case 'shopping':
          moduleScreen = const ShoppingScreen();
        case 'ride':
          moduleScreen = const RideScreen();
        case 'parcel':
          moduleScreen = const ParcelScreen();
        case 'pharmacy':
          moduleScreen = const PharmacyScreen();
        case 'hotel':
          moduleScreen = const HotelScreen();
        case 'home-services':
          moduleScreen = const HomeServicesScreen();
        case 'laundry':
          moduleScreen = const LaundryScreen();
        case 'grocery':
          moduleScreen = const GroceryScreen();
      }
      if (moduleScreen != null) {
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: _buildHomeAppBar(context, user, displayName, locationDisplay),
          body: ModuleScreenScope(embedded: true, child: moduleScreen),
        );
      }
    }
    // ────────────────────────────────────────────────────────────────────────

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // Header: greeting, subtitle and avatar, like the mockup.
            SliverToBoxAdapter(
              child: Container(
                color: AppColors.background,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Hi, $displayName!',
                            style: AppTextStyles.h3.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'What service do you need today?',
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 12.5,
                              color: AppColors.grey,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _HomeAvatar(user: user, size: 46),
                  ],
                ),
              ),
            ),

            // Services Grid — light rounded module tiles, right under the header.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 18, 0, 0),
                child: _ServicesGrid(enabledModules: enabledModuleIds),
              ),
            ),

            // Quick actions strip under the module tiles.
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(0, 16, 0, 0),
                child: _HomeQuickActions(),
              ),
            ),

            // Top Offers — swipeable module banners, one per enabled module.
            if (offerBannerModules.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(title: l10n.t('home.top_offers')),
                      const SizedBox(height: 12),
                      _TopOffersCarousel(moduleIds: offerBannerModules),
                    ],
                  ),
                ),
              ),

            // Special Offers — disabled for now.
            // if (hasEnabledOfferModules)
            //   SliverToBoxAdapter(
            //     child: Padding(
            //       padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
            //       child: Column(
            //         children: [
            //           SectionHeader(
            //             title: l10n.t('home.special_offers'),
            //             actionText: l10n.t('common.see_all'),
            //             onAction: () => context.push('/promotions'),
            //           ),
            //           const SizedBox(height: 12),
            //           _SpecialOffers(enabledModules: enabledModuleIds),
            //         ],
            //       ),
            //     ),
            //   ),

            // Top Professionals (home services)
            if (moduleProvider.isEnabled('home-services'))
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
                  child: Column(
                    children: [
                      SectionHeader(
                        title: l10n.t('home.top_professionals'),
                        actionText: l10n.t('common.see_all'),
                        onAction: () => context.push('/home-services'),
                      ),
                      const SizedBox(height: 12),
                      _TopProfessionals(),
                    ],
                  ),
                ),
              ),

            // Popular Restaurants
            if (moduleProvider.isEnabled('food'))
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
                  child: Column(
                    children: [
                      SectionHeader(
                        title: l10n.t('home.popular_restaurants'),
                        actionText: l10n.t('common.see_all'),
                        onAction: () => context.push('/food'),
                      ),
                      const SizedBox(height: 12),
                      _PopularRestaurants(),
                    ],
                  ),
                ),
              ),

            // Top Doctors
            if (moduleProvider.isEnabled('doctor'))
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
                  child: Column(
                    children: [
                      SectionHeader(
                        title: l10n.t('home.top_doctors'),
                        actionText: l10n.t('common.see_all'),
                        onAction: () => context.push('/doctor'),
                      ),
                      const SizedBox(height: 12),
                      _TopDoctors(),
                    ],
                  ),
                ),
              ),

            // Trending Products
            if (moduleProvider.isEnabled('shopping'))
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 24, 0, 24),
                  child: Column(
                    children: [
                      SectionHeader(
                        title: l10n.t('home.trending_products'),
                        actionText: l10n.t('common.see_all'),
                        onAction: () => context.push('/shopping'),
                      ),
                      const SizedBox(height: 12),
                      _TrendingProducts(),
                    ],
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        ),
      ),
    );
  }

  /// Skeleton shown from the first frame until the initial module sync of
  /// this run settles.
  ///
  /// It mirrors the loaded layout section by section — same SafeArea +
  /// CustomScrollView, same paddings, same section order, sizes and
  /// visibility predicates — so nothing on screen moves when the real
  /// content replaces it.
  Widget _buildInitialSyncShimmer({
    required dynamic user,
    required String displayName,
    required String locationDisplay,
    required Set<String> enabledModuleIds,
    // required bool hasEnabledOfferModules,
    required ModuleProvider moduleProvider,
  }) {
    // Single-module runs keep the home AppBar and drop straight into that
    // module's own screen, so mirror that shell instead of the hub.
    if (enabledModuleIds.length == 1) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildHomeAppBar(context, user, displayName, locationDisplay),
        body: ModuleFeedShimmer(
          accentColor: AppColors.primary,
          showSearch: true,
          showBanner: true,
          showRoundCategories: true,
        ),
      );
    }

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    // The SectionHeader row is a single h4 line — scaled like real Text is.
    final sectionHeaderHeight = 16 * 1.4 * textScale;
    // While the configuration is unknown the skeleton cannot know which
    // sections survive gating, so it mirrors the full layout it always had;
    // nothing jumps when the real, gated content replaces it.
    final configKnown = moduleProvider.hasKnownConfig;
    final serviceCount = configKnown
        ? _serviceModuleKeys
              .where((moduleId) => enabledModuleIds.contains(moduleId))
              .length
        : _serviceModuleKeys.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: AppShimmer(
          child: CustomScrollView(
            slivers: [
              // Header block — greeting · subtitle · avatar.
              SliverToBoxAdapter(
                child: Container(
                  color: AppColors.background,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: const Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBlock(width: 150, height: 17, radius: 7),
                            SizedBox(height: 7),
                            ShimmerBlock(width: 190, height: 11, radius: 6),
                          ],
                        ),
                      ),
                      SizedBox(width: 12),
                      ShimmerCircle(size: 46),
                    ],
                  ),
                ),
              ),

              // Services grid.
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 18, 0, 0),
                  child: _ServicesGridShimmer(count: serviceCount),
                ),
              ),

              // Quick actions strip.
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: ShimmerBlock(
                    width: double.infinity,
                    height: 58,
                    radius: 12,
                  ),
                ),
              ),

              // Top Offers — heading plus the 140 tall mint banner.
              if (!configKnown ||
                  enabledModuleIds.contains('grocery') ||
                  enabledModuleIds.contains('food') ||
                  enabledModuleIds.contains('pharmacy'))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _shimmerSectionHeader(
                          titleWidth: 96,
                          height: sectionHeaderHeight,
                        ),
                        const SizedBox(height: 12),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: ShimmerBlock(
                            width: double.infinity,
                            height: 124,
                            radius: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Special offers (grocery / pharmacy / ride) — disabled.
              // if (!configKnown || hasEnabledOfferModules)
              //   SliverToBoxAdapter(
              //     child: Padding(
              //       padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
              //       child: Column(
              //         children: [
              //           _shimmerSectionHeader(
              //             titleWidth: 130,
              //             height: sectionHeaderHeight,
              //           ),
              //           const SizedBox(height: 12),
              //           _shimmerCardRow(height: 92, cardWidth: 280),
              //         ],
              //       ),
              //     ),
              //   ),

              // Top professionals (home services).
              if (!configKnown || moduleProvider.isEnabled('home-services'))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
                    child: Column(
                      children: [
                        _shimmerSectionHeader(
                          titleWidth: 160,
                          height: sectionHeaderHeight,
                        ),
                        const SizedBox(height: 12),
                        _shimmerCardRow(height: 88, cardWidth: 256),
                      ],
                    ),
                  ),
                ),

              // Popular restaurants (food).
              if (!configKnown || moduleProvider.isEnabled('food'))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
                    child: Column(
                      children: [
                        _shimmerSectionHeader(
                          titleWidth: 150,
                          height: sectionHeaderHeight,
                        ),
                        const SizedBox(height: 12),
                        _shimmerCardRow(height: 190, cardWidth: 184),
                      ],
                    ),
                  ),
                ),

              // Top doctors.
              if (!configKnown || moduleProvider.isEnabled('doctor'))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
                    child: Column(
                      children: [
                        _shimmerSectionHeader(
                          titleWidth: 130,
                          height: sectionHeaderHeight,
                        ),
                        const SizedBox(height: 12),
                        _shimmerCardRow(height: 88, cardWidth: 256),
                      ],
                    ),
                  ),
                ),

              // Trending products (shopping).
              if (!configKnown || moduleProvider.isEnabled('shopping'))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 24, 0, 24),
                    child: Column(
                      children: [
                        _shimmerSectionHeader(
                          titleWidth: 160,
                          height: sectionHeaderHeight,
                        ),
                        const SizedBox(height: 12),
                        _shimmerCardRow(height: 232, cardWidth: 168),
                      ],
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 20)),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the home-style AppBar used both in the normal hub and in
  /// single-module mode. Matches the greeting row in the regular ScrollView.
  PreferredSizeWidget _buildHomeAppBar(
    BuildContext context,
    dynamic user,
    String displayName,
    String locationDisplay,
  ) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 72,
      backgroundColor: AppColors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      titleSpacing: 20,
      shape: const Border(bottom: BorderSide(color: AppColors.border)),
      title: Row(
        children: [
          _HomeAvatar(user: user, size: 42),
          const SizedBox(width: 12),
          // Greeting
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    locationDisplay,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.grey,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  displayName,
                  style: AppTextStyles.h4.copyWith(
                    fontSize: 16.5,
                    letterSpacing: -0.3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // Notification bell
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: NotificationBell(
              size: 40,
              backgroundColor: AppColors.white,
              iconColor: AppColors.dark,
            ),
          ),
        ],
      ),
    );
  }
}

/// Top Offers banner: soft mint card with a module badge, a short headline,
/// an "Order Now" link and the module artwork on the right side.
/// Swipeable Top Offers banners. Each card is narrower than the screen so the
/// next module peeks in from the right.
class _TopOffersCarousel extends StatefulWidget {
  const _TopOffersCarousel({required this.moduleIds});

  final List<String> moduleIds;

  @override
  State<_TopOffersCarousel> createState() => _TopOffersCarouselState();
}

class _TopOffersCarouselState extends State<_TopOffersCarousel> {
  int _activeIndex = 0;

  @override
  Widget build(BuildContext context) {
    final count = widget.moduleIds.length;
    return Column(
      children: [
        SizedBox(
          height: 124,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = (constraints.maxWidth * 0.82).clamp(
                220.0,
                340.0,
              );
              final step = cardWidth + 12;
              return NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is ScrollUpdateNotification ||
                      notification is ScrollEndNotification) {
                    final index = (notification.metrics.pixels / step)
                        .round()
                        .clamp(0, count - 1);
                    if (index != _activeIndex) {
                      setState(() => _activeIndex = index);
                    }
                  }
                  return false;
                },
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: count,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) => SizedBox(
                    width: cardWidth,
                    child: _TopOffersBanner(moduleId: widget.moduleIds[index]),
                  ),
                ),
              );
            },
          ),
        ),
        if (count > 1) ...[
          const SizedBox(height: 10),
          _HomeOfferDots(count: count, activeIndex: _activeIndex),
        ],
      ],
    );
  }
}

class _TopOffersBanner extends StatelessWidget {
  const _TopOffersBanner({required this.moduleId});

  final String moduleId;

  String get _l10nKey => moduleId.replaceAll('-', '_');

  String get _route {
    switch (moduleId) {
      case 'food':
        return '/food';
      case 'pharmacy':
        return '/pharmacy';
      case 'ride':
        return '/ride';
      case 'parcel':
        return '/parcel';
      case 'doctor':
        return '/doctor';
      case 'home-services':
        return '/home-services';
      case 'hotel':
        return '/hotel';
      case 'laundry':
        return '/laundry';
      case 'shopping':
        return '/shopping';
      case 'grocery':
      default:
        return '/grocery';
    }
  }

  String? get _asset {
    switch (moduleId) {
      case 'food':
        return 'assets/images/headers/header_food.png';
      case 'pharmacy':
        return 'assets/images/headers/header_medicine.png';
      case 'ride':
        return 'assets/images/headers/header_cab.png';
      case 'parcel':
        return 'assets/images/headers/header_package.png';
      case 'doctor':
        return 'assets/images/headers/header_painreleaf.png';
      case 'home-services':
        return 'assets/images/headers/header_handyman.png';
      case 'shopping':
        return 'assets/images/headers/header_ecommerce.png';
      case 'grocery':
        return 'assets/images/headers/header_grocery.png';
      case 'hotel':
      case 'laundry':
      default:
        return null;
    }
  }

  IconData get _icon {
    switch (moduleId) {
      case 'food':
        return LucideIcons.utensilsCrossed;
      case 'pharmacy':
        return LucideIcons.pill;
      case 'ride':
        return LucideIcons.car;
      case 'parcel':
        return LucideIcons.package;
      case 'doctor':
        return LucideIcons.stethoscope;
      case 'home-services':
        return LucideIcons.wrench;
      case 'hotel':
        return LucideIcons.hotel;
      case 'laundry':
        return LucideIcons.washingMachine;
      case 'shopping':
        return LucideIcons.shoppingBag;
      case 'grocery':
      default:
        return LucideIcons.shoppingBasket;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push(_route),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.primarySurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_asset != null)
              Image.asset(
                _asset!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    flex: _asset != null ? 62 : 100,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_icon, color: AppColors.white, size: 12),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  l10n.t('home.offer_badge_$_l10nKey'),
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: Text(
                            l10n.t('home.offer_title_$_l10nKey'),
                            style: AppTextStyles.h4.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -0.4,
                            ),
                            maxLines: 3,
                            softWrap: true,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.t('laundry.order_now'),
                              style: AppTextStyles.labelMedium.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              LucideIcons.arrowRight,
                              color: AppColors.primary,
                              size: 15,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_asset == null)
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: AppColors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _icon,
                        color: AppColors.primary,
                        size: 32,
                      ),
                    )
                  else
                    const Spacer(flex: 38),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServicesGrid extends StatelessWidget {
  const _ServicesGrid({required this.enabledModules});

  final Set<String> enabledModules;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final serviceGridAspectRatio = _servicesGridAspectRatio(context);
    final services = [
      _ServiceItem(
        key: 'food',
        assetPath: 'assets/icons/3d/food.png',
        title: l10n.t('home.food'),
        color: AppColors.food,
        bgColor: AppColors.primarySurface,
        route: '/food',
      ),
      _ServiceItem(
        key: 'shopping',
        assetPath: 'assets/icons/3d/shopping.png',
        title: l10n.t('home.shopping'),
        color: AppColors.shopping,
        bgColor: AppColors.primarySurface,
        route: '/shopping',
      ),
      _ServiceItem(
        key: 'doctor',
        assetPath: 'assets/icons/3d/doctor.png',
        title: l10n.t('home.doctor'),
        color: AppColors.doctor,
        bgColor: AppColors.primarySurface,
        route: '/doctor',
      ),
      _ServiceItem(
        key: 'hotel',
        assetPath: 'assets/icons/3d/hotel.png',
        title: l10n.t('home.hotel'),
        color: AppColors.hotel,
        bgColor: AppColors.primarySurface,
        route: '/hotel',
      ),
      _ServiceItem(
        key: 'ride',
        assetPath: 'assets/icons/3d/ride.png',
        title: l10n.t('home.ride'),
        color: AppColors.ride,
        bgColor: AppColors.primarySurface,
        route: '/ride',
      ),
      _ServiceItem(
        key: 'parcel',
        assetPath: 'assets/icons/3d/parcel.png',
        title: l10n.t('home.parcel'),
        color: AppColors.shopping,
        bgColor: AppColors.primarySurface,
        route: '/parcel',
      ),
      _ServiceItem(
        key: 'pharmacy',
        assetPath: 'assets/icons/3d/pharmacy.png',
        title: l10n.t('home.pharmacy'),
        color: AppColors.pharmacy,
        bgColor: AppColors.primarySurface,
        route: '/pharmacy',
      ),
      _ServiceItem(
        key: 'home-services',
        assetPath: 'assets/icons/3d/home_services.png',
        title: l10n.t('home.home_services'),
        color: AppColors.homeServices,
        bgColor: AppColors.primarySurface,
        route: '/home-services',
      ),
      _ServiceItem(
        key: 'laundry',
        assetPath: 'assets/icons/3d/laundry.png',
        title: l10n.t('home.laundry'),
        color: AppColors.laundry,
        bgColor: AppColors.primarySurface,
        route: '/laundry',
      ),
      _ServiceItem(
        key: 'grocery',
        assetPath: 'assets/icons/3d/grocery.png',
        title: l10n.t('home.grocery'),
        color: AppColors.grocery,
        bgColor: AppColors.primarySurface,
        route: '/grocery',
      ),
    ].where((service) => enabledModules.contains(service.key)).toList();

    // Follow the module order from the server (sortOrder), not the static
    // order above.
    final order = enabledModules.toList().asMap();
    final orderIndex = <String, int>{
      for (final entry in order.entries) entry.value: entry.key,
    };
    services.sort(
      (left, right) => (orderIndex[left.key] ?? 9999).compareTo(
        orderIndex[right.key] ?? 9999,
      ),
    );

    if (services.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Center(
          child: Text(context.l10n.t('home.no_services_available')),
        ),
      );
    }

    // ── 2 modules: two wide cards, side by side ─────────────────────────────
    if (services.length == 2) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _WideServiceCard(service: services[0])),
              const SizedBox(width: 10),
              Expanded(child: _WideServiceCard(service: services[1])),
            ],
          ),
        ),
      );
    }

    // ── 3 modules: two tiles + one wide card filling the remaining space ─────
    if (services.length == 3) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          height: 100,
          child: Row(
            children: [
              Expanded(child: _ServiceTile(service: services[0])),
              const SizedBox(width: 10),
              Expanded(child: _ServiceTile(service: services[1])),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: _WideServiceCard(service: services[2])),
            ],
          ),
        ),
      );
    }

    // ── 4+ modules: 4-column icon-tile grid ──────────────────────────────────
    // Eight or fewer modules: show them all, no More tile. More than eight:
    // show the first seven and a More tile in the 8th slot that opens a bottom
    // sheet with the remaining modules grouped by service type.
    final hasMore = services.length > 8;
    final visibleServices = hasMore ? services.sublist(0, 7) : services;
    final hiddenServices = hasMore
        ? services.sublist(7)
        : const <_ServiceItem>[];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 16,
          crossAxisSpacing: 10,
          childAspectRatio: serviceGridAspectRatio,
        ),
        itemCount: visibleServices.length + (hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == visibleServices.length) {
            return _MoreTile(
              onTap: () => _showMoreModules(context, hiddenServices),
            );
          }
          return _ServiceTile(service: visibleServices[index]);
        },
      ),
    );
  }
}

/// Opens the bottom sheet that lists the modules hidden behind the More tile.
void _showMoreModules(
  BuildContext context,
  List<_ServiceItem> hiddenServices,
) {
  final l10n = context.l10n;
  const groupDefs = <(String, List<String>)>[
    ('home.more_group_go', ['ride', 'parcel']),
    ('home.more_group_get', ['food', 'grocery', 'shopping', 'pharmacy']),
    ('home.more_group_stay', ['hotel']),
    ('home.more_group_extra', ['doctor', 'home-services', 'laundry']),
  ];
  final groups = <_MoreGroup>[];
  for (final (titleKey, keys) in groupDefs) {
    final items = hiddenServices
        .where((service) => keys.contains(service.key))
        .toList();
    if (items.isNotEmpty) {
      groups.add(_MoreGroup(title: l10n.t(titleKey), services: items));
    }
  }

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) => Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              for (var i = 0; i < groups.length; i++) ...[
                if (i > 0) const SizedBox(height: 22),
                Text(
                  groups[i].title,
                  style: AppTextStyles.labelLarge.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 10,
                    childAspectRatio: _servicesGridAspectRatio(sheetContext),
                  ),
                  itemCount: groups[i].services.length,
                  itemBuilder: (tileContext, index) {
                    final service = groups[i].services[index];
                    return _ServiceTile(
                      service: service,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push(service.route);
                      },
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class _MoreGroup {
  const _MoreGroup({required this.title, required this.services});

  final String title;
  final List<_ServiceItem> services;
}

/// More tile: same shape as a module tile, opens the rest of the modules.
class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.primarySurface,
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Center(
                child: Image.asset(
                  'assets/icons/3d/more.png',
                  width: 46,
                  height: 46,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              context.l10n.t('home.more'),
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.dark,
                fontWeight: FontWeight.w700,
                fontSize: 10.5,
                height: 1.15,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Module ids shown as swipeable Top Offers banners, in priority order.
const _offerBannerModuleIds = <String>[
  'grocery',
  'food',
  'pharmacy',
  'ride',
  'doctor',
  'home-services',
  'hotel',
  'laundry',
  'shopping',
  'parcel',
];

/// Module ids the home services grid knows how to render — keeps the
/// skeleton's tile count in step with the loaded grid.
const _serviceModuleKeys = <String>{
  'food',
  'shopping',
  'doctor',
  'hotel',
  'ride',
  'parcel',
  'pharmacy',
  'home-services',
  'laundry',
  'grocery',
};

/// Aspect ratio of the 4-column services grid, shared by the loaded grid and
/// its skeleton so both lay out identically.
double _servicesGridAspectRatio(BuildContext context) {
  final textScale = MediaQuery.textScalerOf(
    context,
  ).scale(1.0).clamp(1.0, 1.35);
  final ratio =
      0.80 -
      (context.l10n.languageCode == 'en' ? 0.0 : 0.05) -
      ((textScale - 1.0) * 0.12);
  return ratio.clamp(0.72, 0.84).toDouble();
}

/// Section-title placeholder with the same line box as [SectionHeader]
/// (h4: 16px × 1.4, scaled by the system text scale).
Widget _shimmerSectionHeader({
  required double titleWidth,
  required double height,
  bool showAction = false,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: SizedBox(
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          ShimmerBlock(width: titleWidth, height: 16),
          if (showAction) const ShimmerBlock(width: 62, height: 12, radius: 6),
        ],
      ),
    ),
  );
}

/// Horizontal card rail with the same geometry as the loaded sections
/// (20px side padding, 14px gap between cards).
Widget _shimmerCardRow({
  required double height,
  required double cardWidth,
  double radius = 16,
  int cards = 2,
}) {
  return SizedBox(
    height: height,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            for (var i = 0; i < cards; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              ShimmerBlock(width: cardWidth, height: height, radius: radius),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Services grid skeleton: reproduces the loaded grid's geometry
/// (40px icon tile + label line, 4 columns) with the same dimensions.
class _ServicesGridShimmer extends StatelessWidget {
  const _ServicesGridShimmer({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Center(child: ShimmerBlock(width: 180, height: 14, radius: 7)),
      );
    }

    // Two wide cards, matching the loaded 2-module row.
    if (count == 2) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Expanded(
              child: ShimmerBlock(
                width: double.infinity,
                height: 76,
                radius: 18,
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: ShimmerBlock(
                width: double.infinity,
                height: 76,
                radius: 18,
              ),
            ),
          ],
        ),
      );
    }

    // Two tiles plus a wide card, matching the loaded 3-module row.
    if (count == 3) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          height: 100,
          child: Row(
            children: [
              Expanded(child: _GridServiceTileShimmer()),
              SizedBox(width: 10),
              Expanded(child: _GridServiceTileShimmer()),
              SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ShimmerBlock(
                  width: double.infinity,
                  height: 100,
                  radius: 18,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Always the same 4-column grid the loaded view uses.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 16,
          crossAxisSpacing: 10,
          childAspectRatio: _servicesGridAspectRatio(context),
        ),
        itemCount: count > 7 ? 8 : count,
        itemBuilder: (context, index) => const _GridServiceTileShimmer(),
      ),
    );
  }
}

/// One grid cell: a single rounded block the size of the loaded tile.
class _GridServiceTileShimmer extends StatelessWidget {
  const _GridServiceTileShimmer();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : constraints.maxWidth / 0.82;
        return ShimmerBlock(
          width: constraints.maxWidth,
          height: height,
          radius: 18,
        );
      },
    );
  }
}

/// One module slot: a light rounded tile with the module icon centred above
/// its label, like the reference home screen.
///
/// Used by the 4-column grid and by the narrow columns of the 3-module row, so
/// every layout draws the same tile at the same proportions.
class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.service, this.onTap});

  final _ServiceItem service;
  final VoidCallback? onTap;

  static const double _radius = 16;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap ?? () => context.push(service.route),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.primarySurface,
          borderRadius: BorderRadius.circular(_radius),
        ),
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Center(
                child: Image.asset(
                  service.assetPath,
                  width: 46,
                  height: 46,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    LucideIcons.layoutGrid,
                    color: service.color,
                    size: 24,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              service.title,
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.dark,
                fontWeight: FontWeight.w700,
                fontSize: 10.5,
                height: 1.15,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Module artwork: the shipped category image when there is one, otherwise the
/// module icon on a hairline tile. Shared by every services-grid layout.
class _ServiceImage extends StatelessWidget {
  const _ServiceImage({
    required this.service,
    required this.size,
    this.radius = 18,
  });

  final _ServiceItem service;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: service.bgColor,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 0.16),
        child: Image.asset(
          service.assetPath,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => Icon(
            LucideIcons.layoutGrid,
            color: service.color,
            size: size * 0.4,
          ),
        ),
      ),
    );
  }
}

/// Horizontal module card: artwork on the leading edge, name beside it.
///
/// Fills the width it is given, which is how the 2-module row lands two full
/// width cards and the 3-module row gives the third one the remaining slot.
class _WideServiceCard extends StatelessWidget {
  const _WideServiceCard({required this.service});

  final _ServiceItem service;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push(service.route),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            _ServiceImage(service: service, size: 52, radius: 14),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                service.title,
                style: AppTextStyles.labelLarge.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceItem {
  final String key;
  final String assetPath;
  final String title;
  final Color color;
  final Color bgColor;
  final String route;

  const _ServiceItem({
    required this.key,
    required this.assetPath,
    required this.title,
    required this.color,
    required this.bgColor,
    required this.route,
  });
}

/* Special Offers section — disabled for now.
class _SpecialOffers extends StatelessWidget {
  const _SpecialOffers({required this.enabledModules});

  final Set<String> enabledModules;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final offers = [
      _OfferData(
        l10n.t('home.offer.grocery_discount'),
        l10n.t('home.offer.grocery_title'),
        l10n.t('home.offer.grocery_subtitle'),
        'assets/icons/3d/grocery.png',
        moduleId: 'grocery',
      ),
      _OfferData(
        l10n.t('home.offer.pharmacy_discount'),
        l10n.t('home.offer.pharmacy_title'),
        l10n.t('home.offer.pharmacy_subtitle'),
        'assets/icons/3d/pharmacy.png',
        moduleId: 'pharmacy',
      ),
      _OfferData(
        l10n.t('home.offer.ride_discount'),
        l10n.t('home.offer.ride_title'),
        l10n.t('home.offer.ride_subtitle'),
        'assets/icons/3d/ride.png',
        moduleId: 'ride',
      ),
    ].where((offer) => enabledModules.contains(offer.moduleId)).toList();

    if (offers.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: offers.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final offer = offers[index];
          return Container(
            width: 280,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primarySurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Image.asset(offer.assetPath, fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        offer.title,
                        style: AppTextStyles.labelLarge.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        offer.subtitle,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.grey,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySurface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          offer.discount,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 30,
                  height: 30,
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
          );
        },
      ),
    );
  }
}

class _OfferData {
  final String moduleId;
  final String discount;
  final String title;
  final String subtitle;
  final String assetPath;

  _OfferData(
    this.discount,
    this.title,
    this.subtitle,
    this.assetPath, {
    required this.moduleId,
  });
}
*/

/// Skeleton rail shown while a home section fetches its cards.
class _HomeRailShimmer extends StatelessWidget {
  const _HomeRailShimmer({
    required this.height,
    required this.cardWidth,
    this.gap = 12,
  });

  final double height;
  final double cardWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: AppShimmer(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: 3,
          separatorBuilder: (context, index) => SizedBox(width: gap),
          itemBuilder: (context, index) =>
              ShimmerBlock(width: cardWidth, height: height, radius: 16),
        ),
      ),
    );
  }
}

/// Restaurant cards for the home feed: the same card language as the food
/// list (image, name, rating, cuisine, delivery meta and a strip of dishes),
/// with the category colour accents dropped so the row stays neutral.
class _PopularRestaurants extends StatefulWidget {
  const _PopularRestaurants();

  @override
  State<_PopularRestaurants> createState() => _PopularRestaurantsState();
}

class _PopularRestaurantsState extends State<_PopularRestaurants> {
  String? _endpoint;
  Future<dynamic>? _future;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final endpoint = ZoneScope.appendZone('/catalog/restaurants?limit=3');
    if (endpoint != _endpoint) {
      _endpoint = endpoint;
      _future = ApiClient.get(endpoint);
    }
    return FutureBuilder<dynamic>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData && !snapshot.hasError) {
          return const _HomeRailShimmer(height: 212, cardWidth: 284, gap: 14);
        }
        final restaurants = snapshot.hasData
            ? ((snapshot.data as List)
                  .map(
                    (entry) => RestaurantModel.fromApi(
                      Map<String, dynamic>.from(entry as Map),
                    ),
                  )
                  .take(3)
                  .toList())
            : const <RestaurantModel>[];

        return SizedBox(
          height: 212,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: restaurants.length,
            separatorBuilder: (context, index) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final restaurant = restaurants[index];
              return SizedBox(
                width: 284,
                child: _PopularRestaurantCard(
                  restaurant: restaurant,
                  l10n: l10n,
                  onTap: () =>
                      context.push('/food/restaurant/${restaurant.id}'),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _PopularRestaurantCard extends StatelessWidget {
  const _PopularRestaurantCard({
    required this.restaurant,
    required this.l10n,
    required this.onTap,
  });

  final RestaurantModel restaurant;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final imageUrl = restaurant.imageUrl?.trim();
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final feeLabel = restaurant.deliveryFee == 'Free'
        ? l10n.t('food.free_delivery')
        : restaurant.deliveryFee;
    final highlights = <MenuItem>[
      for (final category in restaurant.menu) ...category.items,
    ].take(3).toList();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // One horizontal line: image, name, rating, speciality, delivery
            // time, distance and delivery price.
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 62,
                    height: 62,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: AppColors.tile),
                          if (hasImage)
                            Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _imageFallback(),
                            )
                          else
                            _imageFallback(),
                          if (!restaurant.isOpen)
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.error,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  l10n.t('food.closed'),
                                  style: AppTextStyles.labelSmall.copyWith(
                                    fontSize: 9,
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                restaurant.name,
                                style: AppTextStyles.labelLarge.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    CupertinoIcons.star_fill,
                                    size: 10,
                                    color: AppColors.warning,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    restaurant.rating.toStringAsFixed(1),
                                    style: AppTextStyles.labelSmall.copyWith(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          restaurant.cuisine,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        // Wraps instead of truncating so the delivery time is
                        // never cut off on narrow screens.
                        Wrap(
                          spacing: 10,
                          runSpacing: 3,
                          children: [
                            _PopularRestaurantMeta(
                              icon: LucideIcons.clock,
                              label: restaurant.deliveryTime,
                            ),
                            _PopularRestaurantMeta(
                              icon: LucideIcons.navigation,
                              label:
                                  '${restaurant.distance.toStringAsFixed(1)} km',
                              iconColor: AppColors.primary,
                            ),
                            _PopularRestaurantMeta(
                              icon: LucideIcons.scooter,
                              label: feeLabel,
                              iconColor: AppColors.primary,
                              textColor: AppColors.primary,
                              bold: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (highlights.isNotEmpty) ...[
              const Divider(height: 1, thickness: 1, color: AppColors.border),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 10, 14, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < highlights.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      _PopularRestaurantDish(item: highlights[i]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _imageFallback() {
    return const Center(
      child: Icon(
        LucideIcons.utensilsCrossed,
        size: 22,
        color: AppColors.mediumGrey,
      ),
    );
  }
}

/// One small dish preview under a home restaurant card: image, name and price.
class _PopularRestaurantDish extends StatelessWidget {
  const _PopularRestaurantDish({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final imageUrl = item.imageUrl?.trim();
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;

    return SizedBox(
      width: 96,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 96,
              height: 58,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: AppColors.tile),
                  if (hasImage)
                    Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _fallback(),
                    )
                  else
                    _fallback(),
                ],
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            'DJF${money(item.price)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSmall.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallback() {
    return const Center(
      child: Icon(
        LucideIcons.sandwich,
        size: 20,
        color: AppColors.mediumGrey,
      ),
    );
  }
}

class _PopularRestaurantMeta extends StatelessWidget {
  const _PopularRestaurantMeta({
    required this.icon,
    required this.label,
    this.iconColor,
    this.textColor,
    this.bold = false,
  });

  final IconData icon;
  final String label;
  final Color? iconColor;
  final Color? textColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: iconColor ?? AppColors.mediumGrey),
        const SizedBox(width: 2),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              fontSize: 11,
              color: textColor,
              fontWeight: bold ? FontWeight.w700 : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _TopDoctors extends StatefulWidget {
  const _TopDoctors();

  @override
  State<_TopDoctors> createState() => _TopDoctorsState();
}

class _TopDoctorsState extends State<_TopDoctors> {
  String? _endpoint;
  Future<dynamic>? _future;

  @override
  Widget build(BuildContext context) {
    final endpoint = ZoneScope.appendZone('/catalog/doctors');
    if (endpoint != _endpoint) {
      _endpoint = endpoint;
      _future = ApiClient.get(endpoint);
    }
    return FutureBuilder<dynamic>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData && !snapshot.hasError) {
          return const _HomeRailShimmer(height: 88, cardWidth: 256);
        }
        final doctors = snapshot.hasData
            ? ((snapshot.data as List)
                  .map(
                    (entry) => DoctorModel.fromApi(
                      Map<String, dynamic>.from(entry as Map),
                    ),
                  )
                  .take(3)
                  .toList())
            : const <DoctorModel>[];

        return SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: doctors.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final doctor = doctors[index];
              return GestureDetector(
                onTap: () => context.push('/doctor/detail/${doctor.id}'),
                child: Container(
                  width: 256,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: AppColors.tile,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child:
                            doctor.imageUrl != null &&
                                doctor.imageUrl!.trim().isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.network(
                                  doctor.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(
                                    LucideIcons.user,
                                    color: AppColors.mediumGrey,
                                    size: 26,
                                  ),
                                ),
                              )
                            : const Icon(
                                LucideIcons.user,
                                color: AppColors.mediumGrey,
                                size: 26,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              doctor.name,
                              style: AppTextStyles.labelLarge.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              doctor.specialty,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.grey,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  CupertinoIcons.star_fill,
                                  size: 13,
                                  color: AppColors.warning,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${doctor.rating}',
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.dark,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (doctor.experience.trim().isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      doctor.experience,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.grey,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// Home-service professionals for the home feed: the same compact card as the
/// doctors row (photo, name, speciality, rating), so the two people rails read
/// as one family.
class _TopProfessionals extends StatefulWidget {
  const _TopProfessionals();

  @override
  State<_TopProfessionals> createState() => _TopProfessionalsState();
}

class _TopProfessionalsState extends State<_TopProfessionals> {
  String? _endpoint;
  Future<dynamic>? _future;

  @override
  Widget build(BuildContext context) {
    final endpoint = ZoneScope.appendZone('/catalog/home-service-providers');
    if (endpoint != _endpoint) {
      _endpoint = endpoint;
      _future = ApiClient.get(endpoint);
    }
    return FutureBuilder<dynamic>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData && !snapshot.hasError) {
          return const _HomeRailShimmer(height: 88, cardWidth: 256);
        }
        final providers = snapshot.hasData
            ? ((snapshot.data as List)
                  .map(
                    (entry) => HomeServiceProviderModel.fromApi(
                      Map<String, dynamic>.from(entry as Map),
                    ),
                  )
                  .take(3)
                  .toList())
            : const <HomeServiceProviderModel>[];

        return SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: providers.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final provider = providers[index];
              final years = provider.yearsExperience?.trim();
              final imageUrl = provider.imageUrl?.trim();
              final hasImage = imageUrl != null && imageUrl.isNotEmpty;
              return GestureDetector(
                onTap: () =>
                    context.push('/home-services/provider/${provider.id}'),
                child: Container(
                  width: 256,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: AppColors.tile,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: hasImage
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.network(
                                  imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Icon(
                                    provider.categoryIcon,
                                    color: AppColors.mediumGrey,
                                    size: 26,
                                  ),
                                ),
                              )
                            : Icon(
                                provider.categoryIcon,
                                color: AppColors.mediumGrey,
                                size: 26,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              provider.name,
                              style: AppTextStyles.labelLarge.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              provider.title,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.grey,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  CupertinoIcons.star_fill,
                                  size: 13,
                                  color: AppColors.warning,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${provider.rating}',
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.dark,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (years != null && years.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      years,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.grey,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _TrendingProducts extends StatefulWidget {
  const _TrendingProducts();

  @override
  State<_TrendingProducts> createState() => _TrendingProductsState();
}

class _TrendingProductsState extends State<_TrendingProducts> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<AliExpressProvider?>();
      if (provider != null &&
          provider.feedProducts.isEmpty &&
          !provider.isLoadingFeed) {
        unawaited(provider.loadFeed(refresh: true));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Same AliExpress storefront feed as the shopping module screen.
    final provider = context.watch<AliExpressProvider?>();
    if (provider == null) {
      return const SizedBox(height: 232);
    }
    final products = provider.feedProducts.take(3).toList();
    if (products.isEmpty && provider.feedError == null) {
      return const _HomeRailShimmer(height: 232, cardWidth: 168);
    }

    return SizedBox(
      height: 232,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: products.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final product = products[index];
          return GestureDetector(
            onTap: () => context.push('/shopping/product/${product.id}'),
            child: Container(
              width: 168,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 128,
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: AppColors.tile),
                          if (product.images.isNotEmpty &&
                              product.images.first.trim().isNotEmpty)
                            Image.network(
                              product.images.first,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(
                                  LucideIcons.shoppingBag,
                                  size: 32,
                                  color: AppColors.mediumGrey,
                                ),
                              ),
                            )
                          else
                            const Center(
                              child: Icon(
                                LucideIcons.shoppingBag,
                                size: 32,
                                color: AppColors.mediumGrey,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: AppTextStyles.labelLarge.copyWith(
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          product.category,
                          style: AppTextStyles.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              'DJF${product.price.toStringAsFixed(0)}',
                              style: AppTextStyles.priceSmall,
                            ),
                            const SizedBox(width: 5),
                            if (product.originalPrice != null)
                              Flexible(
                                child: Text(
                                  'DJF${product.originalPrice!.toStringAsFixed(0)}',
                                  style: AppTextStyles.priceOld,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
        },
      ),
    );
  }
}

/// Quick actions strip under the module tiles: three white rounded cards.
class _HomeQuickActions extends StatelessWidget {
  const _HomeQuickActions();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _QuickActionCard(
            title: l10n.t('home.quick_ride'),
            subtitle: l10n.t('home.quick_ride_sub'),
            icon: LucideIcons.car,
            onTap: () => context.push('/ride'),
          ),
          const SizedBox(width: 8),
          _QuickActionCard(
            title: l10n.t('home.order_again'),
            subtitle: l10n.t('home.order_again_sub'),
            icon: LucideIcons.history,
            onTap: () => context.push('/orders'),
          ),
          const SizedBox(width: 8),
          _QuickActionCard(
            title: l10n.t('home.explore'),
            subtitle: l10n.t('home.explore_sub'),
            icon: LucideIcons.search,
            onTap: () => context.push('/search'),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 150,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 10,
                      color: AppColors.grey,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: AppTextStyles.labelSmall.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: AppColors.tile,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 14, color: AppColors.mediumGrey),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small carousel dots under the Top Offers banner.
class _HomeOfferDots extends StatelessWidget {
  const _HomeOfferDots({required this.count, required this.activeIndex});

  final int count;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: i == activeIndex ? 16 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == activeIndex
                  ? AppColors.primary
                  : AppColors.lightGrey,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ],
      ],
    );
  }
}

/// Circular avatar shown in the home header.
class _HomeAvatar extends StatelessWidget {
  const _HomeAvatar({required this.user, required this.size});

  final dynamic user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = user?.avatarUrl as String?;
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.primarySurface,
        shape: BoxShape.circle,
      ),
      child: avatarUrl != null && avatarUrl.trim().isNotEmpty
          ? ClipOval(
              child: Image.network(
                avatarUrl,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(
                  LucideIcons.user,
                  color: AppColors.primary,
                  size: size * 0.5,
                ),
              ),
            )
          : Icon(LucideIcons.user, color: AppColors.primary, size: size * 0.5),
    );
  }
}
