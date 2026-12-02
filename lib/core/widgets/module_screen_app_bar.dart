import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Marks a module screen that is being rendered *inside* the home shell.
///
/// When exactly one module is active, the home screen hosts that module's
/// screen under its own AppBar (greeting, location, bell). The module's own
/// header would then repeat the screen name and back button right underneath,
/// so module screens forward [embedded] into [ModuleScreenAppBar], which drops
/// the toolbar but keeps the search field and the actions row.
class ModuleScreenScope extends InheritedWidget {
  const ModuleScreenScope({
    super.key,
    required this.embedded,
    required super.child,
  });

  final bool embedded;

  static bool embeddedOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<ModuleScreenScope>();
    return scope?.embedded ?? false;
  }

  @override
  bool updateShouldNotify(ModuleScreenScope oldWidget) =>
      oldWidget.embedded != embedded;
}

/// Module header shared by the module listing screens.
///
/// Clean white bar with an ink title, an optional row of actions, and the
/// search field sitting underneath inside a hairline-bordered block — the
/// quiet, product-grade treatment used throughout the app.
///
/// [embedded] collapses the title/back toolbar (see [ModuleScreenScope]) and
/// folds the actions into the search row, so a hosted module keeps its search
/// and cart entry points without a second header.
class ModuleScreenAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const ModuleScreenAppBar({
    super.key,
    required this.title,
    this.search,
    this.actions,
    this.onBack,
    this.showBack = true,
    this.searchHeight = 70,
    this.embedded = false,
  });

  final String title;
  final Widget? search;
  final List<Widget>? actions;
  final VoidCallback? onBack;

  /// Shell tabs (orders, messages) sit at the root: no back affordance.
  final bool showBack;
  final double searchHeight;

  /// Hosted by the home shell: no title bar, no back button.
  final bool embedded;

  /// Height of the hosted row when the module has actions but no search.
  static const double _embeddedActionRowHeight = 56;

  @override
  Size get preferredSize {
    if (embedded) {
      if (search != null) return Size.fromHeight(searchHeight);
      if (actions != null) {
        return const Size.fromHeight(_embeddedActionRowHeight);
      }
      return Size.zero;
    }
    return Size.fromHeight(
      kToolbarHeight + (search == null ? 1 : searchHeight),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (embedded) return _buildEmbeddedBar(context);

    return AppBar(
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.dark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: kToolbarHeight,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      automaticallyImplyLeading: false,
      titleSpacing: showBack ? null : 20,
      leadingWidth: showBack ? 52 : 20,
      leading: showBack
          ? Padding(
              padding: const EdgeInsets.only(left: 8),
              child: IconButton(
                icon: const Icon(LucideIcons.arrowLeft, size: 20),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.tile,
                  foregroundColor: AppColors.dark,
                  shape: const CircleBorder(),
                ),
                onPressed:
                    onBack ??
                    () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/');
                      }
                    },
              ),
            )
          : null,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.h3.copyWith(fontSize: 18, letterSpacing: -0.3),
      ),
      actions: actions,
      bottom: search == null
          ? PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: AppColors.border),
            )
          : PreferredSize(
              preferredSize: Size.fromHeight(searchHeight),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: search,
              ),
            ),
    );
  }

  /// Search + actions in a single row, no title, no back button.
  ///
  /// The row reuses the module's own search field and action buttons, so
  /// nothing the module offers disappears — only the duplicated header does.
  Widget _buildEmbeddedBar(BuildContext context) {
    if (search == null && actions == null) {
      return const SizedBox.shrink();
    }

    final isSearchRow = search != null;
    final rowHeight = isSearchRow ? searchHeight : _embeddedActionRowHeight;

    return Material(
      color: AppColors.white,
      child: Container(
        height: rowHeight,
        padding: isSearchRow
            ? const EdgeInsets.fromLTRB(20, 2, 12, 14)
            : const EdgeInsets.only(right: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            if (search != null) Expanded(child: search!),
            ...?actions,
          ],
        ),
      ),
    );
  }
}
