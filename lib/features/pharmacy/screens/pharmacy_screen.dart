import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/money_format.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../widgets/pharmacy_medicine_card.dart';
import '../widgets/pharmacy_nearby_card.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/models.dart';
import '../../../core/config/zone_scope.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/providers.dart';
import '../../../core/services/media_upload_service.dart';
import '../../../core/utils/auth_gate.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_search_bar.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/module_screen_app_bar.dart';
import '../../../core/widgets/app_shimmer.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class PharmacyScreen extends StatefulWidget {
  final String? initialSelectedPharmacyName;

  const PharmacyScreen({super.key, this.initialSelectedPharmacyName});

  @override
  State<PharmacyScreen> createState() => _PharmacyScreenState();
}

class _PharmacyScreenState extends State<PharmacyScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<PharmacyModel> _medicines = const [];
  List<_PharmacyDirectoryItem> _pharmacies = const [];
  bool _isLoadingMedicines = true;
  bool _isLoadingPharmacies = true;
  bool _isSubmittingPrescription = false;
  String _searchQuery = '';
  String? _selectedPharmacyName;
  String? _pharmaciesError;
  _ResolvedPharmacyLocation? _resolvedLocation;
  String _prescriptionSubmitStage = '';
  Timer? _searchDebounce;
  String _lastTrackedSearch = '';

  /// Resolves the zone the pharmacy catalogue is scoped to (see
  /// [_catalogueZoneKey]) and re-queries when it changes.
  CityAvailabilityProvider? _cityAvailability;
  String? _lastCatalogueZoneKey;

  _PharmacyDirectoryItem? get _selectedPharmacy {
    final selectedName = _selectedPharmacyName;
    if (selectedName == null || selectedName.trim().isEmpty) {
      return null;
    }
    final normalized = selectedName.trim().toLowerCase();
    for (final pharmacy in _pharmacies) {
      if (pharmacy.name.trim().toLowerCase() == normalized) {
        return pharmacy;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSelectedPharmacyName?.trim();
    _selectedPharmacyName = initial == null || initial.isEmpty ? null : initial;
    // The zone can resolve after this screen is built (the location check runs
    // at startup), so follow it and re-query when it lands.
    _cityAvailability = context.read<CityAvailabilityProvider>()
      ..addListener(_onCatalogueZoneChanged);
    _lastCatalogueZoneKey = _catalogueZoneKey();
    _bootstrap();
  }

  /// Zone the pharmacy catalogue is scoped to: the live zone when the device
  /// is inside one, otherwise the closest known zone. Djibouti City is still
  /// upcoming (so it never publishes a matched zone), and without this a
  /// customer there queries with no zone at all and sees every city's
  /// pharmacies — e.g. Ali Sabieh's Pharmacie Aska.
  String? _catalogueZoneKey() {
    final city = _cityAvailability;
    return city?.matchedZone?.id ??
        city?.nearestZone?.id ??
        ZoneScope.currentZoneKey;
  }

  /// Appends the resolved catalogue zone to [path], untouched when unknown.
  String _zoneScoped(String path) {
    final zoneKey = _catalogueZoneKey();
    if (zoneKey == null || zoneKey.trim().isEmpty) return path;
    final separator = path.contains('?') ? '&' : '?';
    return '$path${separator}zone=${Uri.encodeQueryComponent(zoneKey)}';
  }

  void _onCatalogueZoneChanged() {
    final zoneKey = _catalogueZoneKey();
    if (zoneKey == _lastCatalogueZoneKey) return;
    _lastCatalogueZoneKey = zoneKey;
    if (!mounted) return;
    _loadMedicines();
    _loadPharmacies(location: _resolvedLocation);
  }

  Future<void> _bootstrap() async {
    final location = await _resolveLocation(showFailureSnackBar: false);
    await Future.wait([_loadMedicines(), _loadPharmacies(location: location)]);
  }

  Future<void> _loadMedicines() async {
    try {
      final response = await ApiClient.get(
        _zoneScoped('/catalog/products?moduleType=pharmacy'),
      );
      final items = (response as List)
          .map(
            (item) =>
                PharmacyModel.fromApi(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _medicines = items;
        _isLoadingMedicines = false;
      });
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'pharmacy',
          'entity_type': 'medicine',
          'result_count': _medicines.length,
          'source': 'remote',
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingMedicines = false);
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'pharmacy',
          'entity_type': 'medicine',
          'result_count': _medicines.length,
          'source': 'error',
        },
      );
    }
  }

  Future<void> _loadPharmacies({_ResolvedPharmacyLocation? location}) async {
    final queryParts = <String>[
      'sort=distance',
      'radiusKm=5',
      if (location != null) 'latitude=${location.latitude}',
      if (location != null) 'longitude=${location.longitude}',
    ];
    final query = queryParts.join('&');
    try {
      final response = await ApiClient.get(
        _zoneScoped('/catalog/pharmacies?$query'),
      );
      // Only the pharmacies imported from the KikiDrop catalogue are shown for
      // now (together with their medicines) — the seeded/migrated rows stay
      // hidden.
      final pharmacies = (response as List)
          .map(
            (entry) => _PharmacyDirectoryItem.fromApi(
              Map<String, dynamic>.from(entry),
            ),
          )
          .where((pharmacy) => pharmacy.isImported)
          .toList(growable: false);
      // Logged so an empty list can be traced to the zone filter rather than a
      // failed request.
      debugPrint(
        '[Pharmacy] ${pharmacies.length} imported pharmacies returned '
        '(zone=${_catalogueZoneKey() ?? 'none'}, '
        'origin=${location == null ? 'none' : '${location.latitude.toStringAsFixed(4)},${location.longitude.toStringAsFixed(4)}'})',
      );
      if (!mounted) return;
      final selected = _selectedPharmacyName?.trim().toLowerCase();
      final hasSelected =
          selected != null &&
          pharmacies.any(
            (pharmacy) => pharmacy.name.trim().toLowerCase() == selected,
          );
      setState(() {
        _pharmacies = pharmacies;
        _pharmaciesError = null;
        _selectedPharmacyName = pharmacies.isEmpty || !hasSelected
            ? null
            : _selectedPharmacyName;
        _isLoadingPharmacies = false;
      });
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'pharmacy',
          'entity_type': 'pharmacy',
          'result_count': _pharmacies.length,
          'source': 'remote',
        },
      );
    } catch (error) {
      // Never swallow this: a silent empty list is indistinguishable from
      // "there are no pharmacies", which hides real failures (RLS, network,
      // zone filtering). The user sees a retryable error, the console keeps the
      // detail.
      debugPrint('[Pharmacy] Pharmacies request failed: $error');
      if (!mounted) return;
      setState(() {
        _pharmacies = const [];
        _pharmaciesError = error.toString();
        _isLoadingPharmacies = false;
      });
      AnalyticsService.instance.track(
        AnalyticsEvents.catalogResultsLoaded,
        properties: {
          'module': 'pharmacy',
          'entity_type': 'pharmacy',
          'result_count': 0,
          'source': 'error',
        },
      );
    }
  }

  void _retryPharmacies() {
    setState(() {
      _isLoadingPharmacies = true;
      _pharmaciesError = null;
    });
    _loadPharmacies(location: _resolvedLocation);
  }

  Future<_ResolvedPharmacyLocation?> _resolveLocation({
    bool showFailureSnackBar = true,
  }) async {
    // The label reads "distance from you", so it is measured from the live
    // device position first — the same origin the home header, food and ride
    // screens use. A saved default address only steps in when the device
    // position is unavailable, so a stale saved address can no longer make the
    // nearby pharmacy list read the wrong distances.
    final locationProvider = context.read<UserLocationProvider>();
    final addresses =
        context.read<AuthProvider>().user?.addresses ?? const <AddressModel>[];
    // Refresh the app-wide position first (no permission prompt here — the
    // geolocator path below still asks when the device hasn't granted it).
    final hasLiveLocation = await locationProvider.ensureCurrentLocation(
      requestPermission: false,
    );
    final liveLocation = hasLiveLocation ? locationProvider.location : null;
    if (liveLocation != null) {
      return _rememberResolvedLocation(
        liveLocation.latitude,
        liveLocation.longitude,
      );
    }

    AddressModel? preferredAddress;
    for (final address in addresses) {
      if (address.isDefault) {
        preferredAddress = address;
        break;
      }
    }
    if (preferredAddress == null) {
      for (final address in addresses) {
        if (address.latitude != null && address.longitude != null) {
          preferredAddress = address;
          break;
        }
      }
    }
    preferredAddress ??= addresses.isNotEmpty ? addresses.first : null;

    if (preferredAddress?.latitude != null &&
        preferredAddress?.longitude != null) {
      return _rememberResolvedLocation(
        preferredAddress!.latitude!,
        preferredAddress.longitude!,
      );
    }

    try {
      final servicesEnabled = await Geolocator.isLocationServiceEnabled();
      if (!servicesEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition();
      }
      if (position == null) return null;

      return _rememberResolvedLocation(position.latitude, position.longitude);
    } catch (_) {
      if (showFailureSnackBar && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.t('common.location_access_failed')),
          ),
        );
      }
      return null;
    }
  }

  _ResolvedPharmacyLocation _rememberResolvedLocation(
    double latitude,
    double longitude,
  ) {
    final resolved = _ResolvedPharmacyLocation(
      latitude: latitude,
      longitude: longitude,
    );
    if (mounted) {
      setState(() => _resolvedLocation = resolved);
    }
    return resolved;
  }

  String _preferredAddressLabel() {
    final addresses =
        context.read<AuthProvider>().user?.addresses ?? const <AddressModel>[];
    if (addresses.isEmpty) return '';
    final selected = addresses.firstWhere(
      (address) => address.isDefault,
      orElse: () => addresses.first,
    );
    return '${selected.address}${selected.city != null ? ', ${selected.city}' : ''}';
  }

  int _visibleMedicinesCount({required String query}) {
    final normalizedQuery = query.trim().toLowerCase();
    final selectedPharmacyName = _selectedPharmacy?.name.trim().toLowerCase();
    return _medicines.where((medicine) {
      if (selectedPharmacyName != null && selectedPharmacyName.isNotEmpty) {
        final medicineBusiness = medicine.sourceBusiness?.trim().toLowerCase();
        if (medicineBusiness != selectedPharmacyName) return false;
      }
      if (normalizedQuery.isEmpty) return true;
      return medicine.name.toLowerCase().contains(normalizedQuery) ||
          medicine.description.toLowerCase().contains(normalizedQuery) ||
          medicine.category.toLowerCase().contains(normalizedQuery);
    }).length;
  }

  void _onSearchChanged(String value) {
    setState(() => _searchQuery = value);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), () {
      final normalizedQuery = value.trim().toLowerCase();
      if (normalizedQuery == _lastTrackedSearch) return;
      _lastTrackedSearch = normalizedQuery;
      if (normalizedQuery.isNotEmpty && normalizedQuery.length < 2) return;

      AnalyticsService.instance.track(
        AnalyticsEvents.searchPerformed,
        properties: {
          'module': 'pharmacy',
          'query': normalizedQuery,
          'query_length': normalizedQuery.length,
          'selected_pharmacy': _selectedPharmacyName ?? 'all',
          'result_count': _visibleMedicinesCount(query: normalizedQuery),
        },
      );
    });
  }

  Future<void> _openPrescriptionSheet() async {
    final l10n = context.l10n;
    AnalyticsService.instance.track(
      AnalyticsEvents.checkoutEntryTapped,
      properties: {
        'module': 'pharmacy',
        'source': 'pharmacy_prescription_cta',
        'entry_type': 'prescription_request',
      },
    );
    final allowed = await requireLoggedIn(
      context,
      message: l10n.t('checkout.login_required'),
    );
    if (!mounted || !allowed) return;
    if (_isSubmittingPrescription) return;

    if (_pharmacies.isEmpty) {
      AnalyticsService.instance.track(
        AnalyticsEvents.checkoutValidationFailed,
        properties: {
          'module': 'pharmacy',
          'reason': 'no_pharmacies_available',
          'source': 'pharmacy_prescription_cta',
        },
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('pharmacy.no_pharmacies_subtitle'))),
      );
      return;
    }

    final selectedPharmacyName =
        _selectedPharmacyName ?? _pharmacies.first.name;
    final currentLocation =
        _resolvedLocation ?? await _resolveLocation(showFailureSnackBar: false);
    final selectedAddress = _preferredAddressLabel();
    if (!mounted) return;

    final draft = await showModalBottomSheet<_PrescriptionRequestDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _PrescriptionRequestSheet(
        pharmacies: _pharmacies,
        initialPharmacyName: selectedPharmacyName,
        addressLabel: selectedAddress,
      ),
    );
    if (!mounted || draft == null) return;

    final auth = context.read<AuthProvider>();
    final userId = auth.user?.id;
    if (userId == null || userId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('checkout.login_required'))),
      );
      return;
    }

    setState(() => _isSubmittingPrescription = true);
    try {
      String? uploadedPrescriptionUrl;
      AnalyticsService.instance.track(
        AnalyticsEvents.orderSubmitAttempted,
        properties: {
          'module': 'pharmacy',
          'source': 'pharmacy_prescription_sheet',
          'order_type': 'prescription',
          'has_image': draft.imageBytes != null && draft.imageBytes!.isNotEmpty,
        },
      );
      setState(
        () => _prescriptionSubmitStage = l10n.t(
          'pharmacy.prescription_stage_upload',
        ),
      );
      if (draft.imageBytes != null && draft.imageBytes!.isNotEmpty) {
        final resolvedMimeType = _resolvePrescriptionMimeType(
          explicitMimeType: draft.imageMimeType,
          fileName: draft.imageFileName,
        );
        final uploaded = await MediaUploadService.uploadImage(
          scope: MediaUploadScope.prescription,
          ownerId: userId,
          fileName: draft.imageFileName?.trim().isNotEmpty == true
              ? draft.imageFileName!.trim()
              : null,
          mimeType: resolvedMimeType,
          bytes: draft.imageBytes!,
        );
        if (!mounted) return;
        uploadedPrescriptionUrl = uploaded.url;
      }

      setState(
        () => _prescriptionSubmitStage = l10n.t(
          'pharmacy.prescription_stage_submit',
        ),
      );
      final response = await ApiClient.post('/orders/pharmacy-prescription', {
        'userId': userId,
        'pharmacyName': draft.pharmacyName,
        if (draft.note.trim().isNotEmpty) 'note': draft.note.trim(),
        if (uploadedPrescriptionUrl != null &&
            uploadedPrescriptionUrl.trim().isNotEmpty)
          'prescriptionImageUrl': uploadedPrescriptionUrl.trim(),
        if (selectedAddress.isNotEmpty) 'address': selectedAddress,
        if (currentLocation != null) 'latitude': currentLocation.latitude,
        if (currentLocation != null) 'longitude': currentLocation.longitude,
      });

      if (!mounted) return;
      final order = Map<String, dynamic>.from(response as Map);
      final orderId = order['id']?.toString();
      if (orderId == null || orderId.isEmpty) {
        throw Exception('Prescription order was created without an id.');
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('pharmacy.prescription_success'))),
      );
      AnalyticsService.instance.track(
        AnalyticsEvents.orderSubmitSucceeded,
        properties: {
          'module': 'pharmacy',
          'source': 'pharmacy_prescription_sheet',
          'order_type': 'prescription',
          'order_id_present': true,
        },
      );
      context.push('/pharmacy/order/$orderId', extra: order);
    } catch (error) {
      AnalyticsService.instance.track(
        AnalyticsEvents.orderSubmitFailed,
        properties: {
          'module': 'pharmacy',
          'source': 'pharmacy_prescription_sheet',
          'order_type': 'prescription',
          'reason': error.runtimeType.toString(),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.t(
              'pharmacy.prescription_failed',
              params: {'error': ApiClient.userFacingError(error)},
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmittingPrescription = false;
          _prescriptionSubmitStage = '';
        });
      }
    }
  }

  String _resolvePrescriptionMimeType({
    required String? explicitMimeType,
    required String? fileName,
  }) {
    final direct = explicitMimeType?.trim().toLowerCase();
    if (direct != null && direct.isNotEmpty) return direct;

    final normalizedName = fileName?.trim().toLowerCase() ?? '';
    if (normalizedName.endsWith('.png')) return 'image/png';
    if (normalizedName.endsWith('.webp')) return 'image/webp';
    if (normalizedName.endsWith('.heic') || normalizedName.endsWith('.heif')) {
      return 'image/heic';
    }
    return 'image/jpeg';
  }

  @override
  void dispose() {
    _cityAvailability?.removeListener(_onCatalogueZoneChanged);
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cartProvider = context.watch<CartProvider>();
    final cartItemCount = cartProvider.getModuleItemCount('pharmacy');
    final moduleTotal = cartProvider.getModuleSubtotal('pharmacy');
    final query = _searchQuery.trim().toLowerCase();
    final selectedPharmacy = _selectedPharmacy;
    final selectedPharmacyName = selectedPharmacy?.name.trim().toLowerCase();
    // Only the medicines stocked by the imported pharmacies are exposed for
    // now: the medicines payload is flat, so it is matched on the pharmacy
    // name that travels with each row (sourceBusiness / shopName).
    final importedPharmacyNames = <String>{
      for (final pharmacy in _pharmacies) pharmacy.name.trim().toLowerCase(),
    };
    final medicines = _medicines.where((medicine) {
      final business = medicine.sourceBusiness?.trim().toLowerCase() ?? '';
      if (!importedPharmacyNames.contains(business)) {
        return false;
      }
      if (selectedPharmacyName != null && selectedPharmacyName.isNotEmpty) {
        final medicineBusiness = medicine.sourceBusiness?.trim().toLowerCase();
        if (medicineBusiness != selectedPharmacyName) {
          return false;
        }
      }
      if (query.isEmpty) return true;
      return medicine.name.toLowerCase().contains(query) ||
          medicine.description.toLowerCase().contains(query) ||
          medicine.category.toLowerCase().contains(query);
    }).toList();

    final isLoading = _isLoadingMedicines || _isLoadingPharmacies;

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
          title: l10n.t('pharmacy.title'),
          search: AppSearchBar(
            hint: l10n.t('pharmacy.search_hint'),
            controller: _searchController,
            onChanged: _onSearchChanged,
          ),
          actions: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  splashRadius: 24,
                  constraints: const BoxConstraints(
                    minWidth: 52,
                    minHeight: 52,
                  ),
                  padding: const EdgeInsets.all(12),
                  icon: const Icon(LucideIcons.shoppingBag, size: 24),
                  onPressed: () {
                    AnalyticsService.instance.track(
                      AnalyticsEvents.viewCartTapped,
                      properties: {
                        'module': 'pharmacy',
                        'source': 'pharmacy_screen_appbar',
                        'cart_item_count': cartItemCount,
                      },
                    );
                    context.push('/pharmacy/cart');
                  },
                ),
                if (cartItemCount > 0)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      height: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '$cartItemCount',
                          style: AppTextStyles.badge.copyWith(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: Stack(
          children: [
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: AppSpacing.moduleHeroPadding,
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppColors.primarySurface,
                        image: const DecorationImage(
                          image: AssetImage(
                            'assets/images/headers/header_medicine.png',
                          ),
                          fit: BoxFit.cover,
                          alignment: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.t('pharmacy.hero_title'),
                                  style: AppTextStyles.h4,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  selectedPharmacy == null
                                      ? l10n.t('pharmacy.hero_subtitle')
                                      : '${selectedPharmacy.name} • ${selectedPharmacy.distanceLabel(l10n)}',
                                  style: AppTextStyles.bodySmall,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 12),
                                /*GestureDetector(
                                  onTap: _openPrescriptionSheet,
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
                                      l10n.t('pharmacy.upload_now'),
                                      style: AppTextStyles.labelMedium.copyWith(
                                        color: AppColors.pharmacy,
                                      ),
                                    ),
                                  ),
                                ),*/
                              ],
                            ),
                          ),
                          const SizedBox(width: 84),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    // Keep breathing room between the hero banner above and the
                    // nearby pharmacy cards below: the title row and its "All
                    // pharmacies" chip were sitting right on the banner.
                    padding: const EdgeInsets.fromLTRB(
                      0,
                      AppSpacing.xl,
                      0,
                      AppSpacing.md,
                    ),
                    child: SectionHeader(
                      title: l10n.t('pharmacy.nearby_title'),
                    ),
                  ),
                ),
                if (_isLoadingPharmacies)
                  SliverToBoxAdapter(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Row(
                        children: const [
                          PharmacyNearbySkeletonCard(),
                          PharmacyNearbySkeletonCard(),
                        ],
                      ),
                    ),
                  )
                else if (_pharmaciesError != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  LucideIcons.circleAlert,
                                  size: 18,
                                  color: AppColors.error,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.t('pharmacy.load_failed_title'),
                                    style: AppTextStyles.labelLarge,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.t('pharmacy.load_failed_subtitle'),
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.grey,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _pharmaciesError!,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.grey,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: AppButton(
                                text: l10n.t('pharmacy.retry'),
                                icon: LucideIcons.refreshCw,
                                width: 170,
                                onPressed: _retryPharmacies,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (_pharmacies.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('pharmacy.no_pharmacies_title'),
                              style: AppTextStyles.labelLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.t('pharmacy.no_pharmacies_subtitle'),
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    // The rail sizes itself to the tallest card, so a bigger
                    // text scale (or a wrapping address) grows the cards
                    // instead of overflowing a fixed 194 box.
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final pharmacy in _pharmacies)
                              PharmacyNearbyCard(
                                name: pharmacy.name,
                                address: pharmacy.address,
                                imageUrl: pharmacy.imageUrl,
                                distanceLabel: pharmacy.distanceLabel(l10n),
                                rating: pharmacy.rating,
                                reviewCount: pharmacy.reviewCount,
                                productCount: pharmacy.productCount,
                                l10n: l10n,
                                onTap: () {
                                  AnalyticsService.instance.track(
                                    AnalyticsEvents.entityOpened,
                                    properties: {
                                      'module': 'pharmacy',
                                      'entity_type': 'pharmacy',
                                      'entity_id': pharmacy.id,
                                      'source': 'pharmacy_nearby_card',
                                    },
                                  );
                                  context.push(
                                    '/pharmacy/store/${pharmacy.id}',
                                    extra: pharmacy.toMap(),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Text(
                      selectedPharmacy == null
                          ? l10n.t('pharmacy.popular_medicines')
                          : '${selectedPharmacy.name} • ${l10n.t('pharmacy.popular_medicines')}',
                      style: AppTextStyles.h4,
                    ),
                  ),
                ),
                if (isLoading)
                  const SliverSectionListShimmer(itemCount: 6)
                else if (medicines.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.lightGrey.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Text(
                          l10n.t('pharmacy.no_results_for_pharmacy'),
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.grey,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final medicine = medicines[index];
                      return PharmacyMedicineCard(
                        medicine: medicine,
                        onTap: () {
                          AnalyticsService.instance.track(
                            AnalyticsEvents.entityOpened,
                            properties: {
                              'module': 'pharmacy',
                              'entity_type': 'medicine',
                              'entity_id': medicine.id,
                              'source': 'pharmacy_medicine_list',
                            },
                          );
                          context.push('/pharmacy/medicine/${medicine.id}');
                        },
                        onAdd: () {
                          AnalyticsService.instance.track(
                            AnalyticsEvents.cartAdjustmentInitiated,
                            properties: {
                              'module': 'pharmacy',
                              'source': 'pharmacy_medicine_list',
                              'action': 'add',
                              'entity_type': 'medicine',
                              'entity_id': medicine.id,
                            },
                          );
                          cartProvider.addItem(
                            CartItem(
                              id: medicine.id,
                              name: medicine.name,
                              price: medicine.price,
                              moduleType: 'pharmacy',
                              brand:
                                  medicine.sourceBusiness ?? medicine.category,
                              shopName: medicine.sourceBusiness,
                              imageUrl: medicine.imageUrl,
                              description: medicine.description,
                            ),
                          );
                        },
                      );
                    }, childCount: medicines.length),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
            if (_isSubmittingPrescription)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.34),
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 28),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              _prescriptionSubmitStage.isEmpty
                                  ? l10n.t('pharmacy.prescription_submitting')
                                  : _prescriptionSubmitStage,
                              style: AppTextStyles.labelMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: cartItemCount > 0
            ? SafeArea(
                minimum: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: GestureDetector(
                  onTap: () {
                    AnalyticsService.instance.track(
                      AnalyticsEvents.viewCartTapped,
                      properties: {
                        'module': 'pharmacy',
                        'source': 'pharmacy_screen_fab',
                        'cart_item_count': cartItemCount,
                      },
                    );
                    context.push('/pharmacy/cart');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pharmacy,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              '$cartItemCount',
                              style: AppTextStyles.labelMedium.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.t('pharmacy.view_cart'),
                            style: AppTextStyles.button.copyWith(
                              color: AppColors.white,
                            ),
                          ),
                        ),
                        Text(
                          'DJF${formatDjf(moduleTotal)}',
                          style: AppTextStyles.labelLarge.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _PrescriptionRequestSheet extends StatefulWidget {
  const _PrescriptionRequestSheet({
    required this.pharmacies,
    required this.initialPharmacyName,
    required this.addressLabel,
  });

  final List<_PharmacyDirectoryItem> pharmacies;
  final String initialPharmacyName;
  final String addressLabel;

  @override
  State<_PrescriptionRequestSheet> createState() =>
      _PrescriptionRequestSheetState();
}

class _PrescriptionRequestSheetState extends State<_PrescriptionRequestSheet> {
  late String _selectedPharmacyName = widget.initialPharmacyName;
  final TextEditingController _noteController = TextEditingController();
  Uint8List? _selectedImageBytes;
  String? _selectedImageName;
  String? _selectedImageMimeType;
  bool _isPickingImage = false;

  Future<void> _pickPrescriptionImage(ImageSource source) async {
    if (_isPickingImage) return;
    setState(() => _isPickingImage = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1900,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImageBytes = bytes;
        _selectedImageName = file.name;
        _selectedImageMimeType = file.mimeType;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.t('pharmacy.prescription_image_pick_failed'),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isPickingImage = false);
      }
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('pharmacy.prescription_sheet_title'),
                  style: AppTextStyles.h4,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.t('pharmacy.prescription_sheet_subtitle'),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.grey,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.t('pharmacy.prescription_pharmacy_label'),
                  style: AppTextStyles.labelMedium,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedPharmacyName,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  items: widget.pharmacies
                      .map(
                        (pharmacy) => DropdownMenuItem<String>(
                          value: pharmacy.name,
                          child: Text(
                            pharmacy.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _selectedPharmacyName = value);
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.t('pharmacy.prescription_notes_label'),
                  style: AppTextStyles.labelMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: l10n.t('pharmacy.prescription_notes_hint'),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.t('pharmacy.prescription_image_label'),
                  style: AppTextStyles.labelMedium,
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.lightGrey),
                  ),
                  child: _selectedImageBytes == null
                      ? Row(
                          children: [
                            const Icon(
                              LucideIcons.camera,
                              color: AppColors.pharmacy,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _isPickingImage
                                    ? l10n.t(
                                        'pharmacy.prescription_image_loading',
                                      )
                                    : l10n.t(
                                        'pharmacy.prescription_image_choose',
                                      ),
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.grey,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                _selectedImageBytes!,
                                width: double.infinity,
                                height: 132,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _selectedImageName ??
                                        l10n.t(
                                          'pharmacy.prescription_image_selected',
                                        ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.grey,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _selectedImageBytes = null;
                                      _selectedImageName = null;
                                      _selectedImageMimeType = null;
                                    });
                                  },
                                  child: Text(
                                    l10n.t(
                                      'pharmacy.prescription_image_remove',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isPickingImage
                            ? null
                            : () => _pickPrescriptionImage(ImageSource.camera),
                        icon: const Icon(LucideIcons.camera, size: 18),
                        label: Text(
                          l10n.t('pharmacy.prescription_image_camera'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isPickingImage
                            ? null
                            : () => _pickPrescriptionImage(ImageSource.gallery),
                        icon: const Icon(LucideIcons.images, size: 18),
                        label: Text(
                          l10n.t('pharmacy.prescription_image_gallery'),
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.addressLabel.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.t('pharmacy.prescription_address_label'),
                    style: AppTextStyles.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.addressLabel,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.grey,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.pharmacy,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop(
                        _PrescriptionRequestDraft(
                          pharmacyName: _selectedPharmacyName,
                          note: _noteController.text,
                          imageBytes: _selectedImageBytes,
                          imageFileName: _selectedImageName,
                          imageMimeType: _selectedImageMimeType,
                        ),
                      );
                    },
                    child: Text(l10n.t('pharmacy.prescription_submit')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrescriptionRequestDraft {
  const _PrescriptionRequestDraft({
    required this.pharmacyName,
    required this.note,
    this.imageBytes,
    this.imageFileName,
    this.imageMimeType,
  });

  final String pharmacyName;
  final String note;
  final Uint8List? imageBytes;
  final String? imageFileName;
  final String? imageMimeType;
}

class _ResolvedPharmacyLocation {
  const _ResolvedPharmacyLocation({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

class _PharmacyDirectoryItem {
  const _PharmacyDirectoryItem({
    required this.id,
    required this.name,
    required this.rating,
    required this.reviewCount,
    required this.distanceKm,
    required this.productCount,
    required this.prescriptionCount,
    this.minPrice,
    this.address,
    this.imageUrl,
  });

  final String id;
  final String name;
  final double rating;
  final int reviewCount;
  final double? distanceKm;
  final int productCount;
  final int prescriptionCount;
  final double? minPrice;
  final String? address;
  final String? imageUrl;

  /// Pharmacies imported from the KikiDrop catalogue carry this id prefix;
  /// they are the only pharmacy rows the app shows for now.
  static const String kikidropIdPrefix = 'kiki-pharm-';

  /// True when this pharmacy came from the KikiDrop import (the launched
  /// catalogue), false for a seeded/migrated placeholder row.
  bool get isImported => id.startsWith(kikidropIdPrefix);

  factory _PharmacyDirectoryItem.fromApi(Map<String, dynamic> json) {
    final locationMap = json['location'] is Map
        ? Map<String, dynamic>.from(json['location'] as Map)
        : const <String, dynamic>{};
    final resolvedId = json['id']?.toString().trim();
    return _PharmacyDirectoryItem(
      id: resolvedId != null && resolvedId.isNotEmpty
          ? resolvedId
          : 'pharmacy-${(json['name'] ?? 'unknown').toString().toLowerCase().replaceAll(' ', '-')}',
      name: json['name']?.toString().trim().isNotEmpty == true
          ? json['name'].toString().trim()
          : 'Pharmacy',
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      productCount: (json['productCount'] as num?)?.toInt() ?? 0,
      prescriptionCount: (json['prescriptionCount'] as num?)?.toInt() ?? 0,
      minPrice: (json['minPrice'] as num?)?.toDouble(),
      address: locationMap['address']?.toString(),
      imageUrl:
          json['imageUrl']?.toString() ??
          json['profileImageUrl']?.toString() ??
          json['profileAvatarUrl']?.toString() ??
          json['avatarUrl']?.toString(),
    );
  }

  String distanceLabel(AppLocalizations l10n) {
    if (distanceKm == null) return l10n.t('pharmacy.distance_unknown');
    return l10n.t(
      'pharmacy.distance_km',
      params: {'distance': distanceKm!.toStringAsFixed(1)},
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'rating': rating,
      'reviewCount': reviewCount,
      'distanceKm': distanceKm,
      'productCount': productCount,
      'prescriptionCount': prescriptionCount,
      'minPrice': minPrice,
      'address': address,
      'imageUrl': imageUrl,
    };
  }
}
