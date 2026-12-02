import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/ride_model.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/providers.dart';
import '../../../core/widgets/app_shimmer.dart';
import '../../../core/widgets/module_screen_app_bar.dart';
import '../widgets/ride_route_preview.dart';
import '../services/nearby_drivers_service.dart';
import '../utils/ride_category_image.dart';
import '../../car_rental/services/car_rental_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class RideScreen extends StatefulWidget {
  const RideScreen({super.key});

  @override
  State<RideScreen> createState() => _RideScreenState();
}

class _RideScreenState extends State<RideScreen> {
  static const _fallbackPickup = _RidePlace(
    title: 'Current Location',
    address: 'Place Menelik, Djibouti',
    icon: LucideIcons.locateFixed,
    distance: 0,
    latitude: 11.5886,
    longitude: 43.1457,
  );

  _RidePlace? _pickupPlace;
  _RidePlace? _destinationPlace;
  List<RideCategory> _rideCategories = const [];
  bool _isLoading = true;
  bool _hasLocationPermission = false;
  bool _isResolvingPickup = true;
  int _activeTab = 0; // 0 = Ride, 1 = Rent
  List<RideMapPoint> _nearbyDrivers = const [];
  Timer? _nearbyDriversTimer;
  List<_RidePlace> _recentDestinations = const [];

