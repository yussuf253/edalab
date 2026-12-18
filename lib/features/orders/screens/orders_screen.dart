import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_shimmer.dart';
import '../../../core/widgets/module_screen_app_bar.dart';
import '../../../core/providers/providers.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/money_format.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

String _canonicalOrderModuleType(String? moduleType) {
  final normalized = (moduleType ?? '').toUpperCase();
  if (normalized == 'HOUSE_HELP') return 'HOME_SERVICES';
  return normalized;
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<dynamic> _allOrders = [];
  bool _isLoading = true;
  String? _error;
  String _selectedModule = 'ALL';

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  Future<void> _fetchOrders() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) {
      setState(() {
        _allOrders = [];
        _isLoading = false;
        _error = null;
      });
      return;
    }

    try {
      final results = await Future.wait<Map<String, dynamic>>([
        _loadHistoryList('/orders/$userId'),
        _loadHistoryList('/appointments/$userId'),
        _loadHistoryList('/rides/user/$userId'),
      ]);
      final orders = _normalizeOrders(results[0]['data']);
      final appointments = _normalizeAppointments(results[1]['data']);
      final rides = _normalizeRides(results[2]['data']);
      final data = [...orders, ...appointments, ...rides]
        ..sort((a, b) {
          final aDate =
              DateTime.tryParse(a['createdAt']?.toString() ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final bDate =
              DateTime.tryParse(b['createdAt']?.toString() ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });
      final hasLiveResponse = results.any((result) => result['ok'] == true);

      setState(() {
        _allOrders = hasLiveResponse ? data : [];
        _isLoading = false;
        _error = null;
      });
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'orders',
          'entity_type': 'order',
          'result_count': _allOrders.length,
          'source': hasLiveResponse ? 'remote' : 'fallback_empty',
        },
      );
    } catch (e) {
      setState(() {
        _allOrders = [];
        _isLoading = false;
        _error = null;
      });
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'orders',
          'entity_type': 'order',
          'result_count': 0,
          'source': 'error',
        },
      );
    }
  }

  Future<Map<String, dynamic>> _loadHistoryList(String endpoint) async {
    try {
      final data = await ApiClient.get(endpoint);
      return {'ok': true, 'data': data};
    } catch (_) {
      return {'ok': false, 'data': const []};
    }
  }

  List<Map<String, dynamic>> _normalizeOrders(dynamic value) {
    if (value is! List) return const [];
    return value
        .map<Map<String, dynamic>>((entry) {
          final order = Map<String, dynamic>.from(entry as Map);
          final rawModuleType =
              order['moduleType']?.toString().toUpperCase() ?? 'ORDER';
          final moduleType = _canonicalOrderModuleType(rawModuleType);
          final items = (order['items'] as List? ?? const [])
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
          final firstItem = items.isNotEmpty ? items.first : null;
          return {
            ...order,
            'rawModuleType': rawModuleType,
            'moduleType': moduleType,
            'moduleName':
                order['moduleName']?.toString() ??
                firstItem?['brand']?.toString() ??
                firstItem?['name']?.toString() ??
                moduleType,
            'trackingRoute':
                order['trackingRoute']?.toString() ??
                _defaultTrackingRoute(rawModuleType, order['id']?.toString()),
          };
        })
        .where((order) => order['moduleType'] != 'GROCERY')
        .toList();
  }

  List<Map<String, dynamic>> _normalizeAppointments(dynamic value) {
    if (value is! List) return const [];
    return value.map<Map<String, dynamic>>((entry) {
      final appointment = Map<String, dynamic>.from(entry as Map);
      return {
        'id': appointment['id'],
        'moduleType': 'DOCTOR',
        'moduleName':
            appointment['doctorName']?.toString() ??
            'orders.group_appointments',
        'status': appointment['status']?.toString().toUpperCase() ?? 'UPCOMING',
        'total': appointment['fee'] ?? 0,
        'createdAt':
            appointment['createdAt']?.toString() ??
            appointment['date']?.toString() ??
            DateTime.now().toIso8601String(),
        'updatedAt':
            appointment['updatedAt']?.toString() ??
            appointment['date']?.toString() ??
            DateTime.now().toIso8601String(),
        'trackingRoute': '/doctor/appointments',
        'items': [
          {
            'name':
                appointment['typeLabel']?.toString() ??
                appointment['type']?.toString() ??
                'orders.consultation',
            'quantity': 1,
            'metadata': {
              'doctorId': appointment['doctorId'],
              'date': appointment['date'],
              'timeSlot': appointment['timeSlot'],
            },
          },
        ],
      };
    }).toList();
  }

  List<Map<String, dynamic>> _normalizeRides(dynamic value) {
    if (value is! List) return const [];
    return value.map<Map<String, dynamic>>((entry) {
      final ride = Map<String, dynamic>.from(entry as Map);
      return {
        'id': ride['id'],
        'moduleType': 'RIDE',
        'moduleName': ride['rideCategory'] is Map
            ? Map<String, dynamic>.from(ride['rideCategory'] as Map)['name']
            : ride['vehicle']?.toString() ?? 'orders.ride',
        'status': ride['status']?.toString().toUpperCase() ?? 'REQUESTED',
        'total': ride['total'] ?? 0,
        'createdAt':
            ride['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
        'updatedAt':
            ride['updatedAt']?.toString() ?? DateTime.now().toIso8601String(),
        'trackingRoute':
            [
              'COMPLETED',
              'CANCELLED',
            ].contains(ride['status']?.toString().toUpperCase())
            ? null
            : '/ride/tracking/${ride['id']}',
        'items': [
          {
            'name':
                ride['vehicle']?.toString() ??
                ride['moduleName']?.toString() ??
                'Ride',
            'quantity': 1,
            'metadata': {
              'pickup': ride['pickup'],
              'destination': ride['destination'],
            },
          },
        ],
      };
    }).toList();
  }

  String? _defaultTrackingRoute(String moduleType, String? id) {
    if (id == null || id.isEmpty) return null;
    switch (moduleType) {
      case 'HOME_SERVICES':
      case 'HOUSE_HELP':
        return '/home-services/booking/$id';
      case 'SHOPPING':
        return '/shopping/order/$id';
      case 'HOTEL':
        return '/hotel/order/$id';
      case 'PHARMACY':
        return '/pharmacy/order/$id';
      case 'LAUNDRY':
        return '/laundry/tracking/$id';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final moduleProvider = context.watch<ModuleProvider>();
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: ModuleScreenAppBar(
          title: l10n.t('orders.title'),
          showBack: false,
        ),
        body: const OrdersShimmer(),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: ModuleScreenAppBar(
          title: l10n.t('orders.title'),
          showBack: false,
        ),
        body: Center(
          child: Text(
            _error!,
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error),
          ),
        ),
      );
    }

    final enabledOrders = _allOrders.where((entry) {
      final order = entry as Map;
      final module = _canonicalOrderModuleType(order['moduleType']?.toString());
      return moduleProvider.isEnabled(module);
    }).toList();
    final availableModules = _availableModules(enabledOrders);
    if (!availableModules.contains(_selectedModule)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _selectedModule = 'ALL');
      });
    }

    final filteredOrders = _selectedModule == 'ALL'
        ? enabledOrders
        : enabledOrders
              .where(
                (entry) =>
                    _canonicalOrderModuleType(
                      (entry as Map)['moduleType']?.toString(),
                    ) ==
                    _selectedModule,
              )
              .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: Text(
          l10n.t('orders.title'),
          style: AppTextStyles.h3.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
      ),
      body: Column(
        children: [
          _ModuleTabs(
            selectedModule: _selectedModule,
            modules: availableModules,
            onSelected: (value) {
              setState(() => _selectedModule = value);
              AnalyticsService.instance.track(
                AnalyticsEvents.filterApplied,
                properties: {
                  'module': 'orders',
                  'filter_type': 'module',
                  'filter_value': value,
                },
              );
            },
          ),
          Expanded(
            child: _OrderList(
              orders: filteredOrders,
              selectedModule: _selectedModule,
            ),
          ),
        ],
      ),
    );
  }

  List<String> _availableModules(List<dynamic> orders) {
    const moduleOrder = [
      'RIDE',
      'PARCEL',
      'FOOD',
      'GROCERY',
      'SHOPPING',
      'PHARMACY',
      'DOCTOR',
      'HOME_SERVICES',
      'HOUSE_HELP',
      'HOTEL',
      'LAUNDRY',
    ];
    final modules = orders
        .map(
          (entry) => _canonicalOrderModuleType(
            (entry as Map)['moduleType']?.toString(),
          ),
        )
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) {
        final ai = moduleOrder.indexOf(a);
        final bi = moduleOrder.indexOf(b);
        return (ai < 0 ? 99 : ai).compareTo(bi < 0 ? 99 : bi);
      });
    return ['ALL', ...modules];
  }
}

