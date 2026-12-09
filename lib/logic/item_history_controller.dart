import 'package:flutter/foundation.dart';

import '../models/inventory_movement.dart';
import '../models/workspace_activity.dart';
import '../repositories/workspace_activity_repository.dart';
import '../repositories/workspace_inventory_movement_repository.dart';
import '../services/workspace_session.dart';
import 'item_history_merge.dart';

class ItemHistoryController extends ChangeNotifier {
  final WorkspaceSession session;
  final String itemId;
  final WorkspaceInventoryMovementReader movementReader;
  final WorkspaceActivityReader activityReader;

  ItemHistoryController({
    required this.session,
    required this.itemId,
    required this.movementReader,
    required this.activityReader,
  }) {
    final movements = movementReader;
    final activities = activityReader;
    if ((movements is WorkspaceInventoryMovementRepository &&
            !identical(movements.session, session)) ||
        (activities is WorkspaceActivityRepository &&
            !identical(activities.session, session))) {
      _blocked = true;
      _error = 'History unavailable';
    }
    session.addListener(_authorityChanged);
  }

  final _entries = <ItemHistoryEntry<Object>>[];
  List<ItemHistoryRecord<Object>> _records = const [];
  List<ItemHistoryRecord<Object>> _preview = const [];

  WorkspaceMovementCursor? _movementCursor;
  WorkspaceActivityCursor? _activityCursor;

  DateTime? _movementFrontier;
  DateTime? _activityFrontier;

  bool _movementComplete = false;
  bool _activityComplete = false;
  bool _loading = false;
  bool _blocked = false;
  bool _disposed = false;

  int _generation = 0;
  String? _error;

  bool get loading => _loading;
  bool get allowed => !_disposed && !_blocked && session.canReadCached;
  String? get error => _error;

  bool get complete => _movementComplete && _activityComplete;

  bool get hasMore => allowed && !complete;

  List<ItemHistoryRecord<Object>> get records => allowed ? _records : const [];

  List<ItemHistoryRecord<Object>> get preview => allowed ? _preview : const [];

  void _publish() {
    _records = _validatedRecords();
    _preview = ItemHistoryMerge.confirmedPreview<Object>(
      records: _records,
      movementsComplete: _movementComplete,
      activitiesComplete: _activityComplete,
      movementFrontier: _movementFrontier,
      activityFrontier: _activityFrontier,
    );
  }

  bool _current(int generation) =>
      !_disposed && generation == _generation && allowed;

  void _clear() {
    _entries.clear();
    _records = const [];
    _preview = const [];
    _movementCursor = null;
    _activityCursor = null;
    _movementFrontier = null;
    _activityFrontier = null;
    _movementComplete = false;
    _activityComplete = false;
  }

  void _authorityChanged() {
    if (_disposed) return;

    if (!session.canReadCached) {
      _generation++;
      _blocked = true;
      _loading = false;
      _clear();
      _error = 'History unavailable';
    } else if (session.limitedOffline && _loading) {
      _generation++;
      _loading = false;
      _clear();
      _error = 'Unable to load all history. Please retry.';
    }

    notifyListeners();
  }

  DateTime? _checkOrder(Iterable<DateTime> dates, DateTime? previous) {
    for (final date in dates) {
      if (previous != null && date.isAfter(previous)) {
        throw StateError('History page is out of order.');
      }
      previous = date;
    }
    return previous;
  }

  List<ItemHistoryRecord<Object>> _validatedRecords() {
    return ItemHistoryMerge.merge<Object>(
      cafeId: session.cafeId,
      itemId: itemId,
      entries: _entries,
    );
  }

  ItemHistoryEntry<Object> _movement(InventoryMovement value) {
    return ItemHistoryEntry<Object>(
      id: value.id,
      cafeId: value.cafeId,
      itemId: value.itemId,
      createdAt: value.createdAt,
      source: ItemHistorySource.movement,
      kind: switch (value.type) {
        InventoryMovementType.initialStock => ItemHistoryKind.initialStock,
        InventoryMovementType.stockIn => ItemHistoryKind.stockIn,
        InventoryMovementType.stockOut => ItemHistoryKind.stockOut,
      },
      payload: value,
    );
  }

