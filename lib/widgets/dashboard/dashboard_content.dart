import 'package:velora/core/layout/app_responsive.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// The Dashboard lists its sections in the same order at every width.
class DashboardContent extends StatelessWidget {
  final String? firstName;
  final String? businessIdentity;
  final int totalItems;
  final int lowStock;
  final String activeMenus;
  final Widget notificationBell;
  final Widget briefing;
  final Widget recommendations;
  final Widget businessPerformance;
  final Widget recentActivity;
  final VoidCallback? onWorkspaceTap;
  final VoidCallback? onInventoryTap;
  final VoidCallback? onMenuTap;
  final VoidCallback? onLowStockTap;

  const DashboardContent({
    super.key,
    this.firstName,
    this.businessIdentity,
    required this.totalItems,
    required this.lowStock,
    required this.activeMenus,
    required this.notificationBell,
    required this.briefing,
    required this.recommendations,
    required this.businessPerformance,
    required this.recentActivity,
    this.onWorkspaceTap,
    this.onInventoryTap,
    this.onMenuTap,
    this.onLowStockTap,
  });

  static String greeting(DateTime now, String? name, {required bool ms}) {
    final salutation = now.hour < 12
        ? (ms ? 'Selamat pagi' : 'Good morning')
        : now.hour < 18
        ? (ms ? 'Selamat petang' : 'Good afternoon')
        : (ms ? 'Selamat malam' : 'Good evening');
    final displayName = name?.trim();
    return displayName == null || displayName.isEmpty
        ? salutation
        : '$salutation, $displayName!';
  }

  static RoundedRectangleBorder cardOutline(
    ThemeData theme, {
    double radius = AppRadius.card,
  }) => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
    side: BorderSide(
      color: theme.brightness == Brightness.light
          ? const Color(0xFFAEB7B7)
          : theme.colorScheme.outline,
    ),
  );

  Widget _summary(
    BuildContext context,
    String id,
    String label,
    String value,
    IconData icon,
    VoidCallback? onTap,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const radius = BorderRadius.all(Radius.circular(AppRadius.card));
    return Material(
      color: colors.surface,
      shape: cardOutline(theme),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: id == 'low-stock-count' && value != '0'
                    ? (theme.brightness == Brightness.light
                          ? AppColors.warning
                          : AppDarkColors.warning)
                    : colors.primary,
                size: 15,
              ),
              Text(
                value,
                key: ValueKey(id),
                style: theme.textTheme.titleMedium,
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final workspace = businessIdentity?.trim();
    final name = workspace == null || workspace.isEmpty
        ? (ms ? 'Ruang kerja' : 'Workspace')
        : workspace;
    return Center(
      child: AdaptivePageWidth(
        portraitMaxWidth: 760,
        child: ListView(
          key: const ValueKey('dashboard-sections'),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          children: [
            Text(
              greeting(DateTime.now(), firstName, ms: ms),
              key: const ValueKey('dashboard-greeting'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Semantics(
              header: true,
              child: onWorkspaceTap == null
                  ? Text(name, style: theme.textTheme.headlineSmall)
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: onWorkspaceTap,
                        child: Text(name, style: theme.textTheme.headlineSmall),
                      ),
                    ),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: notificationBell,
            ),
            const SizedBox(height: AppSpacing.lg),
            Card(
              key: const ValueKey('dashboard-business-overview'),
              margin: EdgeInsets.zero,
              color: colors.surface,
              elevation: 0,
              shape: cardOutline(theme, radius: 12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 3,
                ),
                child: businessPerformance,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _summary(
                      context,
                      'total-count',
                      ms ? 'Bahan' : 'Ingredients',
                      '$totalItems',
                      Icons.inventory_2_outlined,
                      onInventoryTap,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _summary(
                      context,
                      'active-menu-count',
                      ms ? 'Menu aktif' : 'Active Menu',
                      activeMenus,
                      Icons.restaurant_menu,
                      onMenuTap,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _summary(
                      context,
                      'low-stock-count',
                      ms ? 'Stok rendah' : 'Low Stock',
                      '$lowStock',
                      Icons.warning_amber_rounded,
                      onLowStockTap,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            briefing,
            const SizedBox(height: AppSpacing.md),
            recommendations,
            const SizedBox(height: AppSpacing.md),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.md),
            recentActivity,
          ],
        ),
      ),
    );
  }
}