class _OrderList extends StatelessWidget {
  final List<dynamic> orders;
  final String selectedModule;

  const _OrderList({required this.orders, required this.selectedModule});

  IconData _getIcon(String mod) {
    switch (mod) {
      case 'FOOD':
        return LucideIcons.utensilsCrossed;
      case 'LAUNDRY':
        return LucideIcons.washingMachine;
      case 'SHOPPING':
        return LucideIcons.shoppingBag;
      case 'HOTEL':
        return LucideIcons.hotel;
      case 'DOCTOR':
        return LucideIcons.briefcaseMedical;
      case 'PHARMACY':
        return LucideIcons.pill;
      case 'GROCERY':
        return LucideIcons.shoppingCart;
      case 'RIDE':
        return LucideIcons.car;
      case 'HOME_SERVICES':
      case 'HOUSE_HELP':
        return LucideIcons.hammer;
      default:
        return LucideIcons.receiptText;
    }
  }

  Color _getColor(String mod) {
    switch (mod) {
      case 'FOOD':
        return AppColors.food;
      case 'LAUNDRY':
        return AppColors.laundry;
      case 'SHOPPING':
        return AppColors.shopping;
      case 'HOTEL':
        return AppColors.hotel;
      case 'DOCTOR':
        return AppColors.doctor;
      case 'PHARMACY':
        return AppColors.pharmacy;
      case 'GROCERY':
        return AppColors.grocery;
      case 'RIDE':
        return AppColors.ride;
      case 'HOME_SERVICES':
      case 'HOUSE_HELP':
        return AppColors.homeServices;
      default:
        return AppColors.primary;
    }
  }

