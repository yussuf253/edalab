import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/models/models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers/providers.dart';
import '../../../core/widgets/app_shimmer.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  List<ConversationModel> _conversations = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadConversations());
  }

  Future<void> _loadConversations() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isLoggedIn || auth.user == null) {
      if (!mounted) return;
      setState(() {
        _conversations = const [];
        _isLoading = false;
      });
      return;
    }

    try {
      final response = await ApiClient.get(
        '/messages/user/${auth.user!.id}',
        forceRefresh: true,
      );
      final items = (response as List)
          .map(
            (entry) => ConversationModel.fromApi(
              Map<String, dynamic>.from(entry as Map),
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _conversations = items;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final auth = context.watch<AuthProvider>();
    final moduleProvider = context.watch<ModuleProvider>();
    final isLoggedIn = auth.isLoggedIn && auth.user != null;
    final visibleConversations = _conversations
        .where(
          (conversation) => moduleProvider.isEnabled(conversation.moduleType),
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
          l10n.t('messages.title'),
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
      body: _isLoading
          ? const SimpleListShimmer(itemCount: 6)
          : !isLoggedIn
          ? _MessagesEmpty(
              icon: LucideIcons.messageSquare,
              title: l10n.t('messages.login_title'),
              subtitle: l10n.t('messages.login_subtitle'),
              buttonText: l10n.t('messages.login_button'),
              onButtonPressed: () => context.push('/login'),
            )
          : visibleConversations.isEmpty
          ? _MessagesEmpty(
              icon: LucideIcons.messagesSquare,
              title: l10n.t('messages.empty_title'),
              subtitle: l10n.t('messages.empty_subtitle'),
            )
          : RefreshIndicator(
              onRefresh: _loadConversations,
              child: ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: visibleConversations.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final conversation = visibleConversations[index];
                  return GestureDetector(
                    onTap: () =>
                        context.push('/messages/chat/${conversation.id}'),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppColors.tile,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _iconForEntity(conversation.entityType),
                              color: AppColors.primary,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        conversation.title,
                                        style: AppTextStyles.labelLarge,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      _formatDate(conversation.lastMessageAt),
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  conversation.subtitle ??
                                      _subtitleFor(conversation),
                                  style: AppTextStyles.caption,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        conversation.lastMessage ??
                                            l10n.t(
                                              'messages.start_conversation',
                                            ),
                                        style: AppTextStyles.bodySmall.copyWith(
                                          color: AppColors.grey,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (conversation.unreadCount > 0) ...[
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          '${conversation.unreadCount}',
                                          style: AppTextStyles.labelSmall
                                              .copyWith(color: AppColors.white),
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
            ),
    );
  }

  IconData _iconForEntity(String entityType) {
    switch (entityType) {
      case 'DOCTOR':
        return LucideIcons.cross;
      case 'HOME_SERVICE_PROVIDER':
        return LucideIcons.hammer;
      case 'SHOP':
        return LucideIcons.store;
      case 'DELIVERY':
        return LucideIcons.truck;
      case 'RIDE':
        return LucideIcons.car;
      default:
        return LucideIcons.messageCircle;
    }
  }

  String _subtitleFor(ConversationModel conversation) {
    switch (conversation.entityType) {
      case 'DOCTOR':
        return context.l10n.t('messages.doctor');
      case 'HOME_SERVICE_PROVIDER':
        return context.l10n.t('messages.home_services');
      case 'SHOP':
        return context.l10n.t('messages.shop');
      case 'DELIVERY':
        return context.l10n.t('messages.delivery');
      case 'RIDE':
        return context.l10n.t('messages.ride');
      default:
        return context.l10n.t('messages.title');
    }
  }

  String _formatDate(DateTime? value) {
    if (value == null) return '';
    final now = DateTime.now();
    final sameDay =
        value.year == now.year &&
        value.month == now.month &&
        value.day == now.day;
    return sameDay
        ? DateFormat.Hm().format(value)
        : DateFormat.MMMd().format(value);
  }
}

class _MessagesEmpty extends StatelessWidget {
  const _MessagesEmpty({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.buttonText,
    this.onButtonPressed,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? buttonText;
  final VoidCallback? onButtonPressed;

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
            if (buttonText != null && onButtonPressed != null) ...[
              const SizedBox(height: 18),
              FilledButton(
                onPressed: onButtonPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.white,
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: const StadiumBorder(),
                ),
                child: Text(buttonText!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
