import 'package:velora/core/layout/app_responsive.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import '../../services/business_insights_service.dart'
    show
        businessMoneyLabel,
        businessObject,
        BusinessSalesCoordinator,
        BusinessInsightsFailure;
import '../../logic/inventory_quantity_codec.dart' show menuGrossMarginLabel;
import '../suggestions/business_insights_page.dart' show BusinessReversalDialog;
import 'package:velora/logic/inventory_quantity_display.dart';
import 'package:flutter/material.dart';

import '../../widgets/inventory_activity_labels.dart';
import '../../widgets/loading_skeleton.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/workspace_activity.dart';
import '../../repositories/workspace_activity_repository.dart';
import '../../services/workspace_session.dart';

enum _ActivityFilter { all, sales, inventory, stockIn, stockOut, other }

class ActivityPage extends StatefulWidget {
  final WorkspaceSession workspaceSession;
  final WorkspaceActivityReader? activityReader;
  final BusinessSalesCoordinator? salesCoordinator;
  final Listenable? revision;
  final ({String id, String name})? item;

  const ActivityPage({
    super.key,
    required this.workspaceSession,
    this.activityReader,
    this.salesCoordinator,
    this.revision,
    this.item,
  });

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  late WorkspaceActivityReader _reader;
  final List<WorkspaceActivity> _activities = [];
  WorkspaceActivityCursor? _cursor;
  WorkspaceActivityFailure? _failure;
  WorkspaceActivityFailure? _loadMoreFailure;
  bool _loading = false;
  bool _loadingMore = false;
  _ActivityFilter _filter = _ActivityFilter.all;
  int _generation = 0;
  late final _detailWorkspace = ValueNotifier(widget.workspaceSession);

  @override
  void initState() {
    super.initState();
    widget.workspaceSession.addListener(_authorityChanged);
    widget.workspaceSession.invalidated.addListener(_authorityChanged);
    widget.revision?.addListener(_revisionChanged);
    _configureReader();
    _loadFirstPage();
  }

