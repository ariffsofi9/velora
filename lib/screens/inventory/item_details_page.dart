import 'package:velora/core/layout/app_responsive.dart';
import 'package:velora/logic/inventory_quantity_display.dart';
import 'widgets_inventory/item_detail_hero.dart';
import '../../core/theme/app_tokens.dart';

import 'package:flutter/material.dart';

import '../../models/inventory_item.dart';
import '../../logic/item_history_controller.dart';
import '../../logic/low_stock_policy.dart';
import '../../repositories/workspace_activity_repository.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_inventory_movement_repository.dart';
import '../../services/workspace_inventory_update_service.dart';
import '../../services/workspace_inventory_stock_service.dart';
import '../../services/workspace_inventory_lifecycle_service.dart';
import '../../services/workspace_session.dart';
import 'edit_item_page.dart';
import 'stock/stock_adjustment_page.dart';
import 'stock/stock_history_page.dart';
import 'utils_inventory/expiry_helper.dart';
import 'widgets_inventory/inventory_lifecycle_action.dart';

class ItemDetailsPage extends StatelessWidget {
  final InventoryItem item;
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final WorkspaceInventoryUpdater? updater;
  final WorkspaceInventoryStockAdjuster? stockAdjuster;
  final WorkspaceInventoryMovementReader? movementReader;
  final WorkspaceInventoryLifecycleManager? lifecycleManager;
  final WorkspaceActivityReader? activityReader;

  const ItemDetailsPage({
    super.key,
    required this.item,
    this.workspaceSession,
    this.repository,
    this.updater,
    this.stockAdjuster,
    this.movementReader,
    this.lifecycleManager,
    this.activityReader,
  });

  bool get _hasVerifiedContext =>
      workspaceSession != null &&
      workspaceSession!.canReadCached &&
      (repository == null || identical(repository!.session, workspaceSession));

