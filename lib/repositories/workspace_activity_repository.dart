import '../services/business_insights_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/inventory_item.dart';
import '../models/workspace_activity.dart';
import '../services/workspace_session.dart';

class WorkspaceActivityDocument {
  final String id;
  final Map<String, dynamic> data;
  final Object cursorToken;
  const WorkspaceActivityDocument({
    required this.id,
    required this.data,
    required this.cursorToken,
  });
}

class WorkspaceActivityCursor {
  final WorkspaceSession _session;
  final Object _token;
  const WorkspaceActivityCursor._(this._session, this._token);
}

class WorkspaceActivityPage {
  final List<WorkspaceActivity> activities;
  final WorkspaceActivityCursor? nextCursor;
  const WorkspaceActivityPage({required this.activities, this.nextCursor});
}

enum WorkspaceActivityFailure { permissionDenied, unavailable, invalidData }

class WorkspaceActivityException implements Exception {
  final WorkspaceActivityFailure failure;
  final bool temporary;
  const WorkspaceActivityException(this.failure, {this.temporary = false});
}

Future<T> _recoverActivityRead<T>(
  Future<T> Function() read,
  bool Function() takeRetry,
  bool Function() canRetry,
) async {
  try {
    return await read();
  } on WorkspaceActivityException catch (error) {
    if (!error.temporary || !canRetry() || !takeRetry()) rethrow;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!canRetry()) rethrow;
    return read();
  }
}

abstract interface class WorkspaceActivityDataSource {
  Future<List<WorkspaceActivityDocument>> fetchPage({
    required String path,
    required int limit,
    required bool descending,
    Object? startAfter,
  });
}

abstract interface class WorkspaceActivityInventorySource
    implements WorkspaceActivityDataSource {
  Future<Map<String, dynamic>?> fetchInventoryItem(String path);
}

class FirestoreWorkspaceActivityDataSource
    implements WorkspaceActivityInventorySource {
  final FirebaseFirestore? _firestore;
  FirestoreWorkspaceActivityDataSource({FirebaseFirestore? firestore})
    : _firestore = firestore;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  @override
  Future<Map<String, dynamic>?> fetchInventoryItem(String path) async {
    final snapshot = await _db
        .doc(path)
        .get(const GetOptions(source: Source.server));
    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      return null;
    }
    return snapshot.data();
  }

  @override
  Future<List<WorkspaceActivityDocument>> fetchPage({
    required String path,
    required int limit,
    required bool descending,
    Object? startAfter,
  }) async {
    Query<Map<String, dynamic>> query = _db
        .collection(path)
        .orderBy('createdAt', descending: descending)
        .orderBy(FieldPath.documentId, descending: descending)
        .limit(limit);
    if (startAfter != null) {
      if (startAfter is! DocumentSnapshot<Map<String, dynamic>>) {
        throw const WorkspaceActivityException(
          WorkspaceActivityFailure.invalidData,
        );
      }
      query = query.startAfterDocument(startAfter);
    }
    final snapshot = await query.get(const GetOptions(source: Source.server));
    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const WorkspaceActivityException(
        WorkspaceActivityFailure.unavailable,
      );
    }
    return snapshot.docs
        .map(
          (doc) => WorkspaceActivityDocument(
            id: doc.id,
            data: doc.data(),
            cursorToken: doc,
          ),
        )
        .toList(growable: false);
  }
}

abstract interface class WorkspaceActivityReader {
  Future<WorkspaceActivityPage> getActivities({
    WorkspaceActivityCursor? cursor,
  });
}

class WorkspaceActivityRepository implements WorkspaceActivityReader {
  static const pageSize = 20;
  final WorkspaceSession session;
  final WorkspaceActivityDataSource _dataSource;

  WorkspaceActivityRepository({
    required this.session,
    WorkspaceActivityDataSource? dataSource,
  }) : _dataSource = dataSource ?? FirestoreWorkspaceActivityDataSource();

  String get collectionPath => 'cafes/${session.cafeId}/activities';

