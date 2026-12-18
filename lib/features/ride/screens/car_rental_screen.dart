import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../services/car_rental_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

// ─── Color palette for the rental module ──────────────────────────────────
// Using a dark teal/slate palette distinct from ride (AppColors.ride = green)
const _rentalPrimary = AppColors.primary; // brand green
const _rentalAccent = AppColors.primaryLight; // light green accent
const _rentalBg = AppColors.background; // app background

class CarRentalScreen extends StatefulWidget {
  const CarRentalScreen({super.key});

  @override
  State<CarRentalScreen> createState() => _CarRentalScreenState();
}

class _CarRentalScreenState extends State<CarRentalScreen> {
  List<CarRentalCar> _cars = [];
  List<String> _types = [];
  String? _selectedType;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final cars = await CarRentalService.fetchCars(type: _selectedType);
    if (!mounted) return;
    final types = [
      'All',
      ...{...cars.map((c) => c.type)},
    ];
    setState(() {
      _cars = cars;
      if (_types.isEmpty) _types = types;
      _isLoading = false;
    });
  }

  List<CarRentalCar> get _filtered {
    if (_selectedType == null || _selectedType == 'All') return _cars;
    return _cars.where((c) => c.type == _selectedType).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _rentalBg,
      body: CustomScrollView(
        slivers: [
          _RentalAppBar(),
          SliverToBoxAdapter(child: _buildTypeFilter()),
          SliverToBoxAdapter(child: _buildStats()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
            sliver: _isLoading
                ? SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: AppShimmer(
                          child: ShimmerBlock(
                            width: double.infinity,
                            height: 200,
                            radius: 20,
                          ),
                        ),
                      ),
                      childCount: 4,
                    ),
                  )
                : SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final car = _filtered[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _CarCard(
                          car: car,
                          onTap: () =>
                              context.push('/car-rental/${car.id}', extra: car),
                        ),
                      );
                    }, childCount: _filtered.length),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeFilter() {
    if (_types.isEmpty) return const SizedBox.shrink();
    final filters = ['All', ..._types.where((t) => t != 'All')];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final type = filters[index];
          final selected = type == 'All'
              ? (_selectedType == null || _selectedType == 'All')
              : _selectedType == type;
          return GestureDetector(
            onTap: () {
              setState(() => _selectedType = type == 'All' ? null : type);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? _rentalPrimary : AppColors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                type,
                style: AppTextStyles.labelMedium.copyWith(
                  color: selected ? AppColors.white : AppColors.grey,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStats() {
    final available = _filtered.where((c) => c.available).length;
    final minPrice = _filtered.isEmpty
        ? 0.0
        : _filtered.map((c) => c.pricePerDay).reduce((a, b) => a < b ? a : b);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Text(
            '$available cars available',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
          ),
          const Spacer(),
          if (_filtered.isNotEmpty)
            Text(
              'From DJF ${minPrice.toStringAsFixed(0)}/day',
              style: AppTextStyles.labelMedium.copyWith(color: _rentalPrimary),
            ),
        ],
      ),
    );
  }
}

// ─── Sliver App Bar ────────────────────────────────────────────────────────

class _RentalAppBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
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
          onPressed: () => context.canPop() ? context.pop() : context.go('/ride'),
        ),
      ),
      title: Text('Car Rental', style: AppTextStyles.h4.copyWith(color: AppColors.dark)),
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, color: AppColors.border),
      ),
    );
  }
}

// ─── Car Card ─────────────────────────────────────────────────────────────

class _CarCard extends StatelessWidget {
  final CarRentalCar car;
  final VoidCallback onTap;

  const _CarCard({required this.car, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image / placeholder
            _CarImageSection(car: car),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name + badge row
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(car.name, style: AppTextStyles.h4),
                            const SizedBox(height: 2),
                            Text(
                              '${car.year != null ? '${car.year} · ' : ''}${car.type}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.mediumGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (car.badge != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _rentalAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            car.badge!,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: _rentalPrimary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Specs row
                  Row(
                    children: [
                      _SpecChip(
                        icon: LucideIcons.users,
                        label: '${car.seats} seats',
                      ),
                      const SizedBox(width: 8),
                      _SpecChip(
                        icon: LucideIcons.settings,
                        label: car.transmission,
                      ),
                      const SizedBox(width: 8),
                      _SpecChip(icon: LucideIcons.fuel, label: car.fuelType),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Price + CTA
                  Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DJF ${car.pricePerDay.toStringAsFixed(0)}',
                            style: AppTextStyles.h3.copyWith(
                              color: _rentalPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '/ day',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.grey,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Book Now',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: Colors.white,
                          ),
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
  }
}

class _CarImageSection extends StatelessWidget {
  final CarRentalCar car;

  const _CarImageSection({required this.car});

  IconData get _icon {
    switch (car.type.toLowerCase()) {
      case 'suv':
        return LucideIcons.bus;
      case 'van':
        return LucideIcons.busFront;
      case 'premium':
        return LucideIcons.carTaxiFront;
      default:
        return LucideIcons.car;
    }
  }

  Color get _typeColor {
    switch (car.type.toLowerCase()) {
      case 'suv':
        return AppColors.ride;
      case 'van':
        return AppColors.homeServices;
      case 'premium':
        return AppColors.primaryDark;
      default:
        return _rentalPrimary;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (car.imageUrl != null && car.imageUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: Image.network(
          car.imageUrl!,
          height: 180,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(),
        ),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      height: 160,
      decoration: const BoxDecoration(
        color: AppColors.primarySurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Center(
        child: Icon(_icon, size: 72, color: _typeColor.withValues(alpha: 0.35)),
      ),
    );
  }
}

class _SpecChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _SpecChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primarySurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _rentalPrimary),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(color: _rentalPrimary),
          ),
        ],
      ),
    );
  }
}
