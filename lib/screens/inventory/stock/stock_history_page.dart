import 'package:velora/core/layout/app_responsive.dart';
import 'package:velora/logic/inventory_quantity_display.dart';
import '../widgets_inventory/catalog_ingredient_text.dart';
import '../../../repositories/workspace_activity_repository.dart';
import '../../../logic/item_history_controller.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../logic/item_history_merge.dart';
import '../../../models/workspace_activity.dart';
import '../../../widgets/inventory_activity_labels.dart';

import 'package:flutter/material.dart';
import '../widgets_inventory/item_detail_hero.dart';

import '../../../models/inventory_item.dart';
import '../../../models/inventory_movement.dart';
import '../../../repositories/workspace_inventory_movement_repository.dart';
import '../../../services/workspace_session.dart';

class StockHistoryPage extends StatefulWidget {
  final InventoryItem item;
  final WorkspaceSession workspaceSession;
  final WorkspaceInventoryMovementReader? movementReader;
  final WorkspaceActivityReader? activityReader;

  const StockHistoryPage({
    super.key,
    required this.item,
    required this.workspaceSession,
    this.movementReader,
    this.activityReader,
  });

  @override
  State<StockHistoryPage> createState() => _UnifiedStockHistoryState();
}

class UnifiedItemHistoryContent extends StatefulWidget {
  final ItemHistoryController controller;
  final InventoryItem item;

  const UnifiedItemHistoryContent({
    super.key,
    required this.controller,
    required this.item,
  });

  @override
  State<UnifiedItemHistoryContent> createState() =>
      _UnifiedItemHistoryContentState();
}

enum _HistoryFilter { all, stockIn, stockOut }

class _UnifiedItemHistoryContentState extends State<UnifiedItemHistoryContent> {
  _HistoryFilter _filter = _HistoryFilter.all;

  bool _matches(ItemHistoryRecord<Object> record) {
    return switch (_filter) {
      _HistoryFilter.all => true,
      _HistoryFilter.stockIn =>
        record.kind == ItemHistoryKind.stockIn ||
            record.kind == ItemHistoryKind.initialStock,
      _HistoryFilter.stockOut => record.kind == ItemHistoryKind.stockOut,
    };
  }