  String _getGroupLabel(String mod) {
    switch (mod) {
      case 'DOCTOR':
        return 'orders.group_appointments';
      case 'HOME_SERVICES':
      case 'HOUSE_HELP':
        return 'orders.group_home_services';
      case 'RIDE':
        return 'orders.group_rides';
      case 'FOOD':
        return 'orders.group_food';
      case 'SHOPPING':
        return 'orders.group_shopping';
      case 'GROCERY':
        return 'orders.group_grocery';
      case 'PHARMACY':
        return 'orders.group_pharmacy';
      case 'HOTEL':
        return 'orders.group_hotels';
      case 'LAUNDRY':
        return 'orders.group_laundry';
      default:
        return 'orders.group_other';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'COMPLETED':
      case 'CHECKED_OUT':
        return AppColors.success;
      case 'CANCELLED':
      case 'REFUNDED':
      case 'NO_SHOW':
        return AppColors.error;
      case 'UPCOMING':
      case 'PENDING':
      case 'CONFIRMED':
      case 'REQUESTED':
      case 'ACCEPTED':
      case 'IN_PROGRESS':
      case 'DRIVER_ARRIVING':
      case 'PROCESSING':
      case 'DISPATCHED':
      case 'SCHEDULED':
      case 'PICKED_UP':
      case 'CLEANING':
      case 'OUT_FOR_DELIVERY':
      case 'CHECKED_IN':
      default:
        return AppColors.warning;
    }
  }

  bool _isCompleted(String status) =>
      status == 'COMPLETED' || status == 'CHECKED_OUT';

  bool _isCancelledStatus(String status) =>
      status == 'CANCELLED' ||
      status == 'REFUNDED' ||
      status == 'NO_SHOW';

  String _statusLabel(String status, AppLocalizations l10n) {
    if (_isCompleted(status)) return l10n.t('orders.completed');
    if (_isCancelledStatus(status)) return l10n.t('orders.cancelled');
    return l10n.t('orders.status_ongoing');
  }

  IconData _statusIcon(String status) {
    if (_isCompleted(status)) return LucideIcons.circleCheck;
    if (_isCancelledStatus(status)) return LucideIcons.circleX;
    return LucideIcons.clock;
  }

