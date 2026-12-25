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
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    value,
                    key: ValueKey(id),
                    style: theme.textTheme.titleMedium,
                  ),
                  Icon(icon, color: colors.primary, size: 15),
                ],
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
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          key: const ValueKey('dashboard-sections'),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          greeting(DateTime.now(), firstName, ms: ms),
                          key: const ValueKey('dashboard-greeting'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                      ),
                      if (onWorkspaceTap == null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            name,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        )
                      else
                        TextButton.icon(
                          iconAlignment: IconAlignment.end,
                          onPressed: onWorkspaceTap,
                          icon: const Icon(Icons.expand_more, size: 16),
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          label: Text(
                            name,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                notificationBell,
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Card(
              key: const ValueKey('dashboard-business-overview'),
              margin: EdgeInsets.zero,
              color: theme.brightness == Brightness.light
                  ? const Color(0xFFF6FAFA)
                  : colors.surfaceContainer,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colors.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    businessPerformance,
                    const SizedBox(height: AppSpacing.sm),
                    const Divider(height: 1),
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
                          VerticalDivider(
                            width: 1,
                            color: colors.outlineVariant,
                          ),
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
                          VerticalDivider(
                            width: 1,
                            color: colors.outlineVariant,
                          ),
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
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            briefing,
            const SizedBox(height: AppSpacing.lg),
            recommendations,
            const SizedBox(height: AppSpacing.lg),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.sm),
            recentActivity,
          ],
        ),
      ),
    );
  }
}
