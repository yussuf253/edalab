import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';

/// Driver offers shown after a ride is requested.
///
/// DEMO ONLY: the backend has no driver-offer or assignment endpoint yet, so
/// these offers are sample data. The screen shows a clear Demo label. Accepting
/// an offer continues to the live tracking screen; declining removes the card.
class RideAvailableDriverScreen extends StatefulWidget {
  const RideAvailableDriverScreen({
    super.key,
    required this.rideId,
    this.rideData,
  });

  final String rideId;
  final Map<String, dynamic>? rideData;

  @override
  State<RideAvailableDriverScreen> createState() =>
      _RideAvailableDriverScreenState();
}

class _RideAvailableDriverScreenState extends State<RideAvailableDriverScreen> {
  late final List<_DriverOffer> _offers;

  @override
  void initState() {
    super.initState();
    final ride = widget.rideData ?? const <String, dynamic>{};
    final fare = (ride['total'] as num?)?.toDouble();
    final vehicle =
        ride['vehicle']?.toString() ??
        ride['vehicleName']?.toString() ??
        'Standard Bike';
    final baseFare = fare == null || fare <= 0 ? 340.0 : fare;
    _offers = [
      _DriverOffer(
        name: 'Satabdi Gautam',
        rating: '5',
        rides: 25,
        vehicle: vehicle,
        fare: baseFare,
        distanceKm: '0.02',
        secondsLeft: 30,
      ),
      _DriverOffer(
        name: 'Abhiyan KC',
        rating: '5',
        rides: 25,
        vehicle: vehicle,
        fare: baseFare,
        distanceKm: '0.02',
        secondsLeft: 20,
      ),
      _DriverOffer(
        name: 'Aashish Dheke',
        rating: '5',
        rides: 25,
        vehicle: vehicle,
        fare: baseFare > 20 ? baseFare - 20 : baseFare,
        distanceKm: '0.02',
        secondsLeft: 10,
      ),
    ];
  }

  void _accept(_DriverOffer offer) {
    final ride = widget.rideData;
    final extra = <String, dynamic>{
      ...?ride,
      'id': ride?['id'] ?? widget.rideId,
      if (ride?['driverName'] == null) 'driverName': offer.name,
      if (ride?['vehicle'] == null && ride?['vehicleName'] == null)
        'vehicle': offer.vehicle,
      'driverUserId': ride?['driverUserId'] ?? 'offer-${offer.name}',
    };
    context.go('/ride/tracking/${widget.rideId}', extra: extra);
  }

  void _decline(_DriverOffer offer) {
    setState(() => _offers.remove(offer));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: IconButton(
            icon: const Icon(LucideIcons.x, size: 20),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.tile,
              foregroundColor: AppColors.dark,
              shape: const CircleBorder(),
            ),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/ride');
              }
            },
          ),
        ),
        title: Text(
          'Available Driver',
          style: AppTextStyles.h3.copyWith(fontSize: 18, letterSpacing: -0.3),
        ),
      ),
      body: Column(
        children: [
          const _DemoNotice(
            text:
                'Demo driver offers. Live driver assignment is not connected yet.',
          ),
          Expanded(
            child: _offers.isEmpty
                ? _EmptyOffers(onBack: () => context.go('/ride'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    itemCount: _offers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final offer = _offers[index];
                      return _DriverOfferCard(
                        offer: offer,
                        onAccept: () => _accept(offer),
                        onDecline: () => _decline(offer),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Clear banner shown on screens that use sample data.
class _DemoNotice extends StatelessWidget {
  const _DemoNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.info, size: 16, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.dark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverOffer {
  const _DriverOffer({
    required this.name,
    required this.rating,
    required this.rides,
    required this.vehicle,
    required this.fare,
    required this.distanceKm,
    required this.secondsLeft,
  });

  final String name;
  final String rating;
  final int rides;
  final String vehicle;
  final double fare;
  final String distanceKm;
  final int secondsLeft;
}

class _DriverOfferCard extends StatelessWidget {
  const _DriverOfferCard({
    required this.offer,
    required this.onAccept,
    required this.onDecline,
  });

  final _DriverOffer offer;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final progress = (offer.secondsLeft / 30).clamp(0.1, 1.0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  color: AppColors.tile,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.user,
                  color: AppColors.grey,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            offer.name,
                            style: AppTextStyles.labelLarge.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'DJF ${offer.fare.toStringAsFixed(0)}',
                          style: AppTextStyles.labelLarge.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.dark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            offer.vehicle,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.grey,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${offer.distanceKm} Km away',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.grey,
                            fontSize: 11,
                          ),
                        ),
                      ],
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
                          '${offer.rating} (${offer.rides} rides)',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.grey,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Accept within: ',
                  style: AppTextStyles.caption.copyWith(color: AppColors.grey),
                ),
                TextSpan(
                  text: '${offer.secondsLeft} sec',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.dark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress.toDouble(),
              minHeight: 4,
              backgroundColor: AppColors.lightGrey,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onDecline,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    foregroundColor: AppColors.dark,
                    side: const BorderSide(color: AppColors.lightGrey),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: onAccept,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyOffers extends StatelessWidget {
  const _EmptyOffers({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                color: AppColors.tile,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.carTaxiFront,
                size: 36,
                color: AppColors.grey,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No more drivers nearby',
              style: AppTextStyles.h4,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'All offers were declined. Go back and request a ride again.',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onBack,
              child: const Text('Back to Ride'),
            ),
          ],
        ),
      ),
    );
  }
}