  Future<WorkspaceActivityPage> getRecentActivities({
    required bool Function() canRetry,
  }) => _recoverActivityRead(() => getActivities(), () => true, canRetry);


  @override
  Future<WorkspaceActivityPage> getActivities({
    WorkspaceActivityCursor? cursor,
  }) async {
    if (cursor != null && !identical(cursor._session, session)) {
      throw const WorkspaceActivityException(
        WorkspaceActivityFailure.invalidData,
      );
    }
    final cacheKey = ('activities', cursor?._token);
    if (session.limitedOffline) {
      return session.cached<WorkspaceActivityPage>(cacheKey) ??
          (throw const WorkspaceActivityException(
            WorkspaceActivityFailure.permissionDenied,
          ));
    }
    _requireActive();
    final authorityRevision = session.authorityRevision;
    try {
      final documents = await _dataSource.fetchPage(
        path: collectionPath,
        limit: pageSize,
        descending: true,
        startAfter: cursor?._token,
      );
      _requireActive(authorityRevision);
      final activities = documents
          .map((document) {
            final activity = WorkspaceActivity.fromMap(
              document.id,
              document.data,
            );
            if (activity.cafeId != session.cafeId) {
              throw const FormatException('Activity scope mismatch.');
            }
            return activity;
          })
          .toList(growable: false);
      final names = await _resolveLegacyNames(activities);
      _requireActive(authorityRevision);
      return session.remember(
        cacheKey,
        WorkspaceActivityPage(
          activities: [
            for (final activity in activities)
              if (activity.itemName == null && names[activity.itemId] != null)
                activity.withItemName(names[activity.itemId]!)
              else
                activity,
          ],
          nextCursor: documents.length == pageSize
              ? WorkspaceActivityCursor._(session, documents.last.cursorToken)
              : null,
        ),
      );
    } on FirebaseException catch (error) {
      throw WorkspaceActivityException(
        _permissionDenied(error)
            ? WorkspaceActivityFailure.permissionDenied
            : WorkspaceActivityFailure.unavailable,
        temporary: const {
          'unavailable', 'deadline-exceeded', 'network-request-failed',
        }.contains(error.code),
      );
    } on WorkspaceActivityException {
      rethrow;
    } on FormatException {
      throw const WorkspaceActivityException(
        WorkspaceActivityFailure.invalidData,
      );
    } catch (_) {
      throw const WorkspaceActivityException(
        WorkspaceActivityFailure.unavailable,
      );
    }
  }

  Future<Map<String, String>> _resolveLegacyNames(
    List<WorkspaceActivity> activities,
  ) async {
    final source = _dataSource;
    if (source is! WorkspaceActivityInventorySource) return const {};
    final itemIds = {
      for (final activity in activities)
        if (activity.itemName == null && activity.itemId.length <= 128)
          activity.itemId,
    };
    final names = await Future.wait(
      itemIds.map((id) async {
        try {
          final data = await source.fetchInventoryItem(
            'cafes/${session.cafeId}/inventory/$id',
          );
          if (data == null ||
              (data.containsKey('cafeId') &&
                  data['cafeId'] != session.cafeId)) {
            return null;
          }
          // The scoped document remains available when the item is removed.
          return MapEntry(id, InventoryItem.fromMap(id, data).name);
        } on FormatException {
          return null;
        } on FirebaseException catch (error) {
          if (_permissionDenied(error)) rethrow;
          return null;
        }
      }),
    );
    return Map.fromEntries(names.whereType<MapEntry<String, String>>());
  }

  static bool _permissionDenied(FirebaseException error) =>
      error.code == 'permission-denied' || error.code == 'unauthenticated';

  void _requireActive([int? authorityRevision]) {
    if (!session.isActive ||
        (authorityRevision != null &&
            authorityRevision != session.authorityRevision)) {
      throw const WorkspaceActivityException(
        WorkspaceActivityFailure.permissionDenied,
      );
    }
  }
}