  @override
  void initState() {
    super.initState();
    _loadRideCategories();
    _loadRecentDestinations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestLocationAccess(showFailureSnackBar: false);
    });
  }

  /// Real "recent places" sourced from the user's own ride history — never
  /// fabricated demo addresses. Silently no-ops if there's no history yet;
  /// the UI falls back to saved addresses or an honest empty state.
  Future<void> _loadRecentDestinations() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    try {
      final resp = await ApiClient.get('/rides/user/$userId');
      if (resp is! List) return;

      final places = <_RidePlace>[];
      final seenAddresses = <String>{};
      for (final raw in resp) {
        if (raw is! Map) continue;
        final ride = Map<String, dynamic>.from(raw);
        final destinationRaw = ride['destination'];
        if (destinationRaw is! Map) continue;
        final destination = Map<String, dynamic>.from(destinationRaw);

        final lat = _asDouble(destination['latitude'] ?? destination['lat']);
        final lng = _asDouble(destination['longitude'] ?? destination['lng']);
        final address =
            destination['address']?.toString() ??
            destination['label']?.toString();
        if (lat == null || lng == null || address == null || address.isEmpty) {
          continue;
        }
        if (!seenAddresses.add(address.toLowerCase())) continue;

        places.add(
          _RidePlace(
            title: destination['label']?.toString() ?? address,
            address: address,
            icon: LucideIcons.history,
            distance: 0,
            latitude: lat,
            longitude: lng,
          ),
        );
        if (places.length >= 5) break;
      }

      if (!mounted) return;
      setState(() => _recentDestinations = places);
    } catch (_) {
      // No history yet, or the endpoint hiccuped — no fake data shown.
    }
  }

  double? _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  Future<void> _loadRideCategories() async {
    try {
      final response = await ApiClient.get('/catalog/ride-categories');
      final items = (response as List)
          .map(
            (item) =>
                RideCategory.fromApi(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _rideCategories = items;
        _isLoading = false;
      });
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'ride',
          'entity_type': 'ride_category',
          'result_count': _rideCategories.length,
          'source': 'remote',
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'ride',
          'entity_type': 'ride_category',
          'result_count': _rideCategories.length,
          'source': 'error',
        },
      );
    }
  }

  String _rideCategoryName(RideCategory category, AppLocalizations l10n) {
    switch (category.id) {
      case 'r1':
        return l10n.t('ride.category_economy');
      case 'r2':
        return l10n.t('ride.category_premium');
      case 'r3':
        return l10n.t('ride.category_xl');
      default:
        return category.name;
    }
  }

  String _rideEtaLabel(String value, AppLocalizations l10n) {
    final match = RegExp(r'^(\d+)\s*min$').firstMatch(value.trim());
    if (match == null) return value;
    return l10n.t('ride.eta_minutes', params: {'count': match.group(1)!});
  }

  void _startNearbyDriversUpdates() {
    final lat = _pickupPlace?.latitude;
    final lng = _pickupPlace?.longitude;
    if (lat == null || lng == null) return;

    unawaited(_refreshNearbyDrivers(lat, lng));
    _nearbyDriversTimer?.cancel();
    _nearbyDriversTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      final currentLat = _pickupPlace?.latitude;
      final currentLng = _pickupPlace?.longitude;
      if (currentLat != null && currentLng != null) {
        unawaited(_refreshNearbyDrivers(currentLat, currentLng));
      }
    });
  }

  Future<void> _refreshNearbyDrivers(double lat, double lng) async {
    final drivers = await NearbyDriversService.fetch(
      latitude: lat,
      longitude: lng,
    );
    if (!mounted) return;
    setState(() => _nearbyDrivers = drivers);
  }

  @override
  void dispose() {
    _nearbyDriversTimer?.cancel();
    super.dispose();
  }

  Future<void> _requestLocationAccess({bool showFailureSnackBar = true}) async {
    try {
      final locationProvider = context.read<UserLocationProvider>();
      final hasLocation = await locationProvider.ensureCurrentLocation(
        requestPermission: false,
      );
      if (!mounted) return;

      if (!hasLocation || locationProvider.location == null) {
        setState(() {
          _hasLocationPermission = locationProvider.hasPermission;
          _isResolvingPickup = false;
          _pickupPlace ??= _defaultPickupPlace();
        });
        _startNearbyDriversUpdates();
        if (showFailureSnackBar) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.l10n.t('common.current_location_unavailable'),
              ),
            ),
          );
        }
        return;
      }

      final resolvedLocation = locationProvider.location!;
      setState(() {
        _pickupPlace = _RidePlace(
          title: resolvedLocation.title,
          address: resolvedLocation.subtitle,
          icon: LucideIcons.locateFixed,
          distance: 0,
          latitude: resolvedLocation.latitude,
          longitude: resolvedLocation.longitude,
        );
        _hasLocationPermission = true;
        _isResolvingPickup = false;
      });
      _startNearbyDriversUpdates();
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasLocationPermission = false;
          _isResolvingPickup = false;
        });
      }
      if (!mounted) return;
      if (showFailureSnackBar) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.t('ride.saved_location_pickup_manual')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final savedPlaces = _savedPlaces(context);
    final pickupPlace = _pickupPlace;
    final destinationPlace = _destinationPlace;
    final currentLocationLabel = pickupPlace == null
        ? l10n.t('ride.locating_pickup')
        : pickupPlace.title == 'Current Location'
        ? l10n.t('ride.current_location')
        : pickupPlace.address;
    final destinationLabel =
        destinationPlace?.address ?? l10n.t('ride.where_to');
    final pickupPoint =
        pickupPlace?.latitude != null && pickupPlace?.longitude != null
        ? RideMapPoint(
            label: l10n.t('ride.current_location'),
            latitude: pickupPlace!.latitude!,
            longitude: pickupPlace.longitude!,
            color: AppColors.success,
            icon: LucideIcons.locateFixed,
          )
        : null;
    final destinationPoint =
        destinationPlace?.latitude != null &&
            destinationPlace?.longitude != null
        ? RideMapPoint(
            label: destinationPlace!.title,
            latitude: destinationPlace.latitude!,
            longitude: destinationPlace.longitude!,
            color: AppColors.accent,
            icon: LucideIcons.mapPin,
          )
        : null;
    final homeQuickRide = _findPlace(savedPlaces, l10n.t('ride.home'));
    final workQuickRide = _findPlace(
      savedPlaces,
      l10n.t('ride.work'),
      exclude: homeQuickRide,
    );

    if (_activeTab == 1) {
      // Short-circuit: when the Rent tab is active, render only the RentContent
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
            title: l10n.t('ride.title'),
          ),
          body: SingleChildScrollView(
            // Same module rhythm as the sliver screens: 16 below the header.
            padding: AppSpacing.moduleHeroPadding.copyWith(
              bottom: AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Mode tabs (Ride / Rent) ─────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _activeTab = 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _activeTab == 0
                                ? AppColors.primary
                                : AppColors.white,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: AppSpacing.shadowSm,
                          ),
                          child: Center(
                            child: Text(
                              l10n.t('ride.mode_ride'),
                              style: AppTextStyles.labelMedium.copyWith(
                                color: _activeTab == 0
                                    ? Colors.white
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _activeTab = 1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _activeTab == 1
                                ? AppColors.primary
                                : AppColors.white,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: AppSpacing.shadowSm,
                          ),
                          child: Center(
                            child: Text(
                              l10n.t('ride.mode_rent'),
                              style: AppTextStyles.labelMedium.copyWith(
                                color: _activeTab == 1
                                    ? Colors.white
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Rent-only content
                const RentContent(),
              ],
            ),
          ),
        ),
      );
    }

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
          title: l10n.t('ride.title'),
        ),
        body: SingleChildScrollView(
          // Same module rhythm as the sliver screens: 16 below the header.
          padding: AppSpacing.moduleHeroPadding.copyWith(bottom: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Mode tabs (Ride / Rent) ─────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _activeTab = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: _activeTab == 0
                              ? AppColors.primary
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: AppSpacing.shadowSm,
                        ),
                        child: Center(
                          child: Text(
                            l10n.t('ride.mode_ride'),
                            style: AppTextStyles.labelMedium.copyWith(
                              color: _activeTab == 0
                                  ? Colors.white
                                  : AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _activeTab = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: _activeTab == 1
                              ? AppColors.primary
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: AppSpacing.shadowSm,
                        ),
                        child: Center(
                          child: Text(
                            l10n.t('ride.mode_rent'),
                            style: AppTextStyles.labelMedium.copyWith(
                              color: _activeTab == 1
                                  ? Colors.white
                                  : AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Map preview (ride) - Rent handled above by short-circuit
              RideRoutePreview(
                title: l10n.t('ride.map_view'),
                pickup: pickupPoint,
                destination: destinationPoint,
                showMyLocation: _hasLocationPermission,
                showTitleChip: false,
                showLegend: false,
                nearbyDrivers: destinationPoint == null
                    ? _nearbyDrivers
                    : const [],
                emptyLabel: _isResolvingPickup
                    ? 'Finding your current location...'
                    : l10n.t('ride.choose_destination'),
                actionIcon: LucideIcons.locateFixed,
                onActionTap: _requestLocationAccess,
              ),
              // ── Route input card ─────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: AppSpacing.shadowSm,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _selectPlace(isPickup: true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.extraLightGrey,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                currentLocationLabel,
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.grey,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 5),
                      child: Column(
                        children: List.generate(
                          3,
                          (_) => Container(
                            width: 2,
                            height: 6,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            color: AppColors.lightGrey,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(
                            color: AppColors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _selectPlace(isPickup: false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.extraLightGrey,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                destinationLabel,
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: destinationPlace == null
                                      ? AppColors.mediumGrey
                                      : AppColors.grey,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Available rides ──────────────────────────────────────────
              Text(l10n.t('ride.available_rides'), style: AppTextStyles.h4),
              const SizedBox(height: 12),
              if (_isLoading)
                const AppShimmer(
                  child: SizedBox(
                    height: 118,
                    child: Row(
                      children: [
                        Expanded(
                          child: ShimmerBlock(
                            width: double.infinity,
                            height: 118,
                            radius: 18,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: ShimmerBlock(
                            width: double.infinity,
                            height: 118,
                            radius: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 120,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _rideCategories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final ride = _rideCategories[index];
                      final imagePath = rideCategoryImagePath(
                        ride.name,
                        id: ride.id,
                      );
                      return Container(
                        width: 196,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: AppSpacing.shadowSm,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 54,
                                  height: 38,
                                  child: imagePath == null
                                      ? Icon(
                                          _iconForRideCategory(ride.name),
                                          color: AppColors.ride,
                                          size: 22,
                                        )
                                      : Image.asset(
                                          imagePath,
                                          fit: BoxFit.contain,
                                          alignment: Alignment.centerLeft,
                                          errorBuilder: (_, _, _) => Icon(
                                            _iconForRideCategory(ride.name),
                                            color: AppColors.ride,
                                            size: 22,
                                          ),
                                        ),
                                ),
                                const Spacer(),
                                Text(
                                  'DJF${ride.basePrice.toStringAsFixed(0)}+',
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: AppColors.ride,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _rideCategoryName(ride, l10n),
                                    style: AppTextStyles.labelLarge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l10n.t(
                                      'ride.seats_eta',
                                      params: {
                                        'count': '${ride.capacity}',
                                        'eta': _rideEtaLabel(
                                          ride.timeToArrive,
                                          l10n,
                                        ),
                                      },
                                    ),
                                    style: AppTextStyles.caption,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 24),

              // Note: 'Rent a Car' content moved into the Rent tab's RentContent widget

              // ── Quick rides ──────────────────────────────────────────────
              Text(l10n.t('ride.quick_rides'), style: AppTextStyles.h4),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: cardWidth,
                        child: homeQuickRide != null
                            ? _QuickRide(
                                homeQuickRide.icon,
                                homeQuickRide.title,
                                homeQuickRide.address,
                                onTap: () => _openRideBooking(
                                  homeQuickRide,
                                  source: 'quick_home',
                                ),
                              )
                            : _AddQuickRidePlace(
                                icon: LucideIcons.home,
                                label: l10n.t('ride.home'),
                                onTap: () => context.push('/profile/addresses'),
                              ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: workQuickRide != null
                            ? _QuickRide(
                                workQuickRide.icon,
                                workQuickRide.title,
                                workQuickRide.address,
                                onTap: () => _openRideBooking(
                                  workQuickRide,
                                  source: 'quick_work',
                                ),
                              )
                            : _AddQuickRidePlace(
                                icon: LucideIcons.briefcase,
                                label: l10n.t('ride.work'),
                                onTap: () => context.push('/profile/addresses'),
                              ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),

              // ── Recent places ────────────────────────────────────────────
              Text(l10n.t('ride.recent_places'), style: AppTextStyles.h4),
              const SizedBox(height: 12),
              if (savedPlaces.skip(2).isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.history,
                        color: AppColors.mediumGrey,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.t('ride.no_recent_places'),
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ...savedPlaces
                  .skip(2)
                  .map(
                    (place) => GestureDetector(
                      onTap: () =>
                          _openRideBooking(place, source: 'recent_place'),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.rideBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                place.icon,
                                color: AppColors.ride,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    place.title,
                                    style: AppTextStyles.labelMedium,
                                  ),
                                  Text(
                                    place.address,
                                    style: AppTextStyles.caption,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: AppColors.mediumGrey,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 24),

              // ── Promo banner ─────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 360;
                    final textBlock = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.t('ride.promo_title'),
                          style: AppTextStyles.h4.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.t('ride.promo_subtitle'),
                          style: AppTextStyles.bodySmall.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    );
                    final action = GestureDetector(
                      onTap: () {
                        AnalyticsService.instance.track(
                          AnalyticsEvents.entityOpened,
                          properties: {
                            'module': 'ride',
                            'entity_type': 'promo_offer',
                            'entity_id': 'ride_promo_claim',
                            'source': 'ride_screen',
                          },
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.t('ride.offer_saved'))),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l10n.t('ride.claim'),
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    );

                    if (isCompact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          textBlock,
                          const SizedBox(height: 12),
                          action,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: textBlock),
                        const SizedBox(width: 12),
                        action,
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconForRideCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('xl')) return LucideIcons.bus;
    if (lower.contains('premium')) return LucideIcons.carTaxiFront;
    return LucideIcons.car;
  }

  Future<void> _selectPlace({required bool isPickup}) async {
    AnalyticsService.instance.track(
      AnalyticsEvents.entityOpened,
      properties: {
        'module': 'ride',
        'entity_type': 'place_picker',
        'entity_id': isPickup ? 'pickup' : 'destination',
        'source': 'ride_screen',
      },
    );
    final places = isPickup ? _pickupPlaces(context) : _savedPlaces(context);
    final selected = await showModalBottomSheet<_RidePlace>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return _PlacePickerSheet(
          isPickup: isPickup,
          places: places,
          origin: _pickupPlace ?? _defaultPickupPlace(),
        );
      },
    );

    if (selected == null) return;

    if (isPickup) {
      var resolvedPickup = selected;
      if (resolvedPickup.latitude == null || resolvedPickup.longitude == null) {
        final geocoded = await _geocodeAddressText(resolvedPickup.address);
        if (geocoded == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.t('ride.address_needs_pin'))),
          );
          return;
        }
        resolvedPickup = _RidePlace(
          title: resolvedPickup.title,
          address: resolvedPickup.address,
          icon: resolvedPickup.icon,
          distance: resolvedPickup.distance,
          latitude: geocoded.$1,
          longitude: geocoded.$2,
          addressId: resolvedPickup.addressId,
        );
      }
      if (!mounted) return;
      setState(() => _pickupPlace = resolvedPickup);
      AnalyticsService.instance.track(
        AnalyticsEvents.filterApplied,
        properties: {
          'module': 'ride',
          'filter_type': 'pickup_place',
          'filter_value': resolvedPickup.title,
        },
      );
      return;
    }

    setState(() => _destinationPlace = selected);
    AnalyticsService.instance.track(
      AnalyticsEvents.filterApplied,
      properties: {
        'module': 'ride',
        'filter_type': 'destination_place',
        'filter_value': selected.title,
      },
    );
    _openRideBooking(selected, source: 'destination_picker');
  }

  Future<void> _openRideBooking(
    _RidePlace requestedDestination, {
    required String source,
  }) async {
    var destination = requestedDestination;

    if (destination.latitude == null || destination.longitude == null) {
      final geocoded = await _geocodeAddressText(destination.address);
      if (geocoded == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.t('ride.address_needs_pin'))),
        );
        return;
      }
      destination = _RidePlace(
        title: destination.title,
        address: destination.address,
        icon: destination.icon,
        distance: destination.distance,
        latitude: geocoded.$1,
        longitude: geocoded.$2,
        addressId: destination.addressId,
      );
    }

    final pickup = _pickupPlace ?? _defaultPickupPlace();
    AnalyticsService.instance.track(
      AnalyticsEvents.checkoutEntryTapped,
      properties: {
        'module': 'ride',
        'source': source,
        'entry_type': 'ride_booking',
        'has_pickup_point': pickup.latitude != null && pickup.longitude != null,
        'has_destination_point':
            destination.latitude != null && destination.longitude != null,
      },
    );
    if (!mounted) return;
    context.push(
      '/ride/book',
      extra: {
        'pickup': pickup.address,
        'pickupTitle': pickup.title,
        'pickupAddressId': pickup.addressId,
        'pickupPoint': pickup.latitude != null && pickup.longitude != null
            ? {
                'label': pickup.title,
                'latitude': pickup.latitude,
                'longitude': pickup.longitude,
              }
            : null,
        'destinationTitle': destination.title,
        'destination': destination.address,
        'dropoffAddressId': destination.addressId,
        'destinationPoint':
            destination.latitude != null && destination.longitude != null
            ? {
                'label': destination.title,
                'latitude': destination.latitude,
                'longitude': destination.longitude,
              }
            : null,
        'distance': destination.distance,
      },
    );
  }

  /// Best-effort forward geocoding for a saved address that has no stored
  /// coordinates yet (e.g. added before the "pin on map" step existed, or a
  /// user skipped it). Returns null if nothing could be resolved.
  Future<(double, double)?> _geocodeAddressText(String address) async {
    if (address.trim().isEmpty) return null;
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': '$address, Djibouti',
        'format': 'jsonv2',
        'countrycodes': 'dj',
        'limit': '1',
      });
      final response = await http.get(
        uri,
        headers: const {
          'User-Agent': 'eDalab/1.0 (Ride destination geocoding)',
          'Accept-Language': 'en',
        },
      );
      if (response.statusCode != 200) return null;
      final results = jsonDecode(response.body);
      if (results is! List || results.isEmpty) return null;
      final first = Map<String, dynamic>.from(results.first as Map);
      final lat = double.tryParse(first['lat']?.toString() ?? '');
      final lon = double.tryParse(first['lon']?.toString() ?? '');
      if (lat == null || lon == null) return null;
      return (lat, lon);
    } catch (_) {
      return null;
    }
  }

  _RidePlace _defaultPickupPlace() {
    final addresses = context.read<AuthProvider>().user?.addresses ?? const [];
    _RidePlace? preferred;
    for (final address in addresses) {
      if (address.isDefault &&
          address.latitude != null &&
          address.longitude != null) {
        preferred = _RidePlace(
          title: address.label,
          address: address.address,
          icon: _iconForLabel(address.label),
          distance: 0,
          latitude: address.latitude,
          longitude: address.longitude,
          addressId: address.id,
        );
        break;
      }
    }
    preferred ??= addresses
        .where(
          (address) => address.latitude != null && address.longitude != null,
        )
        .map(
          (address) => _RidePlace(
            title: address.label,
            address: address.address,
            icon: _iconForLabel(address.label),
            distance: 0,
            latitude: address.latitude,
            longitude: address.longitude,
            addressId: address.id,
          ),
        )
        .cast<_RidePlace?>()
        .firstWhere((address) => address != null, orElse: () => null);
    if (preferred == null) return _fallbackPickup;
    return preferred;
  }

  List<_RidePlace> _savedPlaces(BuildContext context) {
    final addresses = context.read<AuthProvider>().user?.addresses ?? const [];
    final userPlaces = addresses
        .map(
          (address) => _RidePlace(
            title: address.label,
            address: address.address,
            icon: _iconForLabel(address.label),
            distance: address.isDefault ? 2.1 : 3.8,
            latitude: address.latitude,
            longitude: address.longitude,
            addressId: address.id,
          ),
        )
        .toList();

    final seen = <String>{};
    return [
      ...userPlaces,
      ..._recentDestinations,
    ].where((place) => seen.add(place.address.toLowerCase())).toList();
  }

  List<_RidePlace> _pickupPlaces(BuildContext context) {
    final addresses = context.read<AuthProvider>().user?.addresses ?? const [];
    final currentPickup = _pickupPlace ?? _defaultPickupPlace();
    final userPlaces = addresses
        .map(
          (address) => _RidePlace(
            title: address.label,
            address: address.address,
            icon: _iconForLabel(address.label),
            distance: address.isDefault ? 2.1 : 3.8,
            latitude: address.latitude,
            longitude: address.longitude,
            addressId: address.id,
          ),
        )
        .toList();

    final seen = <String>{};
    return [
      currentPickup,
      ...userPlaces,
    ].where((place) => seen.add(place.address.toLowerCase())).toList();
  }

  _RidePlace? _findPlace(
    List<_RidePlace> places,
    String title, {
    _RidePlace? exclude,
  }) {
    for (final place in places) {
      if (place == exclude) continue;
      if (place.title.toLowerCase() == title.toLowerCase()) {
        return place;
      }
    }
    return null;
  }

  IconData _iconForLabel(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('home')) return LucideIcons.home;
    if (lower.contains('work') || lower.contains('office')) {
      return LucideIcons.briefcase;
    }
    if (lower.contains('airport')) return LucideIcons.plane;
    if (lower.contains('station')) return LucideIcons.train;
    return LucideIcons.mapPin;
  }
}

// (Car rental banner removed — Rent tab now displays `RentContent` only.)

// ─── Place picker sheet ──────────────────────────────────────────────────────

class _PlacePickerSheet extends StatefulWidget {
  final bool isPickup;
  final List<_RidePlace> places;
  final _RidePlace origin;

  const _PlacePickerSheet({
    required this.isPickup,
    required this.places,
    required this.origin,
  });

  @override
  State<_PlacePickerSheet> createState() => _PlacePickerSheetState();
}

class _PlacePickerSheetState extends State<_PlacePickerSheet> {
  late final TextEditingController _searchController;
  Timer? _searchDebounce;
  bool _isSearching = false;
  bool _isLoadingPopular = false;
  List<_RidePlace> _remotePlaces = const [];
  List<_RidePlace> _popularPlaces = const [];

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    if (!widget.isPickup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_loadPopularDjiboutiPlaces());
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    final query = value.trim();
    if (widget.isPickup) return;
    if (query.length < 2) {
      if (query.isEmpty) {
        setState(() {
          _remotePlaces = const [];
          _isSearching = false;
        });
        unawaited(_loadPopularDjiboutiPlaces());
      } else {
        setState(() {
          _remotePlaces = const [];
          _isSearching = false;
        });
      }
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_searchDjiboutiPlaces(query));
    });
  }

  Future<List<_RidePlace>> _fetchDjiboutiPlaces(
    String query, {
    int limit = 12,
  }) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': '$query, Djibouti',
      'format': 'jsonv2',
      'countrycodes': 'dj',
      'addressdetails': '1',
      'limit': '$limit',
      'viewbox': '42.98,11.72,43.25,11.45',
      'bounded': '1',
    });
    final response = await http.get(
      uri,
      headers: const {
        'User-Agent': 'eDalab/1.0 (Ride destination search)',
        'Accept-Language': 'en',
      },
    );
    if (response.statusCode != 200) return const [];

    final rawItems = jsonDecode(response.body);
    if (rawItems is! List) return const [];

    return rawItems
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .map(_ridePlaceFromNominatim)
        .whereType<_RidePlace>()
        .toList();
  }

  Future<void> _loadPopularDjiboutiPlaces() async {
    if (_isLoadingPopular) return;
    setState(() => _isLoadingPopular = true);
    try {
      final popularQueries = <String>[
        'Place Menelik',
        'Djibouti-Ambouli International Airport',
        'Port of Djibouti',
        'Bawadi Mall',
        'Kempinski Palace',
      ];
      final collected = <_RidePlace>[];
      for (final query in popularQueries) {
        final results = await _fetchDjiboutiPlaces(query, limit: 3);
        collected.addAll(results);
      }
      if (!mounted || _searchController.text.trim().isNotEmpty) return;
      final seen = <String>{};
      setState(() {
        _popularPlaces = collected
            .where((place) => seen.add(place.address.toLowerCase()))
            .toList();
        _isLoadingPopular = false;
      });
    } catch (_) {
      if (!mounted || _searchController.text.trim().isNotEmpty) return;
      setState(() {
        _popularPlaces = const [];
        _isLoadingPopular = false;
      });
    }
  }

  Future<void> _searchDjiboutiPlaces(String query) async {
    final normalizedQuery = query.trim();
    if (normalizedQuery.length < 2) return;
    setState(() => _isSearching = true);
    try {
      final activeQuery = _searchController.text.trim();
      if (!mounted ||
          (activeQuery.isNotEmpty && activeQuery != normalizedQuery)) {
        return;
      }
      final places = await _fetchDjiboutiPlaces(normalizedQuery);
      final seen = <String>{};
      setState(() {
        _remotePlaces = places
            .where((place) => seen.add(place.address.toLowerCase()))
            .toList();
        _isSearching = false;
      });
    } catch (_) {
      final activeQuery = _searchController.text.trim();
      if (!mounted ||
          (activeQuery.isNotEmpty && activeQuery != normalizedQuery)) {
        return;
      }
      setState(() {
        _remotePlaces = const [];
        _isSearching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = _searchController.text.trim().toLowerCase();
    final filteredLocalPlaces = widget.places.where((place) {
      if (query.isEmpty) return true;
      return place.title.toLowerCase().contains(query) ||
          place.address.toLowerCase().contains(query);
    }).toList();
    final filteredPlaces = widget.isPickup
        ? filteredLocalPlaces
        : query.isEmpty
        ? _mergedPlaces(const <_RidePlace>[], _popularPlaces)
        : (_remotePlaces.isNotEmpty ? _remotePlaces : filteredLocalPlaces);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.isPickup
                    ? l10n.t('ride.select_pickup')
                    : l10n.t('ride.choose_destination'),
                style: AppTextStyles.h3,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: widget.isPickup
                      ? l10n.t('ride.search_pickup')
                      : l10n.t('ride.search_destination'),
                  prefixIcon: const Icon(LucideIcons.search),
                  filled: true,
                  fillColor: AppColors.extraLightGrey,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (!widget.isPickup &&
                  query.isEmpty &&
                  (_isLoadingPopular || _popularPlaces.isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _isLoadingPopular
                        ? l10n.t('ride.loading_popular_places')
                        : l10n.t('ride.popular_places'),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.mediumGrey,
                    ),
                  ),
                ),
              if (!widget.isPickup &&
                  query.isNotEmpty &&
                  (_isSearching || _remotePlaces.isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _isSearching
                        ? l10n.t('ride.searching_places')
                        : l10n.t('ride.search_results_places'),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.mediumGrey,
                    ),
                  ),
                ),
              Expanded(
                child: !widget.isPickup && query.isEmpty && _isLoadingPopular
                    ? _PlacePickerStatus(
                        icon: LucideIcons.globe,
                        message: l10n.t('ride.loading_popular_places'),
                      )
                    : filteredPlaces.isEmpty
                    ? _PlacePickerStatus(
                        icon: query.isEmpty
                            ? (widget.isPickup
                                  ? LucideIcons.locateFixed
                                  : LucideIcons.building)
                            : LucideIcons.searchX,
                        message: widget.isPickup
                            ? l10n.t('ride.no_pickup_places')
                            : query.isEmpty
                            ? l10n.t('ride.no_popular_places')
                            : query.isNotEmpty || _remotePlaces.isNotEmpty
                            ? l10n.t('ride.no_search_match')
                            : l10n.t('ride.no_saved_places'),
                      )
                    : ListView(
                        children: [
                          ...filteredPlaces.map(
                            (place) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppColors.rideBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(place.icon, color: AppColors.ride),
                              ),
                              title: Text(
                                place.title,
                                style: AppTextStyles.labelMedium,
                              ),
                              subtitle: Text(
                                place.address,
                                style: AppTextStyles.caption,
                              ),
                              onTap: () => Navigator.of(context).pop(place),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

List<_RidePlace> _mergedPlaces(
  List<_RidePlace> primary,
  List<_RidePlace> secondary,
) {
  final seen = <String>{};
  return [
    ...primary,
    ...secondary,
  ].where((place) => seen.add(place.address.toLowerCase())).toList();
}

_RidePlace? _ridePlaceFromNominatim(Map<String, dynamic> data) {
  final latitude = double.tryParse(data['lat']?.toString() ?? '');
  final longitude = double.tryParse(data['lon']?.toString() ?? '');
  if (latitude == null || longitude == null) return null;

  final name = (data['name']?.toString().trim().isNotEmpty ?? false)
      ? data['name'].toString().trim()
      : ((data['display_name']?.toString().split(',').isNotEmpty ?? false)
            ? data['display_name'].toString().split(',').first.trim()
            : '');
  final displayName = data['display_name']?.toString().trim() ?? '';
  if (displayName.isEmpty) return null;

  return _RidePlace(
    title: name.isNotEmpty ? name : 'Destination',
    address: displayName,
    icon: _iconForPlaceCategory(
      data['type']?.toString(),
      data['class']?.toString(),
    ),
    distance: 5.0,
    latitude: latitude,
    longitude: longitude,
  );
}

IconData _iconForPlaceCategory(String? type, String? category) {
  final merged = '${type ?? ''} ${category ?? ''}'.toLowerCase();
  if (merged.contains('airport') || merged.contains('aerodrome')) {
    return LucideIcons.plane;
  }
  if (merged.contains('hotel') || merged.contains('accommodation')) {
    return LucideIcons.hotel;
  }
  if (merged.contains('restaurant') || merged.contains('cafe')) {
    return LucideIcons.utensilsCrossed;
  }
  if (merged.contains('hospital') || merged.contains('clinic')) {
    return LucideIcons.cross;
  }
  if (merged.contains('school') || merged.contains('university')) {
    return LucideIcons.school;
  }
  if (merged.contains('shop') || merged.contains('mall')) {
    return LucideIcons.shoppingBag;
  }
  return LucideIcons.mapPin;
}

// ─── Small reusable widgets ───────────────────────────────────────────────────

class _QuickRide extends StatelessWidget {
  final IconData icon;
  final String name;
  final String address;
  final VoidCallback onTap;

  const _QuickRide(this.icon, this.name, this.address, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppSpacing.shadowSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.rideBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.ride),
            ),
            const SizedBox(height: 16),
            Text(name, style: AppTextStyles.labelLarge),
            const SizedBox(height: 4),
            Text(
              address,
              style: AppTextStyles.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _AddQuickRidePlace extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _AddQuickRidePlace({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.lightGrey,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.extraLightGrey,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(LucideIcons.plus, color: AppColors.mediumGrey),
            ),
            const SizedBox(height: 16),
            Text(
              context.l10n.t('ride.add_place', params: {'place': label}),
              style: AppTextStyles.labelLarge.copyWith(
                color: AppColors.mediumGrey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlacePickerStatus extends StatelessWidget {
  final IconData icon;
  final String message;

  const _PlacePickerStatus({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.rideBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.ride, size: 26),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.mediumGrey,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _RidePlace {
  final String title;
  final String address;
  final IconData icon;
  final double distance;
  final double? latitude;
  final double? longitude;
  final String? addressId;

  const _RidePlace({
    required this.title,
    required this.address,
    required this.icon,
    required this.distance,
    this.latitude,
    this.longitude,
    this.addressId,
  });
}

// RentContent: displays a list of rental cars with improved UI matching app design.
class RentContent extends StatefulWidget {
  const RentContent({super.key});

  @override
  State<RentContent> createState() => _RentContentState();
}

class _RentContentState extends State<RentContent> {
  bool _loading = true;
  List<dynamic> _cars = [];

  @override
  void initState() {
    super.initState();
    _loadCars();
  }

  Future<void> _loadCars() async {
    try {
      final cars = await CarRentalService.fetchCars();
      if (!mounted) return;
      setState(() {
        _cars = cars;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_cars.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            l10n.t('car_rental.no_cars'),
            style: AppTextStyles.bodyMedium,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            l10n.t('car_rental.browse_cars'),
            style: AppTextStyles.labelLarge,
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.75,
          ),
          itemCount: _cars.length,
          itemBuilder: (context, index) {
            final c = _cars[index];
            final id = c is Map ? (c['id']?.toString() ?? '') : (c.id ?? '');
            final name = c is Map
                ? (c['name']?.toString() ?? '')
                : (c.name ?? '');
            final price = c is Map
                ? (c['price']?.toString() ?? c['pricePerDay']?.toString() ?? '')
                : '${c.pricePerDay ?? ''}';
            final type = c is Map
                ? (c['type']?.toString() ?? '')
                : (c.type ?? '');
            final seats = c is Map
                ? (c['seats']?.toString() ??
                      c['metadata']?['seats']?.toString() ??
                      '4')
                : '${c.seats ?? 4}';
            final badge = c is Map ? (c['badge']?.toString()) : (c.badge);

            return GestureDetector(
              onTap: () {
                // Pass as Map to ensure compatibility with router's CarRentalCar model
                final Map<String, dynamic> carMap = c is Map
                    ? Map<String, dynamic>.from(c)
                    : {
                        'id': c.id,
                        'name': c.name,
                        'type': c.type,
                        'pricePerDay': c.pricePerDay,
                        'seats': c.seats,
                        'badge': c.badge,
                        'transmission': c.transmission,
                        'fuelType': c.fuelType,
                        'year': c.year,
                        'features': c.features,
                      };
                context.push('/car-rental/$id', extra: carMap);
              },
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: AppSpacing.shadowSm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Image placeholder with badge
                    Container(
                      height: 100,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.extraLightGrey,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(16),
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Icon(
                            LucideIcons.car,
                            color: AppColors.mediumGrey,
                            size: 40,
                          ),
                          if (badge != null)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  badge,
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: AppTextStyles.labelLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$type • $seats seats',
                            style: AppTextStyles.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.t(
                              'car_rental.price_per_day',
                              params: {'price': price},
                            ),
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.primary,
                            ),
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
      ],
    );
  }
}
