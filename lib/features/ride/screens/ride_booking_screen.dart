import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_shimmer.dart';
import '../services/ride_route_service.dart';
import '../utils/ride_map_launcher.dart';
import '../utils/ride_category_image.dart';
import '../widgets/ride_route_preview.dart';
import '../../../core/utils/money_format.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class RideBookingScreen extends StatefulWidget {
  final Map<String, dynamic>? bookingData;
  const RideBookingScreen({super.key, this.bookingData});
  @override
  State<RideBookingScreen> createState() => _RideBookingScreenState();
}

class _RideBookingScreenState extends State<RideBookingScreen> {
  int _selectedVehicle = 0;
  List<RideCategory> _categories = const [];
  bool _isLoading = true;
  RideRouteDetails? _routeDetails;
  bool _isLoadingRoute = true;

  @override
  void initState() {
    super.initState();
    _loadRideCategories();
    _loadRouteDetails();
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
      final nextCategories = items;
      setState(() {
        _categories = nextCategories;
        final maxIndex = nextCategories.isEmpty ? 0 : nextCategories.length - 1;
        if (_selectedVehicle > maxIndex) {
          _selectedVehicle = maxIndex;
        }
        _isLoading = false;
      });
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'ride',
          'entity_type': 'ride_category',
          'result_count': _categories.length,
          'source': 'booking_screen_remote',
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
          'result_count': _categories.length,
          'source': 'booking_screen_fallback',
        },
      );
    }
  }

  Future<void> _reloadCategories() async {
    setState(() => _isLoading = true);
    await _loadRideCategories();
  }

  IconData _getIconForCategory(String name) {
    if (name.toLowerCase().contains('xl')) return LucideIcons.bus;
    if (name.toLowerCase().contains('premium')) return LucideIcons.carTaxiFront;
    return LucideIcons.car;
  }

  String _categoryDisplayName(RideCategory category, AppLocalizations l10n) {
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

  Future<void> _loadRouteDetails() async {
    final existing = widget.bookingData?['routeDetails'];
    if (existing is Map) {
      setState(() {
        _routeDetails = RideRouteDetails.fromJson(
          Map<String, dynamic>.from(existing),
        );
        _isLoadingRoute = false;
      });
      return;
    }

    final pickup =
        widget.bookingData?['pickup'] as String? ?? '123 Main Street';
    final destinationTitle =
        widget.bookingData?['destinationTitle'] as String? ?? 'City Mall';
    final fallbackDistance =
        (widget.bookingData?['distance'] as num?)?.toDouble() ?? 5.2;
    final pickupPoint =
        rideMapPointFromJson(
          widget.bookingData?['pickupPoint'],
          fallbackLabel: pickup,
          color: AppColors.success,
          icon: LucideIcons.locateFixed,
        ) ??
        const RideMapPoint(
          label: 'Pickup',
          latitude: 11.5886,
          longitude: 43.1457,
          color: AppColors.success,
          icon: LucideIcons.locateFixed,
        );
    final destinationPoint =
        rideMapPointFromJson(
          widget.bookingData?['destinationPoint'],
          fallbackLabel: destinationTitle,
          color: AppColors.accent,
          icon: LucideIcons.mapPin,
        ) ??
        estimateRideDestinationPoint(
          origin: pickupPoint,
          distanceKm: fallbackDistance,
          label: destinationTitle,
        );

    final routeDetails = await RideRouteService.computeRoute(
      origin: pickupPoint,
      destination: destinationPoint,
    );
    if (!mounted) return;
    setState(() {
      _routeDetails = routeDetails;
      _isLoadingRoute = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final categories = _categories;
    final selectedVehicleIndex = _selectedVehicle >= categories.length
        ? 0
        : _selectedVehicle;
    // The categories arrive asynchronously and can fail, so the screen must
    // build with an empty list instead of indexing into it.
    final selectedCategory = categories.isEmpty
        ? null
        : categories[selectedVehicleIndex];
    final pickup =
        widget.bookingData?['pickup'] as String? ?? '123 Main Street';
    final destinationTitle =
        widget.bookingData?['destinationTitle'] as String? ?? 'City Mall';
    final destination =
        widget.bookingData?['destination'] as String? ?? 'City Mall, Downtown';
    final paymentMethod =
        widget.bookingData?['payment'] as String? ?? l10n.t('common.cash');
    final pickupPoint =
        rideMapPointFromJson(
          widget.bookingData?['pickupPoint'],
          fallbackLabel: pickup,
          color: AppColors.success,
          icon: LucideIcons.locateFixed,
        ) ??
        const RideMapPoint(
          label: 'Pickup',
          latitude: 11.5886,
          longitude: 43.1457,
          color: AppColors.success,
          icon: LucideIcons.locateFixed,
        );
    final destinationPoint =
        rideMapPointFromJson(
          widget.bookingData?['destinationPoint'],
          fallbackLabel: destinationTitle,
          color: AppColors.accent,
          icon: LucideIcons.mapPin,
        ) ??
        estimateRideDestinationPoint(
          origin: pickupPoint,
          distanceKm:
              _routeDetails?.distanceKm ??
              (widget.bookingData?['distance'] as num?)?.toDouble() ??
              5.2,
          label: destinationTitle,
        );
    final routeDistance =
        _routeDetails?.distanceKm ??
        (widget.bookingData?['distance'] as num?)?.toDouble() ??
        5.2;
    final routeDurationLabel = _routeDetails?.durationLabel;
    final routeDurationBadgeLabel =
        _isLoadingRoute || routeDurationLabel == null
        ? null
        : routeDurationLabel;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.t('ride_booking.title')),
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
      body: Column(
        children: [
          // Map
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: RideRoutePreview(
                title: l10n.t('tracking.live_map'),
                pickup: pickupPoint,
                destination: destinationPoint,
                showTitleChip: false,
                showLegend: false,
                badgeLabel: routeDurationBadgeLabel,
                routePolyline: _routeDetails?.polylinePoints,
                overlayStatusIcon: _isLoadingRoute
                    ? LucideIcons.route
                    : routeDurationLabel == null
                    ? LucideIcons.info
                    : null,
                overlayStatusMessage: _isLoadingRoute
                    ? l10n.t('ride_booking.calculating_route_time')
                    : routeDurationLabel == null
                    ? l10n.t('ride_booking.route_estimate_unavailable')
                    : null,
                actionLabel: l10n.t('ride.open_map'),
                onActionTap: () {
                  AnalyticsService.instance.track(
                    AnalyticsEvents.entityOpened,
                    properties: {
                      'module': 'ride',
                      'entity_type': 'external_map',
                      'entity_id': 'ride_route_map',
                      'source': 'ride_booking_screen',
                    },
                  );
                  openRideRouteInMaps(
                    context,
                    pickupLabel: pickup,
                    destinationLabel: destination,
                    pickupPoint: pickupPoint,
                    destinationPoint: destinationPoint,
                  );
                },
              ),
            ),
          ),
          // Vehicle selection
          Expanded(
            flex: 3,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              decoration: const BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Route summary
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          pickup,
                          style: AppTextStyles.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Icon(
                        LucideIcons.arrowRight,
                        size: 16,
                        color: AppColors.mediumGrey,
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          destinationTitle,
                          style: AppTextStyles.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.extraLightGrey,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _isLoadingRoute
                          ? l10n.t('ride_booking.calculating_route')
                          : routeDurationLabel == null
                          ? l10n.t(
                              'ride_booking.route_estimate_unavailable_short',
                            )
                          : l10n.t(
                              'ride_booking.route_summary',
                              params: {
                                'distance': routeDistance.toStringAsFixed(1),
                                'duration': routeDurationLabel,
                              },
                            ),
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    l10n.t('ride_booking.choose_vehicle'),
                    style: AppTextStyles.h4,
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _isLoading
                        ? const InlineSectionListShimmer(itemCount: 4)
                        : categories.isEmpty
                        ? Align(
                            alignment: Alignment.topCenter,
                            child: _EmptyVehicles(
                              message: l10n.t('ride.no_rides_available'),
                              onRetry: _reloadCategories,
                            ),
                          )
                        : ListView.separated(
                            itemCount: categories.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final cat = categories[index];
                              final vehicleImagePath = rideCategoryImagePath(
                                cat.name,
                                id: cat.id,
                              );
                              final estPrice =
                                  cat.basePrice +
                                  (cat.pricePerMile * routeDistance);
                              final sel = _selectedVehicle == index;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _selectedVehicle = index);
                                  AnalyticsService.instance.track(
                                    AnalyticsEvents.filterApplied,
                                    properties: {
                                      'module': 'ride',
                                      'filter_type': 'vehicle_category',
                                      'filter_value': cat.name,
                                      'entity_id': cat.id,
                                    },
                                  );
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? AppColors.primarySurface
                                        : AppColors.extraLightGrey,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: sel
                                          ? AppColors.primary
                                          : AppColors.border,
                                      width: sel ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 46,
                                        height: 32,
                                        child: vehicleImagePath != null
                                            ? Image.asset(
                                                vehicleImagePath,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, _, _) => Icon(
                                                  _getIconForCategory(cat.name),
                                                  color: sel
                                                      ? AppColors.ride
                                                      : AppColors.grey,
                                                  size: 32,
                                                ),
                                              )
                                            : Icon(
                                                _getIconForCategory(cat.name),
                                                color: sel
                                                    ? AppColors.ride
                                                    : AppColors.grey,
                                                size: 32,
                                              ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _categoryDisplayName(cat, l10n),
                                              style: AppTextStyles.labelLarge,
                                            ),
                                            Text(
                                              _isLoadingRoute
                                                  ? l10n.t(
                                                      'ride_booking.calculating_route',
                                                    )
                                                  : routeDurationLabel == null
                                                  ? l10n.t(
                                                      'ride.seat_count',
                                                      params: {
                                                        'count':
                                                            '${cat.capacity}',
                                                      },
                                                    )
                                                  : l10n.t(
                                                      'ride_booking.arrival_seats',
                                                      params: {
                                                        'eta':
                                                            routeDurationLabel,
                                                        'count':
                                                            '${cat.capacity}',
                                                      },
                                                    ),
                                              style: AppTextStyles.caption,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Starting from',
                                            style: AppTextStyles.caption
                                                .copyWith(
                                                  fontSize: 10,
                                                  color: AppColors.grey,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'DJF${money(estPrice)}',
                                            style: AppTextStyles.labelLarge
                                                .copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: sel
                                                      ? AppColors.primary
                                                      : AppColors.dark,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  const SizedBox(height: 20),
                  SafeArea(
                    child: AppButton(
                      text: l10n.t('ride_booking.continue'),
                      color: AppColors.ride,
                      onPressed: categories.isEmpty
                          ? null
                          : () {
                              final category = selectedCategory;
                              if (category == null ||
                                  _isLoading ||
                                  _isLoadingRoute) {
                                return;
                              }
                              AnalyticsService.instance.track(
                                AnalyticsEvents.checkoutEntryTapped,
                                properties: {
                                  'module': 'ride',
                                  'source': 'ride_booking_screen',
                                  'entry_type': 'ride_summary',
                                  'ride_category_id': category.id,
                                  'ride_category_name': category.name,
                                  'route_distance_km': routeDistance,
                                },
                              );
                              context.push(
                                '/ride/summary',
                                extra: {
                                  'selectedCategory': category,
                                  'payment': paymentMethod,
                                  'pickup': pickup,
                                  'destination': destination,
                                  'pickupAddressId':
                                      widget.bookingData?['pickupAddressId'],
                                  'dropoffAddressId':
                                      widget.bookingData?['dropoffAddressId'],
                                  'pickupPoint': rideMapPointToJson(
                                    pickupPoint,
                                  ),
                                  'destinationPoint': rideMapPointToJson(
                                    destinationPoint,
                                  ),
                                  'routeDistance': routeDistance,
                                  'routeDurationLabel':
                                      routeDurationLabel ??
                                      l10n.t('ride.eta_unavailable'),
                                  'estimatedRidePrice':
                                      category.basePrice +
                                      (category.pricePerMile * routeDistance),
                                  if (_routeDetails != null)
                                    'routeDetails': _routeDetails!.toJson(),
                                },
                              );
                            },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown in the vehicle list when no ride categories could be loaded.
class _EmptyVehicles extends StatelessWidget {
  const _EmptyVehicles({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.extraLightGrey,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.carTaxiFront,
            size: 26,
            color: AppColors.mediumGrey,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              context.l10n.t('common.retry'),
              style: AppTextStyles.labelMedium.copyWith(color: AppColors.ride),
            ),
          ),
        ],
      ),
    );
  }
}