  ItemHistoryEntry<Object> _activity(WorkspaceActivity value) {
    final kind = switch (value.type) {
      WorkspaceActivityType.inventoryCreated => ItemHistoryKind.initialStock,
      WorkspaceActivityType.inventoryStockAdjusted => switch (value.direction) {
        'in' => ItemHistoryKind.stockIn,
        'out' => ItemHistoryKind.stockOut,
        _ => throw StateError('Invalid stock direction.'),
      },
      _ => ItemHistoryKind.other,
    };

    return ItemHistoryEntry<Object>(
      id: value.id,
      cafeId: value.cafeId,
      itemId: itemId,
      createdAt: value.createdAt,
      source: ItemHistorySource.activity,
      kind: kind,
      payload: value,
    );
  }

  Future<void> refresh() async {
    if (_disposed || _loading || !allowed) return;

    _generation++;
    _clear();
    _error = null;

    await loadMore();
  }

  Future<void> loadMore() async {
    if (_disposed || _loading || !hasMore) return;

    if (itemId.isEmpty ||
        itemId.trim() != itemId ||
        itemId.contains('/') ||
        itemId.length > 128) {
      _blocked = true;
      _clear();
      _error = 'History unavailable';
      notifyListeners();
      return;
    }

    final generation = _generation;
    final authorityRevision = session.authorityRevision;

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      if (!_movementComplete) {
        final page = await movementReader.getItemMovements(
          itemId,
          cursor: _movementCursor,
        );

        if (!_current(generation) ||
            session.authorityRevision != authorityRevision) {
          return;
        }

        if (page.movements.any(
          (movement) =>
              movement.cafeId != session.cafeId || movement.itemId != itemId,
        )) {
          throw StateError('History scope mismatch.');
        }

        if (page.nextCursor != null &&
            (page.movements.isEmpty ||
                identical(page.nextCursor, _movementCursor))) {
          throw StateError('Invalid movement cursor.');
        }
        _movementFrontier = _checkOrder(
          page.movements.map((record) => record.createdAt),
          _movementFrontier,
        );
        _entries.addAll(page.movements.map(_movement));
        _validatedRecords();

        _movementCursor = page.nextCursor;
        _movementComplete = page.nextCursor == null;
      }

      if (!_activityComplete) {
        final page = await activityReader.getActivities(
          cursor: _activityCursor,
        );

        if (!_current(generation) ||
            session.authorityRevision != authorityRevision) {
          return;
        }

        if (page.activities.any(
          (activity) => activity.cafeId != session.cafeId,
        )) {
          throw StateError('History scope mismatch.');
        }

        if (page.nextCursor != null &&
            (page.activities.isEmpty ||
                identical(page.nextCursor, _activityCursor))) {
          throw StateError('Invalid activity cursor.');
        }
        _activityFrontier = _checkOrder(
          page.activities.map((record) => record.createdAt),
          _activityFrontier,
        );
        _entries.addAll(
          page.activities
              .where((activity) => activity.itemId == itemId)
              .map(_activity),
        );

        _activityCursor = page.nextCursor;
        _activityComplete = page.nextCursor == null;
      }

      _publish();
    } catch (error) {
      if (!_current(generation)) return;

      final denied =
          error is WorkspaceMovementException &&
              error.failure == WorkspaceMovementFailure.permissionDenied ||
          error is WorkspaceActivityException &&
              error.failure == WorkspaceActivityFailure.permissionDenied;

      final invalid =
          error is StateError ||
          error is ArgumentError ||
          error is FormatException ||
          error is WorkspaceMovementException &&
              error.failure == WorkspaceMovementFailure.invalidData ||
          error is WorkspaceActivityException &&
              error.failure == WorkspaceActivityFailure.invalidData;

      if (denied || invalid || !session.canReadCached) {
        _blocked = true;
        _clear();
        _error = 'History unavailable';
      } else {
        _publish();
        _error = 'Unable to load all history. Please retry.';
      }
    } finally {
      if (!_disposed && generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    session.removeListener(_authorityChanged);
    _clear();
    super.dispose();
  }
}
