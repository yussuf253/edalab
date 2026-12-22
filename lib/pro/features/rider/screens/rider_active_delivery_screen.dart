import 'dart:async';

import '/pro/l10n/app_localizations.dart';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/live_tracking.dart';
import '../../../../core/services/rider_location_broadcaster.dart';
import '../../../../core/utils/contact_launcher.dart';
import '../../../../features/ride/services/ride_route_service.dart';
import '../../../../features/ride/utils/ride_map_launcher.dart';
import '../../../../features/ride/widgets/ride_route_preview.dart';
import '../../../core/utils/pro_message_launcher.dart';
import '../../../core/widgets/swipeable_button.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class RiderActiveDeliveryScreen extends StatefulWidget {
  final String orderId;
  final String userId;

  const RiderActiveDeliveryScreen({
    super.key,
    required this.orderId,
    required this.userId,
  });

  @override
  State<RiderActiveDeliveryScreen> createState() =>
      _RiderActiveDeliveryScreenState();
}

class _RiderActiveDeliveryScreenState extends State<RiderActiveDeliveryScreen> {
  Map<String, dynamic>? _order;
  bool _isLoading = true;
  bool _isUpdating = false;
  String? _error;
  RiderLocationBroadcaster? _locationBroadcaster;

  @override
  void initState() {
    super.initState();
    _loadOrder(forceRefresh: true);
    _locationBroadcaster = RiderLocationBroadcaster(
      channelName: deliveryTrackingChannel(widget.orderId),
      statusProvider: () => _order?['status']?.toString(),
    );
    unawaited(_locationBroadcaster!.start());
  }

  @override
  void dispose() {
    unawaited(_locationBroadcaster?.stop());
    super.dispose();
  }