  void _showMutationsUnavailable(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Inventory changes are unavailable until secure workspace updates are enabled.',
        ),
      ),
    );
  }

  bool get hasImage => item.imageUrl.trim().isNotEmpty;

  IconData _icon(String category) => inventoryDetailCategoryIcon(category);

  Color _iconBg(String category) {
    final value = category.toLowerCase();

    if (value.contains('dairy')) return AppColors.nude;
    if (value.contains('meat')) return AppColors.nude;
    if (value.contains('vegetable')) return AppColors.nude;
    if (value.contains('fruit')) return AppColors.nude;
    if (value.contains('grain')) return AppColors.nude;

    return AppColors.nude;
  }

  Color _iconColor(String category) {
    final value = category.toLowerCase();

    if (value.contains('dairy')) return AppColors.primary;
    if (value.contains('meat')) return AppColors.primary;
    if (value.contains('vegetable')) return AppColors.primary;
    if (value.contains('fruit')) return AppColors.primary;
    if (value.contains('grain')) return AppColors.primary;

    return AppColors.primary;
  }

  String _dateText(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _goToEdit(BuildContext context) async {
    if (workspaceSession?.limitedOffline == true ||
        !_hasVerifiedContext ||
        item.id.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Editing requires a verified workspace item.'),
        ),
      );
      return;
    }
    if (updater == null) {
      _showMutationsUnavailable(context);
      return;
    }
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditItemPage(
          item: item,
          workspaceSession: workspaceSession,
          repository: repository,
          updater: updater,
        ),
      ),
    );
    if (updated == true && context.mounted) Navigator.pop(context, true);
  }

  Future<void> _goToStock(
    BuildContext context,
    StockAdjustmentType type,
  ) async {
    if (workspaceSession?.limitedOffline == true ||
        !_hasVerifiedContext ||
        item.id.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stock adjustments require a verified workspace item.'),
        ),
      );
      return;
    }
    if (stockAdjuster == null) {
      _showMutationsUnavailable(context);
      return;
    }
    final adjusted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => type == StockAdjustmentType.stockIn
            ? StockInPage(
                item: item,
                workspaceSession: workspaceSession,
                repository: repository,
                adjuster: stockAdjuster,
              )
            : StockOutPage(
                item: item,
                workspaceSession: workspaceSession,
                repository: repository,
                adjuster: stockAdjuster,
              ),
      ),
    );
    if (adjusted == true && context.mounted) Navigator.pop(context, true);
  }

  void _goToHistory(BuildContext context) {
    if (!_hasVerifiedContext || item.id.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stock history requires a verified workspace item.'),
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StockHistoryPage(
          item: item,
          workspaceSession: workspaceSession!,
          movementReader: movementReader,
          activityReader: activityReader,
        ),
      ),
    );
  }

  InventoryLifecycleActionButton _lifecycleAction(BuildContext context) =>
      InventoryLifecycleActionButton(
        item: item,
        workspaceSession: workspaceSession,
        manager: lifecycleManager,
        inOverflow: !item.isArchived,
        onChanged: () {
          if (ModalRoute.of(context)?.isCurrent == true) {
            Navigator.pop(context, true);
          }
        },
        onReload: () => Navigator.pop(context, true),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: workspaceSession ?? const AlwaysStoppedAnimation<bool>(true),
    builder: (context, _) => _buildContent(context),
  );

  Widget _buildContent(BuildContext context) {
    if (workspaceSession != null && !_hasVerifiedContext) {
      return Scaffold(
        appBar: AppBar(title: const Text('Item Details')),
        body: const Center(
          child: Text('Workspace access could not be verified.'),
        ),
      );
    }
    final width = MediaQuery.of(context).size.width;
    final isSmall = width < 370;

    final expiryText = ExpiryHelper.daysLeftText(item.expiryDate);
    final expiryColor = ExpiryHelper.statusColor(item.expiryDate);
    final expiryBg = ExpiryHelper.statusBgColor(item.expiryDate);
    final stockAttention = LowStockPolicy.attention(item);
    final colors = Theme.of(context).colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';

    Widget infoRow(String label, String value, {Color? valueColor}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: valueColor ?? colors.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        actions: [
          if (!item.isArchived &&
              _hasVerifiedContext &&
              lifecycleManager != null)
            _lifecycleAction(context),
        ],
        title: const Text(
          'Item Details',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: Center(
        child: AdaptivePageWidth(
          portraitMaxWidth: 720,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              isSmall ? 16 : 22,
              8,
              isSmall ? 16 : 22,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              ItemDetailHero(
                item: item,
                hasImage: hasImage,
                icon: _icon(item.category),
                iconBg: _iconBg(item.category),
                iconColor: _iconColor(item.category),
                expiryText: expiryText,
                expiryColor: expiryColor,
                expiryBg: expiryBg,
                isSmall: isSmall,
                showExpiryBadge: false,
              ),
              if (!item.isArchived && workspaceSession?.limitedOffline != true)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _goToEdit(context),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: Text(
                      Localizations.localeOf(context).languageCode == 'ms'
                          ? 'Sunting Item'
                          : 'Edit Item',
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.brightness == Brightness.light
                      ? AppColors.card
                      : colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    infoRow(
                      ms ? 'Stok semasa' : 'Current Stock',
                      inventoryQuantityDisplay(
                        item.quantity,
                        item.unit,
                        compact: true,
                      ),
                    ),
                    infoRow(
                      ms ? 'Status stok' : 'Stock status',
                      stockAttention?.label ?? (ms ? 'Dalam stok' : 'In stock'),
                      valueColor: stockAttention == null
                          ? (colors.brightness == Brightness.dark
                                ? AppDarkColors.success
                                : AppColors.success)
                          : colors.onSurface,
                    ),
                  ],
                ),
              ),
              if (!item.isArchived &&
                  workspaceSession?.limitedOffline != true) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () =>
                            _goToStock(context, StockAdjustmentType.stockIn),

                        child: Text(
                          Localizations.localeOf(context).languageCode == 'ms'
                              ? 'Stok Masuk'
                              : 'Stock In',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style:
                            OutlinedButton.styleFrom(
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              backgroundColor: Colors.transparent,
                              side: BorderSide(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              minimumSize: const Size(0, 44),
                              textStyle: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ).copyWith(
                              side: WidgetStateProperty.resolveWith((states) {
                                final colors = Theme.of(context).colorScheme;

                                return BorderSide(
                                  color: states.contains(WidgetState.disabled)
                                      ? colors.outlineVariant
                                      : colors.primary,
                                );
                              }),
                            ),

                        onPressed: item.quantity == 0
                            ? null
                            : () => _goToStock(
                                context,
                                StockAdjustmentType.stockOut,
                              ),

                        child: Text(
                          Localizations.localeOf(context).languageCode == 'ms'
                              ? 'Stok Keluar'
                              : 'Stock Out',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Text(
                Localizations.localeOf(context).languageCode == 'ms'
                    ? 'Penyimpanan & Luput'
                    : 'Storage & Expiry',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              infoRow(
                ms ? 'Tarikh Simpan' : 'Stored On',
                _dateText(item.createdAt),
              ),
              const Divider(height: 8),
              infoRow(
                ms ? 'Tarikh Luput' : 'Expiry Date',
                _dateText(item.expiryDate),
              ),
              infoRow(
                ms ? 'Status luput' : 'Expiry status',
                expiryText,
                valueColor: expiryColor,
              ),
              if (workspaceSession?.isActive == true &&
                  workspaceSession?.isOwner == true &&
                  _hasVerifiedContext) ...[
                const SizedBox(height: AppSpacing.md),
                infoRow(
                  ms ? 'Kos bahan' : 'Ingredient cost',
                  ms ? 'Belum tersedia' : 'Unavailable',
                ),
              ],
              const SizedBox(height: 10),
              TextButton(
                key: const ValueKey('open-stock-history'),
                onPressed: () => _goToHistory(context),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 0,
                    vertical: 8,
                  ),
                  minimumSize: const Size(48, 48),
                  alignment: Alignment.centerLeft,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        ms ? 'Sejarah Item' : 'Item History',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      ms ? 'Lihat semua' : 'View all',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (_hasVerifiedContext && item.id.trim().isNotEmpty)
                _ItemHistoryPreview(
                  session: workspaceSession!,
                  itemId: item.id,
                  movementReader: movementReader,
                  activityReader: activityReader,
                  onOpen: () => _goToHistory(context),
                ),
              if (item.isArchived &&
                  _hasVerifiedContext &&
                  lifecycleManager != null)
                _lifecycleAction(context),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemHistoryPreview extends StatefulWidget {
  final WorkspaceSession session;
  final String itemId;
  final WorkspaceInventoryMovementReader? movementReader;
  final WorkspaceActivityReader? activityReader;
  final VoidCallback onOpen;

  const _ItemHistoryPreview({
    required this.session,
    required this.itemId,
    required this.movementReader,
    required this.activityReader,
    required this.onOpen,
  });

  @override
  State<_ItemHistoryPreview> createState() => _ItemHistoryPreviewState();
}

class _ItemHistoryPreviewState extends State<_ItemHistoryPreview> {
  late ItemHistoryController _controller;

  @override
  void initState() {
    super.initState();
    _configure();
  }

  void _configure() {
    final session = widget.session;
    _controller = ItemHistoryController(
      session: session,
      itemId: widget.itemId,
      movementReader:
          widget.movementReader ??
          WorkspaceInventoryMovementRepository(session: session),
      activityReader:
          widget.activityReader ??
          WorkspaceActivityRepository(session: session),
    )..loadMore();
  }

  @override
  void didUpdateWidget(covariant _ItemHistoryPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session) ||
        oldWidget.itemId != widget.itemId ||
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
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final records = _controller.records.take(3).toList(growable: false);
        final message = !_controller.allowed
            ? (ms ? 'Sejarah tidak tersedia.' : 'History unavailable.')
            : _controller.loading
            ? (ms ? 'Memuatkan sejarah…' : 'Loading history…')
            : _controller.error != null
            ? (ms
                  ? 'Sebahagian sejarah tidak dapat dimuatkan.'
                  : 'Some history could not be loaded.')
            : _controller.complete && records.isEmpty
            ? (ms ? 'Tiada sejarah item lagi.' : 'No item history yet.')
            : !_controller.complete && records.length < 3
            ? (ms
                  ? 'Sejarah lanjut mungkin tersedia.'
                  : 'More history may be available.')
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final record in records)
              UnifiedItemHistoryRow(
                key: ValueKey('preview-${record.key}'),
                record: record,
                currentUid: widget.session.uid,
                onOpenHistory: widget.onOpen,
              ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        );
      },
    );
  }
}
