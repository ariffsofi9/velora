import 'package:flutter/material.dart';

import '../../../widgets/inventory_activity_labels.dart';
import '../../../widgets/loading_skeleton.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../models/workspace_activity.dart';
import '../../../repositories/workspace_activity_repository.dart';
import '../../../services/workspace_session.dart';

class RecentActivityCard extends StatefulWidget {
  final WorkspaceSession? workspaceSession;
  final WorkspaceActivityRepository? activityRepository;
  final VoidCallback? onViewAll;

  const RecentActivityCard({
    super.key,
    this.workspaceSession,
    this.activityRepository,
    this.onViewAll,
  });

  @override
  State<RecentActivityCard> createState() => _RecentActivityCardState();
}

class _RecentActivityCardState extends State<RecentActivityCard> {
  Future<WorkspaceActivityPage>? _page;

  bool get _valid =>
      widget.workspaceSession != null &&
      widget.workspaceSession!.canReadCached &&
      identical(widget.activityRepository?.session, widget.workspaceSession);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant RecentActivityCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.activityRepository, widget.activityRepository)) {
      _load();
    }
  }

  void _load() {
    _page = _valid ? widget.activityRepository!.getActivities() : null;
  }

  String _formatType(BuildContext context, WorkspaceActivity activity) =>
      switch (activity.type) {
        WorkspaceActivityType.inventoryCreated => 'Item Added',
        WorkspaceActivityType.inventoryUpdated => 'Item Updated',
        WorkspaceActivityType.inventoryUpdateNoop => 'Update Checked',
        WorkspaceActivityType.inventoryStockAdjusted =>
          activity.direction == 'in' ? 'Stock In' : 'Stock Out',
        WorkspaceActivityType.inventoryArchived =>
          InventoryActivityLabels.removed(context),
        WorkspaceActivityType.inventoryRestored => 'Item Restored',
      };

  IconData _icon(WorkspaceActivity activity) => switch (activity.type) {
    WorkspaceActivityType.inventoryCreated => Icons.add,
    WorkspaceActivityType.inventoryUpdated => Icons.edit_outlined,
    WorkspaceActivityType.inventoryUpdateNoop => Icons.check_circle_outline,
    WorkspaceActivityType.inventoryStockAdjusted =>
      activity.direction == 'in' ? Icons.south_west : Icons.north_east,
    WorkspaceActivityType.inventoryArchived =>
      InventoryActivityLabels.removalIcon,
    WorkspaceActivityType.inventoryRestored => Icons.history_rounded,
  };

  Color _color(BuildContext context, WorkspaceActivity activity) {
    final colors = Theme.of(context).colorScheme;

    if (activity.type == WorkspaceActivityType.inventoryStockAdjusted) {
      if (activity.direction == 'in') {
        return colors.brightness == Brightness.dark
            ? AppDarkColors.success
            : AppColors.success;
      }

      return colors.primary;
    }

    if (activity.type == WorkspaceActivityType.inventoryUpdated) {
      return colors.onSurfaceVariant;
    }

    return colors.primary;
  }

  String _timeAgo(BuildContext context, DateTime time) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final diff = DateTime.now().difference(time);

    if (diff.inMinutes < 1) return ms ? 'Baru sahaja' : 'Just now';
    if (diff.inMinutes < 60) {
      return ms ? '${diff.inMinutes} minit lalu' : '${diff.inMinutes} min ago';
    }

    if (diff.inHours < 24) {
      return ms
          ? '${diff.inHours} jam lalu'
          : '${diff.inHours} ${diff.inHours == 1 ? 'hr' : 'hrs'} ago';
    }

    return ms
        ? '${diff.inDays} hari lalu'
        : '${diff.inDays} ${diff.inDays == 1 ? 'day' : 'days'} ago';
  }

  String _quantity(WorkspaceActivity activity) {
    if (activity.type != WorkspaceActivityType.inventoryStockAdjusted) {
      return '';
    }

    final sign = activity.direction == 'in' ? '+' : '\u2212';

    return '$sign${activity.quantity} ${activity.unit}';
  }

  Widget _emptyState(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.history_rounded,
              size: 23,
              color: colors.onSurfaceVariant.withValues(alpha: .65),
            ),
            const SizedBox(height: 8),
            Text(
              ms ? 'Belum ada aktiviti' : 'No activity yet',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              ms
                  ? 'Perubahan inventori anda akan dipaparkan di sini.'
                  : 'Your inventory changes will appear here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w400,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _activityRow(BuildContext context, WorkspaceActivity activity) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = _color(context, activity);

    final itemName = InventoryActivityLabels.itemName(
      context,
      activity.itemName,
    );
    final operation = _formatType(context, activity);
    final quantity = _quantity(activity);
    final time = _timeAgo(context, activity.createdAt);

    final nameStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w500,
      color: colors.onSurface,
    );

    final detailStyle = theme.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w400,
      color: colors.onSurfaceVariant,
    );

    final quantityStyle = theme.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w400,
      color: color,
    );

    final isStockMovement =
        activity.type == WorkspaceActivityType.inventoryStockAdjusted;

    final iconTile = Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isStockMovement
            ? color.withValues(alpha: .09)
            : colors.onSurfaceVariant.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Icon(_icon(activity), color: color, size: 15),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

        final compact = constraints.maxWidth / scale < 250;

        final details = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(itemName, style: nameStyle),
            const SizedBox(height: 4),
            Text(operation, style: detailStyle),
          ],
        );

        if (compact) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              iconTile,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    details,
                    const SizedBox(height: 5),
                    if (quantity.isNotEmpty)
                      Text(quantity, style: quantityStyle),
                    Text(time, style: detailStyle),
                  ],
                ),
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            iconTile,
            const SizedBox(width: 11),
            Expanded(flex: 3, child: details),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (quantity.isNotEmpty) ...[
                    Text(
                      quantity,
                      textAlign: TextAlign.end,
                      style: quantityStyle,
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(time, textAlign: TextAlign.end, style: detailStyle),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;

    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  ms ? 'Aktiviti Terkini' : 'Recent Activity',
                  style: text.titleMedium?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (widget.onViewAll != null)
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const ValueKey('open-activity'),
                      onPressed: widget.onViewAll,
                      style: TextButton.styleFrom(
                        foregroundColor: colors.primary,
                        padding: EdgeInsets.zero,
                        textStyle: text.bodySmall?.copyWith(
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              ms ? 'Lihat semua' : 'View all',
                              textAlign: TextAlign.end,
                              style: text.bodySmall?.copyWith(
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right, size: 14),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (widget.workspaceSession == null)
            Text(
              ms
                  ? 'Buka Aktiviti untuk melihat sejarah inventori ruang kerja anda.'
                  : 'Open Activity to view your workspace inventory history.',
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            )
          else
            FutureBuilder<WorkspaceActivityPage>(
              key: ObjectKey(_page),
              future: _page,
              builder: (context, snapshot) {
                if (!_valid || snapshot.hasError) {
                  return Column(
                    children: [
                      Text(
                        ms
                            ? 'Aktiviti terkini tidak dapat dimuatkan buat masa ini.'
                            : 'Recent activity cannot load right now.',
                        style: text.bodySmall?.copyWith(color: colors.error),
                      ),
                      if (_valid)
                        TextButton(
                          onPressed: () => setState(_load),
                          child: Text(ms ? 'Cuba lagi' : 'Retry'),
                        ),
                    ],
                  );
                }

                if (!snapshot.hasData) {
                  return LoadingSkeleton(
                    key: const ValueKey('recent-activity-loading'),
                    label: ms
                        ? 'Memuatkan aktiviti terkini'
                        : 'Loading recent activity',
                    child: const SkeletonRows(
                      count: 3,
                      leadingSize: 28,
                      rowHeight: 56,
                    ),
                  );
                }

                final docs = [...snapshot.data!.activities]
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                final visible = docs.take(5).toList();

                if (visible.isEmpty) {
                  return _emptyState(context);
                }

                return Column(
                  children: [
                    for (final doc in visible)
                      Container(
                        key: ValueKey('recent-${doc.id}'),
                        constraints: const BoxConstraints(minHeight: 64),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: colors.outlineVariant,
                              width: .7,
                            ),
                          ),
                        ),
                        child: _activityRow(context, doc),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
