import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/providers.dart';
import '../../../core/widgets/app_shimmer.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  List<Map<String, dynamic>> _methods = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMethods();
  }

  Future<void> _loadMethods() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final response = await ApiClient.get('/users/$userId/payment-methods');
      if (!mounted) return;
      setState(() {
        _methods = (response as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _setDefault(String paymentMethodId) async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    try {
      await ApiClient.patch(
        '/users/$userId/payment-methods/$paymentMethodId/default',
        {},
      );
      await _loadMethods();
    } catch (_) {}
  }

  Future<void> _deleteMethod(String paymentMethodId) async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    try {
      await ApiClient.delete('/users/$userId/payment-methods/$paymentMethodId');
      await _loadMethods();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.t('payment_methods.title')),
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
      body: _isLoading
          ? const PaymentMethodsShimmer()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.t('payment_methods.cards'),
                    style: AppTextStyles.h4,
                  ),
                  const SizedBox(height: 12),
                  if (_methods.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        l10n.t('payment_methods.empty'),
                        style: AppTextStyles.bodyMedium,
                      ),
                    )
                  else
                    ..._methods.map((method) {
                      final color =
                          (method['type']?.toString() ?? '').contains('CARD')
                          ? AppColors.primary
                          : AppColors.secondary;
                      final last4 = method['last4']?.toString() ?? '0000';
                      final month = method['expiryMonth']?.toString() ?? '--';
                      final year = method['expiryYear']?.toString() ?? '--';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  method['brand']?.toString() ??
                                      method['type']?.toString() ??
                                      l10n.t('payment_methods.payment'),
                                  style: AppTextStyles.h4.copyWith(
                                    color: color,
                                  ),
                                ),
                                if (method['isDefault'] == true)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySurface,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      l10n.t('payment_methods.default'),
                                      style: AppTextStyles.badge.copyWith(
                                        fontSize: 9,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Text(
                              '•••• •••• •••• $last4',
                              style: AppTextStyles.h3.copyWith(
                                color: AppColors.dark,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Text(
                                  l10n.t(
                                    'payment_methods.expires',
                                    params: {'month': month, 'year': year},
                                  ),
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: AppColors.grey,
                                  ),
                                ),
                                const Spacer(),
                                if (method['isDefault'] != true)
                                  TextButton(
                                    onPressed: () =>
                                        _setDefault(method['id'].toString()),
                                    child: Text(
                                      l10n.t('payment_methods.set_default'),
                                      style: AppTextStyles.labelSmall.copyWith(
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  onPressed: () =>
                                      _deleteMethod(method['id'].toString()),
                                  icon: const Icon(
                                    LucideIcons.trash2,
                                    color: AppColors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}
