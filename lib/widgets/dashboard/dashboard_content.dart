import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../logic/low_stock_policy.dart';
import 'dashboard_quick_action_card.dart';
import 'inventory_overview.dart';
import 'dashboard_header.dart';
import 'inventory_health_card.dart';

/// Presentation only; live values, streams and navigation stay with the page.
class DashboardContent extends StatelessWidget {
  final String? firstName;
  final String? photoUrl;
  final Widget? avatar;
  final String? businessIdentity;
  final int expired;
  final int totalItems;
  final int nearExpiry;
  final int lowStock;
  final int outOfStock;
  final Widget notificationBell;
  final Widget recentActivity;
  final VoidCallback onAddTap;
  final VoidCallback onInventoryTap;
  final VoidCallback onSuggestionTap;
  final VoidCallback onAlertTap;
  final ValueChanged<StockAttention>? onStockAlertTap;
  final VoidCallback? onStockInTap;
  final VoidCallback? onStockOutTap;
  final bool showInventoryHealth;
  const DashboardContent({
    super.key,
    this.firstName,
    this.photoUrl,
    this.avatar,
    this.businessIdentity,
    this.expired = 0,
    required this.totalItems,
    required this.nearExpiry,
    required this.lowStock,
    this.outOfStock = 0,
    required this.notificationBell,
    required this.recentActivity,
    required this.onAddTap,
    required this.onInventoryTap,
    required this.onSuggestionTap,
    required this.onAlertTap,
    this.onStockAlertTap,
    this.onStockInTap,
    this.onStockOutTap,
    this.showInventoryHealth = true,
  });

  Widget _action(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) => Expanded(
    child: DashboardQuickActionCard(
      icon: icon,
      title: title,
      color: Theme.of(context).colorScheme.primary,
      onTap: onTap,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final split =
            constraints.maxWidth >= AppLayout.dashboardSplitWidth &&
            MediaQuery.textScalerOf(context).scale(14) <= 19;
        final inset = AppLayout.pageMargin(constraints.maxWidth);
        final summary = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InventoryOverview(
              total: totalItems,
              nearExpiry: nearExpiry,
              lowStock: lowStock,
              outOfStock: outOfStock,
              expired: expired,
              onTap: onInventoryTap,
              onStockTap: onStockAlertTap,
            ),
            if (showInventoryHealth) ...[
              const SizedBox(height: 10),
              InventoryHealthCard(
                total: totalItems,
                expired: expired,
                onTap: onAlertTap,
                nearExpiry: nearExpiry,
                lowStock: lowStock,
                outOfStock: outOfStock,
              ),
            ],
            const SizedBox(height: 18),
            Text(
              'Quick Actions',
              style: text.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, size) {
                final four =
                    size.maxWidth >= 300 &&
                    MediaQuery.textScalerOf(context).scale(12) <= 16;
                final actions = [
                  _action(context, 'Add Item', Icons.add_rounded, onAddTap),
                  _action(
                    context,
                    onStockInTap == null ? 'Inventory' : 'Stock In',
                    onStockInTap == null
                        ? Icons.inventory_2_outlined
                        : Icons.add_box_outlined,
                    onStockInTap ?? onInventoryTap,
                  ),
                  if (onStockOutTap != null)
                    _action(
                      context,
                      'Stock Out',
                      Icons.outbox_outlined,
                      onStockOutTap!,
                    ),
                  _action(
                    context,
                    'Discover AI',
                    Icons.explore_outlined,
                    onSuggestionTap,
                  ),
                  if (onStockOutTap == null)
                    _action(
                      context,
                      'Alerts',
                      Icons.notifications_outlined,
                      onAlertTap,
                    ),
                ];
                Widget row(List<Widget> items) => IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.md),
                        items[i],
                      ],
                    ],
                  ),
                );
                if (four) return row(actions);
                return Column(
                  children: [
                    for (var index = 0; index < actions.length; index += 2) ...[
                      if (index > 0) const SizedBox(height: 10),
                      row(actions.skip(index).take(2).toList()),
                    ],
                  ],
                );
              },
            ),
          ],
        );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.dashboardMaxWidth,
            ),
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: inset,
                vertical: AppSpacing.lg,
              ),
              children: [
                DashboardHeader(
                  notificationBell: notificationBell,
                  firstName: firstName,
                  photoUrl: photoUrl,
                  avatar: avatar,
                  businessIdentity: businessIdentity,
                ),
                const SizedBox(height: 18),
                if (split)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: summary),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(flex: 2, child: recentActivity),
                    ],
                  )
                else ...[
                  summary,
                  const SizedBox(height: 18),
                  recentActivity,
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