  Widget _chip(_HistoryFilter value, String label) {
    final colors = Theme.of(context).colorScheme;
    final selected = value == _filter;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: selected ? colors.onPrimary : colors.onSurface,
      ),
      onSelected: (_) {
        setState(() => _filter = value);
      },
    );
  }

  String _date(DateTime date) =>
      MaterialLocalizations.of(context).formatFullDate(date.toLocal());

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colors = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final ms = Localizations.localeOf(context).languageCode == 'ms';
        if (!controller.allowed) {
          return Center(
            child: Text(ms ? 'Sejarah tidak tersedia' : 'History unavailable'),
          );
        }

        final records = controller.records.where(_matches).toList();
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.depth != 0 ||
                !controller.hasMore ||
                controller.loading ||
                controller.error != null) { return false; }
            final forward = switch (notification) {
              ScrollUpdateNotification(
                :final dragDetails,
                :final scrollDelta,
              ) =>
                dragDetails != null && (scrollDelta ?? 0) > 0,
              OverscrollNotification(:final dragDetails, :final overscroll) =>
                dragDetails != null && overscroll > 0,
              _ => false,
            };
            if (forward && notification.metrics.extentAfter < 180) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted &&
                    identical(widget.controller, controller) &&
                    controller.hasMore &&
                    !controller.loading &&
                    controller.error == null) { controller.loadMore(); }
              });
            }
            return false;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InventoryDetailThumbnail(
                          item: widget.item,
                          dimension: 48,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CatalogIngredientText(
                                widget.item,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                widget.item.category,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${ms ? 'Stok semasa' : 'Current stock'}: ${inventoryQuantityDisplay(widget.item.quantity, widget.item.unit)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _chip(_HistoryFilter.all, ms ? 'Semua' : 'All'),
                        _chip(
                          _HistoryFilter.stockIn,
                          ms ? 'Stok Masuk' : 'Stock In',
                        ),
                        _chip(
                          _HistoryFilter.stockOut,
                          ms ? 'Stok Keluar' : 'Stock Out',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (controller.loading && records.isEmpty)
                const Center(child: CircularProgressIndicator())
              else ...[
                if (controller.error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      ms
                          ? 'Sejarah tidak dapat dimuatkan sepenuhnya. Cuba lagi.'
                          : controller.error!,
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                if (records.isEmpty)
                  Padding(
                    key: controller.complete && controller.records.isEmpty
                        ? const ValueKey('stock-history-empty')
                        : null,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      controller.complete
                          ? (ms
                                ? 'Tiada sejarah yang sepadan'
                                : 'No matching history')
                          : (ms
                                ? 'Tiada rekod sepadan dimuatkan lagi.'
                                : 'No matching records loaded yet.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (var i = 0; i < records.length; i++) ...[
                  if (i == 0 ||
                      !DateUtils.isSameDay(
                        records[i].createdAt.toLocal(),
                        records[i - 1].createdAt.toLocal(),
                      ))
                    Padding(
                      padding: const EdgeInsets.only(top: 16, bottom: 6),
                      child: Text(
                        _date(records[i].createdAt),
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  UnifiedItemHistoryRow(
                    key: ValueKey(
                      records[i].movement != null
                          ? 'movement-${records[i].movement!.id}'
                          : 'activity-${records[i].activity!.id}',
                    ),
                    record: records[i],
                    currentUid: controller.session.uid,
                  ),
                ],
                if (!controller.complete)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      ms
                          ? 'Sejarah lanjut mungkin tersedia.'
                          : 'More history may be available.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (controller.loading && records.isNotEmpty)
                  const Center(
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (controller.hasMore && controller.error != null)
                  OutlinedButton(
                    onPressed: controller.loading ? null : controller.loadMore,
                    child: Text(ms ? 'Cuba lagi' : 'Retry'),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class UnifiedItemHistoryRow extends StatelessWidget {
  final ItemHistoryRecord<Object> record;
  final String currentUid;
  final VoidCallback? onOpenHistory;

  const UnifiedItemHistoryRow({
    super.key,
    required this.record,
    required this.currentUid,
    this.onOpenHistory,
  });

  @override
  Widget build(BuildContext context) {
    final movement = record.movement?.payload as InventoryMovement?;
    final activity = record.activity?.payload as WorkspaceActivity?;

    final colors = Theme.of(context).colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';

    final title = switch (record.kind) {
      ItemHistoryKind.initialStock => ms ? 'Stok Masuk' : 'Stock In',
      ItemHistoryKind.stockIn => ms ? 'Stok Masuk' : 'Stock In',
      ItemHistoryKind.stockOut => ms ? 'Stok Keluar' : 'Stock Out',
      ItemHistoryKind.other => switch (activity?.type) {
        WorkspaceActivityType.inventoryUpdated =>
          ms ? 'Item Dikemas Kini' : 'Item Updated',
        WorkspaceActivityType.inventoryUpdateNoop =>
          ms ? 'Kemas Kini Disemak' : 'Update Checked',
        WorkspaceActivityType.inventoryArchived =>
          InventoryActivityLabels.removed(context),
        WorkspaceActivityType.inventoryRestored =>
          ms ? 'Item Dipulihkan' : 'Item Restored',
        _ => ms ? 'Aktiviti Item' : 'Item Activity',
      },
    };

    final quantity = movement?.quantity ?? activity?.quantity;
    final unit = movement?.unit ?? activity?.unit;

    final actor = movement?.actorUid ?? activity?.actorUid;

    final previous = movement?.previousQuantity ?? activity?.previousQuantity;

    final resulting =
        movement?.resultingQuantity ?? activity?.resultingQuantity;

    final sign = switch (record.kind) {
      ItemHistoryKind.initialStock || ItemHistoryKind.stockIn => '+',
      ItemHistoryKind.stockOut => '\u2212',
      _ => '',
    };

    final showQuantity =
        record.kind != ItemHistoryKind.other &&
        quantity != null &&
        unit != null;

    final localizations = MaterialLocalizations.of(context);
    final date = record.createdAt.toLocal();
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final fullTime = record.kind == ItemHistoryKind.initialStock
        ? '${ms ? 'Pendaftaran item' : 'Item registration'} · ${localizations.formatFullDate(date)}, $time'
        : '${localizations.formatFullDate(date)}, $time';
    final reason = movement?.reason ?? activity?.reason;
    final semanticColor = switch (record.kind) {
      ItemHistoryKind.stockIn =>
        colors.brightness == Brightness.dark
            ? Colors.greenAccent.shade100
            : Colors.green.shade800,
      ItemHistoryKind.stockOut => colors.primary,
      _ => colors.onSurfaceVariant,
    };

    final icon = switch (record.kind) {
      ItemHistoryKind.stockIn => Icons.south_west,
      ItemHistoryKind.stockOut => Icons.north_east,
      ItemHistoryKind.initialStock => Icons.add,
      ItemHistoryKind.other
          when activity?.type == WorkspaceActivityType.inventoryArchived =>
        InventoryActivityLabels.removalIcon,
      ItemHistoryKind.other => Icons.history_outlined,
    };

    final titleRow = Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ),
        if (showQuantity)
          Flexible(
            child: Text(
              '$sign${inventoryQuantityDisplay(quantity, unit, compact: true)}',
              textAlign: TextAlign.end,
              style: TextStyle(color: semanticColor, fontSize: 13),
            ),
          ),
      ],
    );
    final leading = Icon(icon, size: 16, color: semanticColor);
    if (onOpenHistory != null) {
      final compactDate = '${localizations.formatShortDate(date)} \u00b7 $time';

      return InkWell(
        onTap: onOpenHistory,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(top: 2), child: leading),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: colors.onSurface,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (showQuantity) ...[
                          const SizedBox(width: 12),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                '$sign${inventoryQuantityDisplay(quantity, unit, compact: true)}',
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: semanticColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (record.kind == ItemHistoryKind.initialStock || (reason?.trim().isNotEmpty ?? false))
                      Text(record.kind == ItemHistoryKind.initialStock
                          ? (ms ? 'Pendaftaran item' : 'Item registration')
                          : reason!, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      compactDate,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
      collapsedShape: Border(bottom: BorderSide(color: colors.outlineVariant)),
      childrenPadding: const EdgeInsets.only(bottom: 8),
      leading: leading,
      title: titleRow,
      subtitle: Text(fullTime, style: const TextStyle(fontSize: 12)),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(8),
          ),
          child: DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.bodySmall,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (previous != null)
                  Text(
                    '${ms ? 'Stok sebelumnya' : 'Previous stock'}: '
                    '${unit == null ? previous : inventoryQuantityDisplay(previous, unit)}',
                  ),
                if (resulting != null)
                  Text(
                    '${ms ? 'Baki baharu' : 'New balance'}: '
                    '${unit == null ? resulting : inventoryQuantityDisplay(resulting, unit)}',
                  ),
                if (reason != null && reason.trim().isNotEmpty)
                  Text('${ms ? 'Sebab' : 'Reason'}: $reason'),
                if (actor != null && actor.isNotEmpty)
                  Text(
                    '${ms ? 'Dilakukan oleh' : 'Performed by'}: ${actor == currentUid ? (ms ? 'Anda' : 'You') : actor}',
                  ),
                if (activity != null && activity.changedFields.isNotEmpty)
                  Text(
                    '${ms ? 'Medan diubah' : 'Changed fields'}: ${activity.changedFields.join(', ')}',
                  ),
                Text(fullTime),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _UnifiedStockHistoryState extends State<StockHistoryPage> {
  late ItemHistoryController _controller;

  void _configure() {
    _controller = ItemHistoryController(
      session: widget.workspaceSession,
      itemId: widget.item.id,
      movementReader:
          widget.movementReader ??
          WorkspaceInventoryMovementRepository(
            session: widget.workspaceSession,
          ),
      activityReader:
          widget.activityReader ??
          WorkspaceActivityRepository(session: widget.workspaceSession),
    );
    _controller.loadMore();
  }

  @override
  void initState() {
    super.initState();
    _configure();
  }

  @override
  void didUpdateWidget(covariant StockHistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        oldWidget.item.id != widget.item.id ||
        !identical(oldWidget.movementReader, widget.movementReader) ||
        !identical(oldWidget.activityReader, widget.activityReader)) {
      _controller.dispose();
      _configure();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        Localizations.localeOf(context).languageCode == 'ms'
            ? 'Sejarah Item'
            : 'Item History',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: AdaptivePageWidth(
          portraitMaxWidth: 720,
          child: UnifiedItemHistoryContent(
            key: ObjectKey(_controller),
            controller: _controller,
            item: widget.item,
          ),
        ),
      ),
    ),
  );
}