  Future<void> _loadOrder({bool forceRefresh = false}) async {
    try {
      final response = await ApiClient.get(
        '/orders/detail/${widget.orderId}',
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _order = Map<String, dynamic>.from(response as Map);
        _isLoading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ApiClient.userFacingError(error);
        _isLoading = false;
      });
    }
  }

  bool _isTerminalStatus(String status) {
    return status == 'COMPLETED' || status == 'CANCELLED' || status == 'REFUNDED';
  }

  String _actionLabel(String status, AppLocalizations l10n) {
    switch (status) {
      case 'IN_PROGRESS':
        return l10n.swipeToCompleteDelivery;
      case 'COMPLETED':
        return l10n.deliveryCompleted;
      case 'CANCELLED':
      case 'REFUNDED':
        return l10n.completedLabel;
      default:
        return l10n.swipeToStartDelivery;
    }
  }

  String _nextStatus(String status) {
    switch (status) {
      case 'IN_PROGRESS':
        return 'COMPLETED';
      case 'COMPLETED':
        return 'COMPLETED';
      default:
        return 'IN_PROGRESS';
    }
  }

  double _progressForStatus(String status) {
    switch (status) {
      case 'COMPLETED':
        return 1;
      case 'IN_PROGRESS':
        return 0.66;
      case 'DISPATCHED':
        return 0.24;
      default:
        return 0.12;
    }
  }

  Future<void> _advanceStatus() async {
    final order = _order;
    if (_isUpdating || order == null) return;
    final currentStatus =
        order['status']?.toString().toUpperCase() ?? 'DISPATCHED';
    final nextStatus = _nextStatus(currentStatus);
    if (nextStatus == currentStatus) return;

    setState(() => _isUpdating = true);
    try {
      await ApiClient.post('/pro/${widget.userId}/delivery-status', {
        'orderId': widget.orderId,
        'status': nextStatus,
      });
      await _loadOrder();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.deliveryStatusUpdated(_statusLabel(nextStatus, l10n)),
          ),
        ),
      );
      if (nextStatus == 'COMPLETED') {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.couldNotUpdateDelivery(ApiClient.userFacingError(error)),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  String _statusLabel(String status, AppLocalizations l10n) {
    switch (status.toUpperCase()) {
      case 'PENDING':
        return l10n.pending;
      case 'CONFIRMED':
        return l10n.confirmedStatus;
      case 'PROCESSING':
        return l10n.processingStatus;
      case 'DISPATCHED':
        return l10n.dispatchedStatus;
      case 'IN_PROGRESS':
        return l10n.inProgress;
      case 'COMPLETED':
        return l10n.completedLabel;
      default:
        return status.replaceAll('_', ' ');
    }
  }

  Map<String, dynamic>? _firstItemMetadata() {
    final items = _order?['items'] as List<dynamic>? ?? const [];
    if (items.isEmpty) return null;
    final first = items.first;
    if (first is! Map) return null;
    final metadata = first['metadata'];
    if (metadata is! Map) return null;
    return Map<String, dynamic>.from(metadata);
  }

  RideMapPoint? _mapPointFrom(
    dynamic raw, {
    required String fallbackLabel,
    required Color color,
    required IconData icon,
  }) {
    return rideMapPointFromJson(
      raw,
      fallbackLabel: fallbackLabel,
      color: color,
      icon: icon,
    );
  }

  double _distanceKm(Map<String, dynamic>? metadata) {
    final raw = metadata?['distanceKm'] ?? _order?['distanceKm'];
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw) ?? 4.5;
    return 4.5;
  }

  RideMapPoint _defaultPickup(String label) {
    return RideMapPoint(
      label: label,
      latitude: 11.5886,
      longitude: 43.1457,
      color: AppColors.success,
      icon: LucideIcons.store,
    );
  }

  RideMapPoint _pickupPoint({
    required String label,
    Map<String, dynamic>? metadata,
  }) {
    final fromMetadata = _mapPointFrom(
      metadata?['pickup'] ?? metadata?['pickupLocation'] ?? metadata?['store'],
      fallbackLabel: label,
      color: AppColors.success,
      icon: LucideIcons.store,
    );
    if (fromMetadata != null) return fromMetadata;
    final flattenedMetadata = _mapPointFrom(
      metadata,
      fallbackLabel: label,
      color: AppColors.success,
      icon: LucideIcons.store,
    );
    if (flattenedMetadata != null) return flattenedMetadata;
    return _defaultPickup(label);
  }

  RideMapPoint _destinationPoint({
    required RideMapPoint pickup,
    required String label,
    Map<String, dynamic>? metadata,
  }) {
    final fromMetadata = _mapPointFrom(
      metadata?['destination'] ??
          metadata?['deliveryLocation'] ??
          metadata?['dropoff'],
      fallbackLabel: label,
      color: AppColors.accent,
      icon: LucideIcons.mapPin,
    );
    if (fromMetadata != null) return fromMetadata;
    return estimateRideDestinationPoint(
      origin: pickup,
      distanceKm: _distanceKm(metadata),
      label: label,
      color: AppColors.accent,
      icon: LucideIcons.mapPin,
      bearingDegrees: 132,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final order = _order;
    final metadata = _firstItemMetadata();
    final items = (order?['items'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    final firstItem = items.isNotEmpty ? items.first : null;

    final status = order?['status']?.toString().toUpperCase() ?? 'DISPATCHED';
    final pickupTitle =
        order?['moduleName']?.toString() ??
        firstItem?['brand']?.toString() ??
        firstItem?['name']?.toString() ??
        l10n.pickupPointFallback;
    final destinationLabel =
        order?['deliveryLabel']?.toString() ??
        order?['address']?.toString() ??
        l10n.customerDestinationFallback;
    final customerName =
        order?['customerName']?.toString() ??
        metadata?['customerName']?.toString() ??
        l10n.customerLabel;
    final customerPhone =
        order?['customerPhone']?.toString() ??
        metadata?['customerPhone']?.toString() ??
        '';
    final customerUserId =
        order?['userId']?.toString() ??
        metadata?['customerUserId']?.toString() ??
        '';
    final lineCount = items.fold<int>(
      0,
      (sum, item) => sum + ((item['quantity'] as num?)?.toInt() ?? 0),
    );

    final pickupPoint = _pickupPoint(label: pickupTitle, metadata: metadata);
    final destinationPoint = _destinationPoint(
      pickup: pickupPoint,
      label: destinationLabel,
      metadata: metadata,
    );
    final driverPoint = interpolateRideMapPoint(
      from: pickupPoint,
      to: destinationPoint,
      progress: _progressForStatus(status),
      label: order?['deliveryAssignee'] is Map
          ? (order!['deliveryAssignee'] as Map)['name']?.toString() ??
                l10n.courierLabel
          : l10n.courierLabel,
      color: AppColors.ride,
      icon: LucideIcons.scooter,
    );
    final routeDetails = metadata?['routeDetails'] is Map
        ? RideRouteDetails.fromJson(
            Map<String, dynamic>.from(metadata!['routeDetails'] as Map),
          )
        : null;
    final eta =
        order?['deliveryEta']?.toString() ??
        metadata?['durationLabel']?.toString() ??
        routeDetails?.durationLabel ??
        l10n.etaUnavailable;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.46,
                width: double.infinity,
                child: RideRoutePreview(
                  title: l10n.deliveryRouteTitle,
                  pickup: pickupPoint,
                  destination: destinationPoint,
                  driver: _isLoading ? null : driverPoint,
                  badgeLabel: _isLoading ? null : eta,
                  routePolyline: routeDetails?.polylinePoints,
                  overlayStatusIcon: _isLoading
                      ? LucideIcons.truck
                      : _error != null
                      ? LucideIcons.circleAlert
                      : null,
                  overlayStatusMessage: _isLoading
                      ? l10n.loadingAssignedDelivery
                      : _error,
                  actionLabel: l10n.openMapAction,
                  onActionTap: () => openRideRouteInMaps(
                    context,
                    pickupLabel: pickupTitle,
                    destinationLabel: destinationLabel,
                    pickupPoint: pickupPoint,
                    destinationPoint: destinationPoint,
                  ),
                  height: MediaQuery.of(context).size.height * 0.46,
                ),
              ),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                                      ),
                  child: SafeArea(
                    top: false,
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: AppColors.lightGrey,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(customerName, style: AppTextStyles.h4),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.food.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    status.replaceAll('_', ' '),
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: AppColors.food,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.extraLightGrey,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Icon(
                                            LucideIcons.store,
                                            color: AppColors.success,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              pickupTitle,
                                              style: AppTextStyles.labelMedium,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Icon(
                                            LucideIcons.mapPin,
                                            color: AppColors.accent,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              destinationLabel,
                                              style: AppTextStyles.labelMedium,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.extraLightGrey,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: AppColors.food.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: const Icon(
                                          LucideIcons.package,
                                          color: AppColors.food,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              l10n.orderNumberLabel(
                                                widget.orderId.substring(
                                                  widget.orderId.length > 6
                                                      ? widget.orderId.length -
                                                            6
                                                      : 0,
                                                ),
                                              ),
                                              style: AppTextStyles.labelLarge,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              l10n.itemsCountEta(
                                                lineCount,
                                                eta,
                                              ),
                                              style: AppTextStyles.caption,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: customerPhone.isEmpty
                                            ? null
                                            : () => launchPhoneCall(
                                                context,
                                                customerPhone,
                                              ),
                                        icon: const Icon(LucideIcons.phone),
                                        label: Text(l10n.callCustomerAction),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: customerUserId.isEmpty
                                            ? null
                                            : () => openProConversation(
                                                context,
                                                customerUserId: customerUserId,
                                                participantUserId:
                                                    widget.userId,
                                                moduleType:
                                                    (order?['moduleType']
                                                                ?.toString() ??
                                                            'FOOD')
                                                        .toUpperCase(),
                                                entityType: 'DELIVERY',
                                                entityId: widget.orderId,
                                                title: pickupTitle,
                                                subtitle:
                                                    l10n.deliveryInProgress,
                                                accentColor: '#3BAA5C',
                                                metadata: {
                                                  'orderId': widget.orderId,
                                                  'customerPhone':
                                                      customerPhone,
                                                },
                                              ),
                                        icon: const Icon(
                                          LucideIcons.messageSquare,
                                        ),
                                        label: Text(l10n.messageAction),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 28),
                                if (_isUpdating)
                                  const Center(
                                    child: SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                  )
                                else if (!_isTerminalStatus(status))
                                  SwipeableButton(
                                    label: _actionLabel(status, l10n),
                                    baseColor: AppColors.ride,
                                    onSwipe: _advanceStatus,
                                  ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            top: 50,
            left: 20,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                                  ),
                child: const Icon(LucideIcons.chevronLeft, size: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
