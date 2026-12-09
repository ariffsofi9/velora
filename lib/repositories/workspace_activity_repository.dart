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
  const WorkspaceActivityException(this.failure);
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