  @override
  void didUpdateWidget(covariant ActivityPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) {
      oldWidget.revision?.removeListener(_revisionChanged);
      widget.revision?.addListener(_revisionChanged);
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _detailWorkspace.value = widget.workspaceSession;
      });
      oldWidget.workspaceSession.removeListener(_authorityChanged);
      oldWidget.workspaceSession.invalidated.removeListener(_authorityChanged);
      widget.workspaceSession.addListener(_authorityChanged);
      widget.workspaceSession.invalidated.addListener(_authorityChanged);
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.activityReader, widget.activityReader) ||
        oldWidget.item?.id != widget.item?.id) {
      _generation++;
      _configureReader();
      _activities.clear();
      _cursor = null;
      _failure = null;
      _loadMoreFailure = null;
      _loading = false;
      _loadingMore = false;
      _loadFirstPage();
    }
  }

  void _authorityChanged() {
    if (!mounted) return;
    setState(() {
      _generation++;
      _activities.clear();
      _cursor = null;
      _loading = false;
      _loadingMore = false;
      _failure = null;
      _loadMoreFailure = null;
    });
    if (widget.workspaceSession.canReadCached) _loadFirstPage();
  }

  @override
  void dispose() {
    widget.workspaceSession.removeListener(_authorityChanged);
    widget.workspaceSession.invalidated.removeListener(_authorityChanged);
    widget.revision?.removeListener(_revisionChanged);
    _detailWorkspace.dispose();
    super.dispose();
  }

  Future<void> _reverseSale(WorkspaceActivity activity) async {
    final coordinator = widget.salesCoordinator;
    final session = widget.workspaceSession;
    final revision = session.authorityRevision;
    bool current() =>
        mounted &&
        session.isActive &&
        session.isOwner &&
        revision == session.authorityRevision &&
        identical(session, widget.workspaceSession) &&
        identical(coordinator, widget.salesCoordinator);
    if (coordinator == null ||
        !identical(coordinator.service.workspace, session) ||
        !current() ||
        activity.sale?['canReverse'] != true) {
      return;
    }
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => BusinessReversalDialog(menuName: activity.itemName ?? ''),
    );
    if (reason == null || !current()) return;
    try {
      await coordinator.correct(originalEventId: activity.id, reason: reason);
      if (!current()) return;
      await _loadFirstPage();
    } on BusinessInsightsFailure catch (error) {
      if (!mounted || !current()) return;
      final ms = Localizations.localeOf(context).languageCode == 'ms';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.outcomeUnknown
                ? (ms
                      ? 'Pembalikan belum disahkan. Semak pemulihan jualan di Analisis.'
                      : 'Reversal unconfirmed. Check sales recovery in Insights.')
                : (ms
                      ? 'Pembalikan tidak dapat disahkan.'
                      : 'Unable to confirm reversal.'),
          ),
        ),
      );
    }
  }

  void _configureReader() {
    _reader =
        widget.activityReader ??
        WorkspaceActivityRepository(session: widget.workspaceSession);
  }

  Future<void> _loadFirstPage() => _loadPage();
  Future<void> _loadMore() => _loadPage(append: true);

  bool _revisionDirty = false;
  bool _activityVisible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _activityVisible = ModalRoute.isCurrentOf(context) ?? true;
    if (_activityVisible && _revisionDirty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _revisionDirty) _revisionChanged();
      });
    }
  }

  void _revisionChanged() {
    _revisionDirty = true;
    if (_activityVisible && !_loading && !_loadingMore && widget.workspaceSession.isActive) {
      _loadPage(silent: true);
    }
  }

  Future<void> _loadPage({bool append = false, bool silent = false}) async {
    final cursor = append ? _cursor : null;
    if (_loading || _loadingMore || (append && cursor == null)) return;
    if (silent) _revisionDirty = false;
    final generation = _generation;
    final session = widget.workspaceSession;
    final itemId = widget.item?.id;
    setState(() {
      _loading = !append;
      _loadingMore = append;
      _loadMoreFailure = null;
      if (!append) _failure = null;
    });
    try {
      if (!session.canReadCached) {
        throw const WorkspaceActivityException(
          WorkspaceActivityFailure.permissionDenied,
        );
      }
      if (itemId != null &&
          (itemId.isEmpty ||
              itemId.trim() != itemId ||
              itemId.contains('/') ||
              itemId.length > 128)) {
        throw const WorkspaceActivityException(
          WorkspaceActivityFailure.invalidData,
        );
      }
      final page = await _reader.getActivities(cursor: cursor);
      if (!mounted || generation != _generation) return;
      if (!session.canReadCached) {
        throw const WorkspaceActivityException(
          WorkspaceActivityFailure.permissionDenied,
        );
      }
      if (page.activities.any(
        (activity) => activity.cafeId != session.cafeId,
      )) {
        throw const WorkspaceActivityException(
          WorkspaceActivityFailure.invalidData,
        );
      }
      setState(() {
        if (!append && !silent) _activities.clear();
        if (silent) {
          final refreshedIds = page.activities.map((row) => row.id).toSet();
          _activities.removeWhere((row) => refreshedIds.contains(row.id));
        }
        final ids = _activities.map((activity) => activity.id).toSet();
        final accepted = page.activities.where(
          (activity) => (itemId == null || activity.itemId == itemId) &&
              ids.add(activity.id),
        );
        if (silent) {
          _activities.insertAll(0, accepted);
        } else {
          _activities.addAll(accepted);
          _cursor = page.nextCursor;
        }
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      final failure = !session.canReadCached
          ? WorkspaceActivityFailure.permissionDenied
          : error is WorkspaceActivityException
          ? error.failure
          : WorkspaceActivityFailure.unavailable;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (failure == WorkspaceActivityFailure.permissionDenied) {
          _activities.clear();
          _cursor = null;
          _failure = failure;
        } else if (append) {
          _loadMoreFailure = failure;
        } else if (!silent || _activities.isEmpty) {
          _failure = failure;
        }
      });
    } finally {
      if (mounted && generation == _generation && _revisionDirty) {
        _revisionChanged();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final allowed = widget.workspaceSession.canReadCached;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        titleSpacing: 0,
        title: Text(
          allowed && widget.item != null
              ? 'Activity for ${widget.item!.name}'
              : 'Activity',
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: AdaptivePageWidth(
            portraitMaxWidth: 720,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (allowed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Text(
                      widget.item == null
                          ? 'Review recorded sales and inventory activity.'
                          : 'Track changes to this item.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (allowed && widget.item == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _filterChip(_ActivityFilter.all, 'All'),
                        if (_reader is UnifiedWorkspaceActivityReader) ...[
                          _filterChip(_ActivityFilter.sales, 'Sales'),
                          _filterChip(_ActivityFilter.inventory, 'Inventory'),
                        ] else ...[
                          _filterChip(_ActivityFilter.stockIn, 'Stock In'),
                          _filterChip(_ActivityFilter.stockOut, 'Stock Out'),
                          _filterChip(_ActivityFilter.other, 'Other'),
                        ],
                      ],
                    ),
                  ),
                Expanded(child: _body()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterChip(_ActivityFilter filter, String label) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = _filter == filter;
    if (Localizations.localeOf(context).languageCode == 'ms') {
      label = switch (filter) {
        _ActivityFilter.all => 'Semua',
        _ActivityFilter.sales => 'Jualan',
        _ActivityFilter.inventory => 'Inventori',
        _ => label,
      };
    }

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      labelStyle: theme.textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w400,
        color: selected ? colors.onPrimary : colors.onSurfaceVariant,
      ),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      labelPadding: const EdgeInsets.symmetric(horizontal: 5),
      onSelected: (value) {
        if (value && _filter != filter) {
          setState(() => _filter = filter);
        }
      },
    );
  }

  bool _matchesFilter(WorkspaceActivity activity) {
    if (widget.item != null) return true;

    return switch (_filter) {
      _ActivityFilter.all => true,
      _ActivityFilter.sales => !activity.type.isInventory,
      _ActivityFilter.inventory => activity.type.isInventory,
      _ActivityFilter.stockIn =>
        activity.type == WorkspaceActivityType.inventoryStockAdjusted &&
            activity.direction == 'in',
      _ActivityFilter.stockOut =>
        activity.type == WorkspaceActivityType.inventoryStockAdjusted &&
            activity.direction == 'out',
      _ActivityFilter.other =>
        activity.type != WorkspaceActivityType.inventoryStockAdjusted,
    };
  }

  DateTime _day(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  String _dayLabel(DateTime value) {
    final today = _day(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);

    if (value == today) return 'Today';
    if (value == yesterday) return 'Yesterday';

    return MaterialLocalizations.of(context).formatFullDate(value);
  }

  Widget _dateHeader(DateTime date) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final formatted = MaterialLocalizations.of(context).formatMediumDate(date);

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _dayLabel(date),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  formatted,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(height: 1, thickness: .7, color: colors.outlineVariant),
        ],
      ),
    );
  }

  Widget _body() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (!widget.workspaceSession.canReadCached) {
      return _ActivityState(
        key: const ValueKey('activity-error'),
        icon: Icons.error_outline_rounded,
        title: _failureTitle(WorkspaceActivityFailure.permissionDenied),
        message: _failureMessage(WorkspaceActivityFailure.permissionDenied),
      );
    }

    if (_loading && _activities.isEmpty) {
      return const LoadingRowsView(
        key: ValueKey('activity-loading'),
        label: 'Loading activity',
      );
    }

    if (_failure != null && _activities.isEmpty) {
      return _ActivityState(
        key: const ValueKey('activity-error'),
        icon: Icons.error_outline_rounded,
        title: _failureTitle(_failure!),
        message: _failureMessage(_failure!),
        actionLabel: 'Retry',
        onAction: _loadFirstPage,
      );
    }

    final visible = _activities.where(_matchesFilter).toList()
      ..sort(compareWorkspaceActivities);

    if (visible.isEmpty && _cursor == null) {
      final itemOnly = widget.item != null;
      final filtered = _filter != _ActivityFilter.all;

      return _ActivityState(
        key: const ValueKey('activity-empty'),
        icon: Icons.history_rounded,
        title: itemOnly
            ? 'No activity for this item'
            : filtered
            ? 'No matching activity'
            : 'No activity yet',
        message: itemOnly
            ? 'Recorded changes for this item will appear here.'
            : filtered
            ? 'Try selecting another activity filter.'
            : 'Your inventory changes will appear here.',
      );
    }

    final groups = <DateTime, List<WorkspaceActivity>>{};

    for (final activity in visible) {
      groups
          .putIfAbsent(_day(activity.createdAt), () => <WorkspaceActivity>[])
          .add(activity);
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0) return false;
        final towardEnd = switch (notification) {
          ScrollUpdateNotification(:final dragDetails, :final scrollDelta) =>
            dragDetails != null && (scrollDelta ?? 0) > 0,
          OverscrollNotification(:final dragDetails, :final overscroll) =>
            dragDetails != null && overscroll > 0,
          _ => false,
        };
        if (towardEnd &&
            notification.metrics.extentAfter <= 200 &&
            _cursor != null &&
            _loadMoreFailure == null &&
            !_loading &&
            !_loadingMore) {
          final cursor = _cursor;
          final generation = _generation;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                generation == _generation &&
                identical(cursor, _cursor) &&
                _loadMoreFailure == null) {
              _loadMore();
            }
          });
        }
        return false;
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (_failure != null) ...[
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _failure == WorkspaceActivityFailure.unavailable
                        ? 'Showing last available activity'
                        : _failureMessage(_failure!),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _loading ? null : _loadFirstPage,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ],
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No matching activity in the pages loaded so far.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          for (final group in groups.entries) ...[
            _dateHeader(group.key),
            for (final activity in group.value)
              _ActivityCard(
                key: ValueKey('activity-${activity.id}'),
                activity: activity,
                currentUid: widget.workspaceSession.uid,
                workspace: widget.workspaceSession,
                detailWorkspace: _detailWorkspace,
                useSheet: _reader is UnifiedWorkspaceActivityReader,
                onReverse:
                    activity.sale?['canReverse'] == true &&
                        widget.workspaceSession.isOwner &&
                        widget.salesCoordinator != null
                    ? () => _reverseSale(activity)
                    : null,
                verifiedItemName: widget.item?.id == activity.itemId
                    ? widget.item?.name
                    : null,
              ),
          ],
          if (_loadMoreFailure != null) ...[
            const SizedBox(height: 12),
            Text(
              _failureMessage(_loadMoreFailure!),
              key: const ValueKey('activity-load-more-error'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ],
          const SizedBox(height: 14),
          if (_loadingMore)
            const Center(
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (_loadMoreFailure != null)
            Center(
              child: OutlinedButton(
                key: const ValueKey('activity-load-more'),
                onPressed: _loadingMore ? null : _loadMore,
                child: const Text('Retry'),
              ),
            )
          else if (_cursor == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                "You're up to date",
                key: const ValueKey('activity-end'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _failureTitle(WorkspaceActivityFailure failure) => switch (failure) {
    WorkspaceActivityFailure.permissionDenied => 'Activity unavailable',
    WorkspaceActivityFailure.unavailable => 'Unable to load activity',
    WorkspaceActivityFailure.invalidData => 'Activity data is invalid',
  };

  String _failureMessage(WorkspaceActivityFailure failure) => switch (failure) {
    WorkspaceActivityFailure.permissionDenied =>
      'You no longer have permission to view this activity.',
    WorkspaceActivityFailure.unavailable =>
      'Check your connection and try again.',
    WorkspaceActivityFailure.invalidData =>
      'An activity record could not be read safely.',
  };
}

class _ActivityCard extends StatefulWidget {
  final WorkspaceActivity activity;
  final String currentUid;
  final WorkspaceSession workspace;
  final ValueListenable<WorkspaceSession> detailWorkspace;
  final bool useSheet;
  final VoidCallback? onReverse;
  final String? verifiedItemName;

  const _ActivityCard({
    super.key,
    required this.activity,
    required this.currentUid,
    required this.workspace,
    required this.detailWorkspace,
    required this.useSheet,
    this.onReverse,
    this.verifiedItemName,
  });

  @override
  State<_ActivityCard> createState() => _ActivityCardState();
}

class _ActivityCardState extends State<_ActivityCard> {
  bool _expanded = false;

  WorkspaceActivity get activity => widget.activity;

  bool get _stock =>
      activity.type == WorkspaceActivityType.inventoryStockAdjusted;

  bool get _stockIn => _stock && activity.direction == 'in';

  String _displayQuantity(Object? quantity, Object? unit) =>
      inventoryQuantityDisplay(quantity, unit, compact: widget.useSheet);

  String get _quantity {
    if (activity.sale?['revenueSen'] case final int revenue) {
      return businessMoneyLabel(revenue);
    }
    if (!_stock) return '';
    final sign = _stockIn ? '+' : '\u2212';
    return '$sign${_displayQuantity(activity.quantity, activity.unit)}';
  }

  Widget _stockChanges(BuildContext context, bool ms) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ms ? 'Perubahan stok' : 'Stock Changes'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  "${ms ? 'Sebelum' : 'Before'}\n${_displayQuantity(activity.previousQuantity, activity.unit)}",
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward),
              ),
              Expanded(
                child: Text(
                  "${ms ? 'Selepas' : 'After'}\n${_displayQuantity(activity.resultingQuantity, activity.unit)}",
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showDetails() async {
    final workspace = widget.workspace;
    final revision = workspace.authorityRevision;
    final reverse = widget.onReverse;
    final detailWorkspace = widget.detailWorkspace;
    final shouldReverse = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => ListenableBuilder(
        listenable: Listenable.merge([
          workspace,
          workspace.invalidated,
          detailWorkspace,
        ]),
        builder: (context, _) {
          if (!mounted ||
              !identical(detailWorkspace.value, workspace) ||
              !workspace.canReadCached ||
              workspace.authorityRevision != revision) {
            return const SizedBox.shrink();
          }
          final ms = Localizations.localeOf(context).languageCode == 'ms';
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ms ? 'Butiran aktiviti' : 'Activity Details',
                        ),
                      ),
                      if (reverse != null && workspace.isOwner)
                        PopupMenuButton<bool>(
                          onSelected: (_) => Navigator.pop(sheet, true),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: true,
                              child: Text(
                                ms ? 'Balikkan jualan' : 'Reverse Sale',
                              ),
                            ),
                          ],
                        ),
                      const CloseButton(),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          _stock ? Icons.swap_vert : Icons.receipt_long,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_quantity.isNotEmpty)
                              Text(
                                _quantity,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            Text(
                              InventoryActivityLabels.itemName(
                                context,
                                activity.itemName ?? widget.verifiedItemName,
                              ),
                            ),
                            Text(
                              InventoryActivityLabels.title(
                                context,
                                activity,
                                createdLabel: 'Item Created',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _details(context),
                  if (_stock &&
                      activity.previousQuantity != null &&
                      activity.resultingQuantity != null &&
                      activity.unit != null)
                    _stockChanges(context, ms),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (shouldReverse == true &&
        mounted &&
        workspace.isActive &&
        workspace.isOwner &&
        identical(detailWorkspace.value, workspace) &&
        workspace.authorityRevision == revision) {
      reverse?.call();
    }
  }

  Widget _details(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final previous = activity.previousQuantity;
    final resulting = activity.resultingQuantity;
    final unit = activity.unit;
    final sale = activity.sale;
    final deductions = sale?['linkedDeductions'] as List? ?? const [];
    final details = <String>[
      if (widget.useSheet)
        '${MaterialLocalizations.of(context).formatFullDate(activity.createdAt.toLocal())} ? '
            '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(activity.createdAt.toLocal()))}',
      if (widget.useSheet &&
          sale == null &&
          activity.quantity != null &&
          activity.unit != null)
        _displayQuantity(activity.quantity, activity.unit),
      if (sale != null) ...[
        'Quantity: ${sale['quantity']}',
        'Selling price: ${businessMoneyLabel(sale['unitPriceSen'] as int)}',
        'Revenue: ${businessMoneyLabel(sale['revenueSen'] as int)}',
        'Business date: ${sale['businessDate']}',
        if (widget.workspace.isOwner && sale['unitCostSen'] is int)
          if (sale['unitCostSen'] case final int cost)
            'Recorded cost: ${businessMoneyLabel(cost * (sale['quantity'] as int))}',
        if (widget.workspace.isOwner && sale['grossProfitSen'] is int)
          if (sale['grossProfitSen'] case final int profit) ...[
            'Gross profit: ${businessMoneyLabel(profit)}',
            if (menuGrossMarginLabel(profit, sale['revenueSen'] as int)
                case final margin?)
              'Margin: $margin',
          ],
        if (activity.type == WorkspaceActivityType.saleReversal)
          'Financial-only reversal. Original sale: ${sale['originalEventId']}'
        else if (deductions.isEmpty)
          'Ingredient deduction information unavailable.'
        else ...[
          'Prepare & sell',
          for (final row in deductions)
            '${businessObject(row)['itemId']}: ${businessObject(row)['quantity']} ${businessObject(row)['unit']}',
        ],
      ],
      if (activity.reason case final reason?)
        if (!reason.startsWith('Recipe stock-out ')) 'Reason: $reason',
      if (widget.useSheet)
        Localizations.localeOf(context).languageCode == 'ms'
            ? 'Dilakukan oleh: Ahli pasukan'
            : 'Performed by: Team member'
      else
        'By: ${activity.actorUid == widget.currentUid ? 'You' : 'Team member'}',
      if (activity.type == WorkspaceActivityType.inventoryCreated)
        'Initial quantity: ${_displayQuantity(activity.quantity, activity.unit)}',
      if (activity.type == WorkspaceActivityType.inventoryUpdated)
        activity.changedFields.isEmpty
            ? 'Metadata updated'
            : 'Changed fields: ${activity.changedFields.join(', ')}',
      if (activity.type == WorkspaceActivityType.inventoryUpdateNoop)
        'Item was already current',
      if (!widget.useSheet && _stock && previous != null)
        resulting != null && unit != null
            ? 'Stock: ${_displayQuantity(previous, unit)} \u2192 '
                  '${_displayQuantity(resulting, unit)}'
            : 'Stock: $previous \u2192 $resulting $unit',
      if (activity.type == WorkspaceActivityType.inventoryArchived)
        InventoryActivityLabels.removalDetails(context),
      if (activity.type == WorkspaceActivityType.inventoryRestored)
        'Returned to active inventory',
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(left: 40, bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.useSheet ? colors.surface : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: widget.useSheet
            ? Border.all(
                color: theme.brightness == Brightness.light
                    ? const Color(0xFFAEB7B7)
                    : colors.outline,
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final detail in details)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                detail,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final color = _stockIn
        ? theme.brightness == Brightness.dark
              ? AppDarkColors.success
              : AppColors.success
        : _stock
        ? colors.primary
        : colors.onSurfaceVariant;

    final localTime = activity.createdAt.toLocal();

    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(localTime),
      alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
    );

    final name = InventoryActivityLabels.itemName(
      context,
      activity.itemName ?? widget.verifiedItemName,
    );
    final title = InventoryActivityLabels.title(
      context,
      activity,
      createdLabel: 'Item Created',
    );
    final quantity = _quantity;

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          child: InkWell(
            onTap: widget.useSheet
                ? _showDetails
                : () => setState(() => _expanded = !_expanded),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;

                    final compact = constraints.maxWidth / scale < 240;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: .07),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Icon(
                            InventoryActivityLabels.icon(
                              activity,
                              restoredIcon: Icons.unarchive_outlined,
                            ),
                            color: color,
                            size: 15,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: nameStyle),
                              const SizedBox(height: 3),
                              Text('$title \u00B7 $time', style: detailStyle),
                              if (compact && quantity.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(quantity, style: quantityStyle),
                              ],
                            ],
                          ),
                        ),
                        if (!compact && quantity.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                quantity,
                                textAlign: TextAlign.end,
                                style: quantityStyle,
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        if (_expanded) _details(context),
        Divider(height: 1, thickness: .7, color: colors.outlineVariant),
      ],
    );
  }
}

class _ActivityState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _ActivityState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 28,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (onAction != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}