  String _formatDateTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw;
    return DateFormat('MMM d, yyyy, h:mm a').format(parsed);
  }

  String _displayTitle(Map<String, dynamic> order) {
    final module = _canonicalOrderModuleType(order['moduleType']?.toString());
    final items = (order['items'] as List? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    final firstItem = items.isNotEmpty ? items.first : null;
    final metadata = firstItem?['metadata'] is Map
        ? Map<String, dynamic>.from(firstItem!['metadata'] as Map)
        : <String, dynamic>{};

    if (module == 'DOCTOR') {
      return order['moduleName']?.toString() ?? 'orders.doctor_appointment';
    }
    if (module == 'HOME_SERVICES') {
      return metadata['serviceName']?.toString() ??
          firstItem?['name']?.toString() ??
          order['moduleName']?.toString() ??
          'orders.home_service';
    }
    if (module == 'RIDE') {
      return order['moduleName']?.toString() ?? 'orders.ride';
    }

    return firstItem?['name']?.toString() ??
        order['moduleName']?.toString() ??
        'orders.order';
  }

  String _displaySubtitle(Map<String, dynamic> order) {
    final module = _canonicalOrderModuleType(order['moduleType']?.toString());
    final items = (order['items'] as List? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    final firstItem = items.isNotEmpty ? items.first : null;
    final metadata = firstItem?['metadata'] is Map
        ? Map<String, dynamic>.from(firstItem!['metadata'] as Map)
        : <String, dynamic>{};

    if (module == 'DOCTOR') {
      final type = firstItem?['name']?.toString() ?? 'orders.consultation';
      final date = _formatDate(metadata['date']?.toString());
      final time = _formatTime(metadata['timeSlot']?.toString());
      return [
        type,
        date,
        time,
      ].where((part) => part.trim().isNotEmpty).join(' • ');
    }
    if (module == 'HOME_SERVICES') {
      final provider =
          firstItem?['brand']?.toString() ??
          order['moduleName']?.toString() ??
          'orders.service_provider';
      final date = _formatDate(metadata['scheduledDate']?.toString());
      return [
        provider,
        date,
      ].where((part) => part.trim().isNotEmpty).join(' • ');
    }
    if (module == 'RIDE') {
      final pickup = metadata['pickup']?.toString() ?? '';
      final destination = metadata['destination']?.toString() ?? '';
      if (pickup.isNotEmpty || destination.isNotEmpty) {
        return '$pickup → $destination'.trim();
      }
      return order['moduleName']?.toString() ?? 'orders.ride_details';
    }

    final quantity = items.fold<int>(
      0,
      (sum, item) => sum + ((item['quantity'] as num?)?.toInt() ?? 0),
    );
    final brand =
        firstItem?['brand']?.toString() ??
        order['moduleName']?.toString() ??
        '';
    final quantityLabel = quantity > 0
        ? 'orders.item_count|$quantity|${quantity == 1 ? '' : 's'}'
        : '';
    return [
      brand,
      quantityLabel,
    ].where((part) => part.trim().isNotEmpty).join(' • ');
  }

  String _actionLabel(Map<String, dynamic> order) {
    final module = _canonicalOrderModuleType(order['moduleType']?.toString());
    final trackingRoute = order['trackingRoute']?.toString();
    if (trackingRoute != null && trackingRoute.isNotEmpty) {
      if (module == 'DOCTOR' || module == 'HOME_SERVICES') {
        return 'orders.open';
      }
      return module == 'RIDE' ? 'orders.track_ride' : 'orders.track';
    }
    return 'orders.details';
  }

  (String, String) _pickupPoints(Map<String, dynamic> order) {
    final items = (order['items'] as List? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    final firstItem = items.isNotEmpty ? items.first : null;
    final metadata = firstItem?['metadata'] is Map
        ? Map<String, dynamic>.from(firstItem!['metadata'] as Map)
        : <String, dynamic>{};
    return (
      metadata['pickup']?.toString() ?? '',
      metadata['destination']?.toString() ?? '',
    );
  }

  String? _rebookRoute(String module) {
    switch (module) {
      case 'RIDE':
        return '/ride';
      case 'FOOD':
        return '/food';
      case 'GROCERY':
        return '/grocery';
      case 'SHOPPING':
        return '/shopping';
      case 'PHARMACY':
        return '/pharmacy';
      case 'HOTEL':
        return '/hotel';
      case 'LAUNDRY':
        return '/laundry';
      case 'DOCTOR':
        return '/doctor';
      case 'PARCEL':
        return '/parcel';
      case 'HOME_SERVICES':
      case 'HOUSE_HELP':
        return '/home-services';
      default:
        return null;
    }
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw;
    return DateFormat('dd MMM').format(parsed);
  }

  String _formatTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final normalized = raw.trim();
    final parsedDateTime = DateTime.tryParse(normalized);
    if (parsedDateTime != null) {
      return DateFormat('HH:mm').format(parsedDateTime);
    }

    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(normalized);
    if (match != null) {
      final hour = int.tryParse(match.group(1)!);
      final minute = int.tryParse(match.group(2)!);
      if (hour != null && minute != null) {
        final dt = DateTime(2026, 1, 1, hour, minute);
        return DateFormat('HH:mm').format(dt);
      }
    }
    return normalized;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (orders.isEmpty) {
      return _OrdersEmpty(
        icon: selectedModule == 'ALL'
            ? LucideIcons.receiptText
            : _getIcon(selectedModule),
        title: selectedModule == 'ALL'
            ? l10n.t('orders.empty_title')
            : l10n.t('orders.empty_filtered_title'),
        subtitle: selectedModule == 'ALL'
            ? l10n.t('orders.empty_subtitle')
            : l10n.t(
                'orders.empty_filtered_subtitle',
                params: {
                  'label': selectedModule == 'ALL'
                      ? l10n.t('common.everything').toLowerCase()
                      : l10n.t(_getGroupLabel(selectedModule)).toLowerCase(),
                },
              ),
      );
    }

    final sorted = [...orders]
      ..sort((a, b) {
        final aDate =
            DateTime.tryParse((a as Map)['createdAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bDate =
            DateTime.tryParse((b as Map)['createdAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      itemCount: sorted.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final order = Map<String, dynamic>.from(sorted[index] as Map);
        final module = _canonicalOrderModuleType(
          order['moduleType']?.toString(),
        );
        return _buildCard(context, order, module, l10n);
      },
    );
  }

  Widget _buildCard(
    BuildContext context,
    Map<String, dynamic> order,
    String module,
    AppLocalizations l10n,
  ) {
    final status = order['status'].toString().toUpperCase();
    final trackingRoute = order['trackingRoute']?.toString();
    final amount = (order['total'] as num?)?.toDouble() ?? 0;
    final color = _getColor(module);
    final isRide = module == 'RIDE';
    final isDone = _isCompleted(status) || _isCancelledStatus(status);
    final (pickup, dropoff) = _pickupPoints(order);
    final hasPoints = pickup.isNotEmpty || dropoff.isNotEmpty;
    final subtitle = isRide
        ? l10n.t(_getGroupLabel(module))
        : _resolveSubtitle(_displaySubtitle(order), l10n);
    final statusColor = _statusColor(status);
    final actionLabel = isDone
        ? l10n.t('orders.book_again')
        : _resolveLabel(_actionLabel(order), l10n);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(_getIcon(module), color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _resolveLabel(_displayTitle(order), l10n),
                      style: AppTextStyles.labelLarge.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.dark,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          _getIcon(module),
                          size: 12,
                          color: AppColors.mediumGrey,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            subtitle,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.grey,
                              fontSize: 11.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'DJF${money(amount)}',
                    style: AppTextStyles.labelLarge.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.dark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _formatDateTime(order['createdAt']?.toString()),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.grey,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (hasPoints) ...[
            const SizedBox(height: 12),
            _RoutePoint(
              text: pickup,
              color: AppColors.dark,
            ),
            Padding(
              padding: const EdgeInsets.only(left: 5.5),
              child: Container(
                width: 1.5,
                height: 14,
                color: AppColors.border,
              ),
            ),
            _RoutePoint(
              text: dropoff,
              color: AppColors.primary,
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _handleAction(
                    context,
                    order,
                    module,
                    status,
                    trackingRoute,
                    l10n,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isDone
                              ? LucideIcons.rotateCcw
                              : isRide
                              ? LucideIcons.route
                              : LucideIcons.arrowRight,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            actionLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_statusIcon(status), size: 13, color: statusColor),
                  const SizedBox(width: 4),
                  Text(
                    _statusLabel(status, l10n),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _handleAction(
    BuildContext context,
    Map<String, dynamic> order,
    String module,
    String status,
    String? trackingRoute,
    AppLocalizations l10n,
  ) {
    AnalyticsService.instance.track(
      AnalyticsEvents.entityOpened,
      properties: {
        'module': 'orders',
        'entity_type': 'order_action',
        'entity_id':
            order['id']?.toString().trim().isNotEmpty == true
            ? order['id'].toString().trim()
            : 'unknown',
        'order_module': module,
        'has_tracking_route': trackingRoute != null && trackingRoute.isNotEmpty,
      },
    );
    if (_isCompleted(status) || _isCancelledStatus(status)) {
      final route = _rebookRoute(module);
      if (route != null) {
        context.push(route);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.t('orders.tracking_coming_soon')),
        ),
      );
      return;
    }
    if (trackingRoute != null && trackingRoute.isNotEmpty) {
      if (module == 'RIDE' ||
          module == 'HOME_SERVICES' ||
          module == 'SHOPPING' ||
          module == 'HOTEL' ||
          module == 'PHARMACY') {
        context.push(trackingRoute, extra: order);
        return;
      }
      context.push(trackingRoute);
      return;
    }
    if (module == 'DOCTOR') {
      context.push('/doctor/appointments');
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.t('orders.tracking_coming_soon')),
      ),
    );
  }
}

class _RoutePoint extends StatelessWidget {
  const _RoutePoint({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 12,
          height: 16,
          child: Center(
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2.5),
              ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              text,
              style: AppTextStyles.bodySmall.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
                height: 1.25,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}

class _OrdersEmpty extends StatelessWidget {
  const _OrdersEmpty({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: const BoxDecoration(
                color: AppColors.tile,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Icon(icon, color: AppColors.mediumGrey, size: 22),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.h4.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.grey,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleTabs extends StatelessWidget {
  const _ModuleTabs({
    required this.selectedModule,
    required this.modules,
    required this.onSelected,
  });

  final String selectedModule;
  final List<String> modules;
  final ValueChanged<String> onSelected;

  IconData _icon(String module) {
    switch (module) {
      case 'ALL':
        return LucideIcons.layoutGrid;
      case 'RIDE':
        return LucideIcons.car;
      case 'PARCEL':
        return LucideIcons.package;
      case 'FOOD':
        return LucideIcons.utensilsCrossed;
      case 'GROCERY':
        return LucideIcons.shoppingBasket;
      case 'SHOPPING':
        return LucideIcons.shoppingBag;
      case 'PHARMACY':
        return LucideIcons.pill;
      case 'DOCTOR':
        return LucideIcons.stethoscope;
      case 'HOME_SERVICES':
      case 'HOUSE_HELP':
        return LucideIcons.wrench;
      case 'HOTEL':
        return LucideIcons.hotel;
      case 'LAUNDRY':
        return LucideIcons.washingMachine;
      default:
        return LucideIcons.receiptText;
    }
  }

  String _labelKey(String module) {
    switch (module) {
      case 'ALL':
        return 'common.all';
      case 'RIDE':
        return 'orders.group_rides';
      case 'PARCEL':
        return 'home.parcel';
      case 'FOOD':
        return 'module.food';
      case 'GROCERY':
        return 'module.grocery';
      case 'SHOPPING':
        return 'module.shopping';
      case 'PHARMACY':
        return 'module.pharmacy';
      case 'DOCTOR':
        return 'module.doctor';
      case 'HOME_SERVICES':
      case 'HOUSE_HELP':
        return 'module.home_services';
      case 'HOTEL':
        return 'module.hotel';
      case 'LAUNDRY':
        return 'module.laundry';
      default:
        return module;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      height: 68,
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: modules.length,
        itemBuilder: (context, index) {
          final module = modules[index];
          final selected = module == selectedModule;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelected(module),
            child: Container(
              width: 76,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected ? AppColors.primary : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _icon(module),
                    size: 21,
                    color: selected ? AppColors.primary : AppColors.grey,
                  ),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      l10n.t(_labelKey(module)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSmall.copyWith(
                        fontSize: 11.5,
                        color: selected ? AppColors.primary : AppColors.grey,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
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

extension on _OrderList {
  String _resolveLabel(String value, AppLocalizations l10n) {
    if (value.startsWith('orders.') ||
        value.startsWith('module.') ||
        value.startsWith('common.')) {
      return l10n.t(value);
    }
    return value;
  }

  String _resolveSubtitle(String value, AppLocalizations l10n) {
    if (!value.contains('|')) return _resolveLabel(value, l10n);
    final parts = value.split('|');
    if (parts.length == 3 && parts.first == 'orders.item_count') {
      return l10n.t(
        parts.first,
        params: {'count': parts[1], 'suffix': parts[2]},
      );
    }
    return value;
  }
}