// Keep unconsumed rows from both sources in the continuation, not in shared
// mutable repository state. A failed page can be retried with the same cursor.
class UnifiedWorkspaceActivityReader extends WorkspaceActivityRepository {
  UnifiedWorkspaceActivityReader(this.inventory, this.sales, {this.limit = 20})
      : super(session: sales.workspace, dataSource: inventory._dataSource);

  final WorkspaceActivityRepository inventory;
  final BusinessInsightsService sales;
  final int limit;

  @override
  Future<WorkspaceActivityPage> getActivities({WorkspaceActivityCursor? cursor}) =>
      _getActivities(cursor: cursor);

  @override
  Future<WorkspaceActivityPage> getRecentActivities({
    required bool Function() canRetry,
  }) => _getActivities(canRetry: canRetry);

  Future<WorkspaceActivityPage> _getActivities({
    WorkspaceActivityCursor? cursor,
    bool Function()? canRetry,
  }) async {
    var retryUsed = false;
    Future<T> readPage<T>(Future<T> Function() read) {
      if (canRetry == null) return read();
      return _recoverActivityRead(read, () {
        if (retryUsed) return false;
        retryUsed = true;
        return true;
      }, canRetry);
    }

    final session = sales.workspace;
    final revision = session.authorityRevision;
    if (cursor != null && (!identical(cursor._session, session) ||
        cursor._token is! _ActivityContinuation ||
        cursor._token.revision != revision)) {
      throw const WorkspaceActivityException(WorkspaceActivityFailure.permissionDenied);
    }
    final prior = cursor?._token as _ActivityContinuation?;
    final stock = [...?prior?.stock];
    final transactions = [...?prior?.sales];
    final linked = {...?prior?.linked};
    var nextStock = prior?.nextStock;
    var nextSale = prior?.nextSale;
    var stockDone = prior?.stockDone ?? false;
    var salesDone = prior?.salesDone ?? false;
    void check() {
      sales.requireCurrent();
      if (session.authorityRevision != revision) {
        throw const WorkspaceActivityException(WorkspaceActivityFailure.permissionDenied);
      }
    }
    Future<void> loadStock() async {
      final page = await readPage(() => inventory.getActivities(cursor: nextStock));
      check();
      stock.addAll(page.activities);
      nextStock = page.nextCursor;
      stockDone = nextStock == null;
    }
    Future<void> loadSales() async {
      final page = await readPage(() async {
        try {
          return await sales.transport.post('/sales/activity', {
            'expectedCafeId': session.cafeId,
            'expectedMembershipGeneration': session.membershipGeneration,
            'limit': limit,
            'cursor': ?nextSale,
          }, requireEpisode: check);
        } on BusinessInsightsFailure catch (error) {
          if (canRetry == null) rethrow;
          throw WorkspaceActivityException(
            const {'permission-denied', 'unauthenticated', 'stale-session'}
                    .contains(error.code)
                ? WorkspaceActivityFailure.permissionDenied
                : WorkspaceActivityFailure.unavailable,
            temporary: const {
              'temporary-read-failure', 'request-timeout', 'network-failure',
            }.contains(error.code),
          );
        }
      });
      check();
      if (page['cafeId'] != session.cafeId || page['schemaVersion'] != 1 ||
          page['activities'] is! List || (page['activities'] as List).length > limit) {
        throw const FormatException('Invalid sales activity page.');
      }
      for (final raw in page['activities'] as List) {
        final row = businessObject(raw);
        final timestamp = row['createdAt'] as String;
        final date = DateTime.parse(timestamp);
        final id = row['eventId'] as String;
        final type = row['type'];
        if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(id) ||
            !RegExp(r'^[0-9T:.Z-]{30}$').hasMatch(timestamp) ||
            !['sale', 'reversal'].contains(type) ||
            (!session.isOwner && (row['unitCostSen'] != null || row['grossProfitSen'] != null))) {
          throw const FormatException('Invalid sales activity.');
        }
        transactions.add(WorkspaceActivity(
          id: id, cafeId: session.cafeId, itemId: row['menuId'] as String,
          actorUid: row['actorUid'] as String? ?? '',
          type: type == 'sale' ? WorkspaceActivityType.sale : WorkspaceActivityType.saleReversal,
          createdAt: date, timestampKey: timestamp, itemName: row['menuName'] as String,
          quantity: row['quantity'] as int, unit: null, direction: null,
          previousQuantity: null, resultingQuantity: null, changedFields: const [],
          updated: null, reason: row['reason'] as String?, sale: row,
        ));
        for (final value in (row['linkedDeductions'] as List? ?? const [])) {
          linked[businessObject(value)['activityId'] as String] = timestamp;
        }
      }
      final continuation = page['nextCursor'];
      if (continuation != null && (page['activities'] as List).isEmpty) {
        throw const FormatException('Empty continued page.');
      }
      nextSale = continuation == null ? null : businessObject(continuation);
      salesDone = nextSale == null;
    }

