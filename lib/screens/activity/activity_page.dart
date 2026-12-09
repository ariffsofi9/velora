import 'package:flutter/material.dart';

import '../../widgets/loading_skeleton.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/workspace_activity.dart';
import '../../repositories/workspace_activity_repository.dart';
import '../../services/workspace_session.dart';

enum _ActivityFilter { all, stockIn, stockOut, other }

class ActivityPage extends StatefulWidget {
  final WorkspaceSession workspaceSession;
  final WorkspaceActivityReader? activityReader;
  final ({String id, String name})? item;

  const ActivityPage({
    super.key,
    required this.workspaceSession,
    this.activityReader,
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

  @override
  void initState() {
    super.initState();
    _configureReader();
    _loadFirstPage();
  }

  @override
  void didUpdateWidget(covariant ActivityPage oldWidget) {
    super.didUpdateWidget(oldWidget);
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

  void _configureReader() {
    _reader =
        widget.activityReader ??
        WorkspaceActivityRepository(session: widget.workspaceSession);
  }

  Future<void> _loadFirstPage() => _loadPage();
  Future<void> _loadMore() => _loadPage(append: true);

  Future<void> _loadPage({bool append = false}) async {
    final cursor = append ? _cursor : null;
    if (_loading || _loadingMore || (append && cursor == null)) return;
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
        if (!append) _activities.clear();
        final ids = _activities.map((activity) => activity.id).toSet();
        _activities.addAll(
          page.activities.where(
            (activity) =>
                (itemId == null || activity.itemId == itemId) &&
                ids.add(activity.id),
          ),
        );
        _cursor = page.nextCursor;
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
        } else {
          _failure = failure;
        }
      });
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
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (allowed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Text(
                      widget.item == null
                          ? 'Track changes to your inventory.'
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
                        _filterChip(_ActivityFilter.stockIn, 'Stock In'),
                        _filterChip(_ActivityFilter.stockOut, 'Stock Out'),
                        _filterChip(_ActivityFilter.other, 'Other'),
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

    final stock = activity.type == WorkspaceActivityType.inventoryStockAdjusted;

    return switch (_filter) {
      _ActivityFilter.all => true,
      _ActivityFilter.stockIn => stock && activity.direction == 'in',
      _ActivityFilter.stockOut => stock && activity.direction == 'out',
      _ActivityFilter.other => !stock,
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
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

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

    return ListView(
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
        if (_cursor != null)
          Center(
            child: OutlinedButton(
              key: const ValueKey('activity-load-more'),
              onPressed: _loadingMore ? null : _loadMore,
              child: _loadingMore
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_loadMoreFailure == null ? 'Load More' : 'Retry'),
            ),
          )
        else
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
  final String? verifiedItemName;

  const _ActivityCard({
    super.key,
    required this.activity,
    required this.currentUid,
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

  String get _quantity {
    if (!_stock) return '';
    final sign = _stockIn ? '+' : '\u2212';
    return '$sign${activity.quantity} ${activity.unit}';
  }

  IconData _icon() => switch (activity.type) {
    WorkspaceActivityType.inventoryCreated => Icons.add,
    WorkspaceActivityType.inventoryUpdated => Icons.edit_outlined,
    WorkspaceActivityType.inventoryUpdateNoop => Icons.check_circle_outline,
    WorkspaceActivityType.inventoryStockAdjusted =>
      _stockIn ? Icons.south_west : Icons.north_east,
    WorkspaceActivityType.inventoryArchived => Icons.archive_outlined,
    WorkspaceActivityType.inventoryRestored => Icons.unarchive_outlined,
  };

  String _title() => switch (activity.type) {
    WorkspaceActivityType.inventoryCreated => 'Item Created',
    WorkspaceActivityType.inventoryUpdated => 'Item Updated',
    WorkspaceActivityType.inventoryUpdateNoop => 'Update Checked',
    WorkspaceActivityType.inventoryStockAdjusted =>
      _stockIn ? 'Stock In' : 'Stock Out',
    WorkspaceActivityType.inventoryArchived => 'Item Archived',
    WorkspaceActivityType.inventoryRestored => 'Item Restored',
  };

  Widget _details(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final details = <String>[
      'By: ${activity.actorUid == widget.currentUid ? 'You' : 'Team member'}',
      if (activity.type == WorkspaceActivityType.inventoryCreated)
        'Initial quantity: ${activity.quantity} ${activity.unit}',
      if (activity.type == WorkspaceActivityType.inventoryUpdated)
        activity.changedFields.isEmpty
            ? 'Metadata updated'
            : 'Changed fields: ${activity.changedFields.join(', ')}',
      if (activity.type == WorkspaceActivityType.inventoryUpdateNoop)
        'Item was already current',
      if (_stock && activity.previousQuantity != null)
        'Stock: ${activity.previousQuantity} \u2192 ${activity.resultingQuantity} ${activity.unit}',
      if (activity.type == WorkspaceActivityType.inventoryArchived)
        'Moved to Archived Items',
      if (activity.type == WorkspaceActivityType.inventoryRestored)
        'Returned to active inventory',
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(left: 40, bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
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

    final historicalName = activity.itemName?.trim();
    final fallbackName = widget.verifiedItemName?.trim();

    final name = historicalName != null && historicalName.isNotEmpty
        ? historicalName
        : fallbackName != null && fallbackName.isNotEmpty
        ? fallbackName
        : 'Inventory item';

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
            onTap: () => setState(() => _expanded = !_expanded),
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
                          child: Icon(_icon(), color: color, size: 15),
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
                              Text(
                                '${_title()} \u00B7 $time',
                                style: detailStyle,
                              ),
                              if (compact && _quantity.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(_quantity, style: quantityStyle),
                              ],
                            ],
                          ),
                        ),
                        if (!compact && _quantity.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                _quantity,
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
