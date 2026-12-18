import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/network/api_client.dart';

/// Ride Completed screen: trip summary, fare and payment options with a Pay
/// button. Opened from tracking once a ride is completed, or from ride order
/// cards.
///
/// DEMO ONLY: the backend has no ride payment endpoint yet, so the Pay button
/// does not charge or save a payment. The screen shows a clear Demo label.
class RideCompletedScreen extends StatefulWidget {
  const RideCompletedScreen({super.key, required this.rideId, this.rideData});

  final String rideId;
  final Map<String, dynamic>? rideData;

  @override
  State<RideCompletedScreen> createState() => _RideCompletedScreenState();
}

class _RideCompletedScreenState extends State<RideCompletedScreen> {
  Map<String, dynamic>? _ride;
  bool _isLoading = false;
  bool _isPaying = false;
  String _selectedPayment = 'Cash Payment';

  static const _paymentOptions = <_PaymentOption>[
    _PaymentOption('Cash Payment', 'Cash', AppColors.primary, Icons.payments),
    _PaymentOption('Esewa', 'e', AppColors.secondary, null),
    _PaymentOption('Khalti', 'K', AppColors.doctor, null),
    _PaymentOption('IME Pay', 'IME', AppColors.homeServices, null),
  ];

  @override
  void initState() {
    super.initState();
    _ride = widget.rideData;
    if (_ride == null) {
      _loadRide();
    }
  }

  Future<void> _loadRide() async {
    setState(() => _isLoading = true);
    try {
      final response = await ApiClient.get('/rides/${widget.rideId}');
      if (!mounted) return;
      setState(() {
        _ride = Map<String, dynamic>.from(response as Map);
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pay(double fare) async {
    if (_isPaying) return;
    setState(() => _isPaying = true);
    // DEMO ONLY: no payment endpoint exists yet, so nothing is charged or
    // saved. Show a clear message instead of a fake success.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    setState(() => _isPaying = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Demo only: $_selectedPayment was not charged or saved.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    context.go('/ride');
  }

  @override
  Widget build(BuildContext context) {
    final ride = _ride;
    final pickup =
        ride?['pickup']?.toString() ??
        ride?['pickupLabel']?.toString() ??
        'Pickup point';
    final destination =
        ride?['destination']?.toString() ??
        ride?['dropoffLabel']?.toString() ??
        'Drop-off point';
    final driverName =
        ride?['driverName']?.toString() ??
        ride?['driver']?.toString() ??
        'Assigned Driver';
    final vehicle =
        ride?['vehicle']?.toString() ??
        ride?['vehicleName']?.toString() ??
        'Standard Bike';
    final fare =
        (ride?['total'] as num?)?.toDouble() ??
        (ride?['estimatedFare'] as num?)?.toDouble() ??
        (ride?['fare'] as num?)?.toDouble() ??
        340;
    final dateLabel =
        ride?['createdAt']?.toString() ??
        ride?['date']?.toString() ??
        'Completed just now';
    final status = ride?['status']?.toString().toLowerCase() ?? 'completed';
    final isCompleted = status.contains('completed');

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
            icon: const Icon(LucideIcons.chevronLeft, size: 20),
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
          isCompleted ? 'Ride Completed' : 'Ride Details',
          style: AppTextStyles.h3.copyWith(fontSize: 18, letterSpacing: -0.3),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warningLight,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.info,
                                size: 16,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Demo payment. No charge is made and payment is not saved yet.',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.dark,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Trip ID: ',
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.grey,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      widget.rideId,
                                      style: AppTextStyles.labelMedium,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    dateLabel,
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.grey,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _RouteLine(
                                color: AppColors.dark,
                                icon: LucideIcons.circleDot,
                                label: 'Pickup point',
                                value: pickup,
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 9),
                                child: Container(
                                  width: 1.5,
                                  height: 16,
                                  color: AppColors.lightGrey,
                                ),
                              ),
                              _RouteLine(
                                color: AppColors.primary,
                                icon: LucideIcons.mapPin,
                                label: 'Drop-off point',
                                value: destination,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _Card(
                          child: Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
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
                                    Text(
                                      driverName,
                                      style: AppTextStyles.labelLarge.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'DJF ${fare.toStringAsFixed(0)}',
                                      style: AppTextStyles.labelMedium.copyWith(
                                        color: AppColors.dark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      vehicle,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.grey,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Payment Options', style: AppTextStyles.h4),
                              const SizedBox(height: 8),
                              for (final option in _paymentOptions)
                                _PaymentRow(
                                  option: option,
                                  selected: _selectedPayment == option.name,
                                  onTap: () => setState(
                                    () => _selectedPayment = option.name,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    12 + MediaQuery.of(context).padding.bottom,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: ElevatedButton(
                    onPressed: _isPaying ? null : () => _pay(fare),
                    child: _isPaying
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : Text(
                            'Pay DJF ${fare.toStringAsFixed(0)} (Demo)',
                            style: AppTextStyles.labelLarge.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _PaymentOption {
  const _PaymentOption(this.name, this.badge, this.color, this.icon);

  final String name;
  final String badge;
  final Color color;
  final IconData? icon;
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _RouteLine extends StatelessWidget {
  const _RouteLine({
    required this.color,
    required this.icon,
    required this.label,
    required this.value,
  });

  final Color color;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 20,
          height: 20,
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.grey,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTextStyles.labelMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _PaymentOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: option.color,
                borderRadius: BorderRadius.circular(8),
              ),
              child: option.icon != null
                  ? Icon(option.icon, color: AppColors.white, size: 18)
                  : Text(
                      option.badge,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: option.badge.length > 1 ? 8.5 : 13,
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                option.name,
                style: AppTextStyles.labelMedium.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.lightGrey,
                  width: selected ? 5 : 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