    final rows = <WorkspaceActivity>[];
    try {
      check();
      var reads = 0;
      while (rows.length < limit && reads < 8) {
        if (stock.isEmpty && !stockDone) { await loadStock(); reads++; }
        if (transactions.isEmpty && !salesDone) { await loadSales(); reads++; }
        if (stock.isEmpty && transactions.isEmpty) break;
        if (stock.isNotEmpty) {
          final time = stock.first.timestampKey ?? activityTimestampKey(stock.first.createdAt);
          // Both records in an atomic commit use the same server timestamp.
          // Read through sales at that timestamp before emitting any stock row.
          if (!salesDone && (nextSale!['timestamp'] as String).compareTo(time) >= 0) {
            await loadSales();
            reads++;
            continue;
          }
          if (linked.containsKey(stock.first.id)) {
            linked.remove(stock.removeAt(0).id);
            continue;
          }
        }
        if (stock.isEmpty || (transactions.isNotEmpty &&
            compareWorkspaceActivities(transactions.first, stock.first) <= 0)) {
          rows.add(transactions.removeAt(0));
        } else {
          rows.add(stock.removeAt(0));
        }
      }
      check();
    } on WorkspaceActivityException {
      rethrow;
    } catch (_) {
      throw const WorkspaceActivityException(WorkspaceActivityFailure.unavailable);
    }
    // Once the inventory stream is below a commit time, its IDs are settled.
    final stockTime = stock.firstOrNull;
    if (stockTime != null) {
      final watermark = stockTime.timestampKey ?? activityTimestampKey(stockTime.createdAt);
      linked.removeWhere((_, timestamp) => timestamp.compareTo(watermark) > 0);
    } else if (stockDone) {
      linked.clear();
    }
    return WorkspaceActivityPage(
      activities: rows,
      nextCursor: stockDone && salesDone && stock.isEmpty && transactions.isEmpty
          ? null
          : WorkspaceActivityCursor._(session, _ActivityContinuation(
              revision, stock, transactions, nextStock, nextSale, stockDone, salesDone, linked,
            )),
    );
  }
}

int compareWorkspaceActivities(WorkspaceActivity a, WorkspaceActivity b) {
  final time = (b.timestampKey ?? activityTimestampKey(b.createdAt))
      .compareTo(a.timestampKey ?? activityTimestampKey(a.createdAt));
  if (time != 0) return time;
  final source = (a.type.isInventory ? 1 : 0).compareTo(b.type.isInventory ? 1 : 0);
  return source != 0 ? source : b.id.compareTo(a.id);
}

class _ActivityContinuation {
  const _ActivityContinuation(this.revision, this.stock, this.sales, this.nextStock,
    this.nextSale, this.stockDone, this.salesDone, this.linked);
  final int revision;
  final List<WorkspaceActivity> stock, sales;
  final WorkspaceActivityCursor? nextStock;
  final BusinessJson? nextSale;
  final bool stockDone, salesDone;
  final Map<String, String> linked;
}
