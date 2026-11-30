import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/inventory_item.dart';
import '../services/workspace_session.dart';

class WorkspaceInventoryDocument {
  final String id;
  final Map<String, dynamic> data;

  const WorkspaceInventoryDocument({required this.id, required this.data});
}

class WorkspaceInventoryDataException implements Exception {
  const WorkspaceInventoryDataException();

  @override
  String toString() => 'Workspace inventory data is invalid.';
}

abstract interface class WorkspaceInventoryDataSource {
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path);
  Future<List<WorkspaceInventoryDocument>> readCollection(String path);
}

abstract interface class WorkspaceInventoryExportDataSource {
  Future<List<WorkspaceInventoryDocument>> readServerCollection(String path);
}

class FirestoreWorkspaceInventoryDataSource
    implements
        WorkspaceInventoryDataSource,
        WorkspaceInventoryExportDataSource {
  final FirebaseFirestore _firestore;

  FirestoreWorkspaceInventoryDataSource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) =>
      _firestore
          .collection(path)
          .snapshots(includeMetadataChanges: true)
          .where(
            (snapshot) =>
                !snapshot.metadata.isFromCache &&
                !snapshot.metadata.hasPendingWrites,
          )
          .map(_documents);

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) async =>
      _documents(
        await _firestore
            .collection(path)
            .get(const GetOptions(source: Source.server)),
      );

  @override
  Future<List<WorkspaceInventoryDocument>> readServerCollection(
    String path,
  ) async => _documents(
    await _firestore
        .collection(path)
        .get(const GetOptions(source: Source.server)),
  );

  List<WorkspaceInventoryDocument> _documents(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const WorkspaceInventoryDataException();
    }
    return snapshot.docs
        .map((doc) => WorkspaceInventoryDocument(id: doc.id, data: doc.data()))
        .toList(growable: false);
  }
}

/// Read-only inventory access scoped to a resolver-verified workspace.
class WorkspaceInventoryRepository {
  final WorkspaceSession session;
  final WorkspaceInventoryDataSource _dataSource;

  WorkspaceInventoryRepository({
    required this.session,
    WorkspaceInventoryDataSource? dataSource,
  }) : _dataSource = dataSource ?? FirestoreWorkspaceInventoryDataSource();

  String get collectionPath {
    session.requireActive();
    return 'cafes/${session.cafeId}/inventory';
  }

  Stream<List<InventoryItem>> watchItems() => _watch(false);
  Stream<List<InventoryItem>> watchArchivedItems() => _watch(true);
  Stream<List<InventoryItem>> _watch(bool archived) {
    final path = collectionPath;
    return Stream.multi((controller) {
      StreamSubscription<List<WorkspaceInventoryDocument>>? sub;
      var revision = 0;
      void listen() {
        final epoch = ++revision;
        unawaited(sub?.cancel());
        if (!session.canReadCached) return;
        if (session.limitedOffline) {
          final cached = session.cached<List<InventoryItem>>('inventory');
          if (cached == null) {
            controller.addError(const WorkspaceInventoryDataException());
          } else {
            controller.add(
              cached.where((i) => i.isArchived == archived).toList(),
            );
          }
          return;
        }
        sub = _dataSource
            .watchCollection(path)
            .listen(
              (docs) {
                if (epoch != revision || !session.isActive) return;
                try {
                  final all = session.remember(
                    'inventory',
                    List<InventoryItem>.unmodifiable(_allItems(docs)),
                  );
                  controller.add(
                    all.where((i) => i.isArchived == archived).toList(),
                  );
                } catch (e) {
                  controller.addError(e);
                }
              },
              onError: (Object e) {
                if (epoch == revision) controller.addError(e);
              },
              onDone: () {
                if (epoch == revision) controller.close();
              },
            );
      }

      session.addListener(listen);
      controller.onCancel = () {
        revision++;
        session.removeListener(listen);
        return sub?.cancel();
      };
      listen();
    });
  }

  Future<List<InventoryItem>> getItems() async {
    if (session.limitedOffline) {
      final cached = session.cached<List<InventoryItem>>('inventory');
      if (cached == null) throw const WorkspaceInventoryDataException();
      return cached.where((i) => !i.isArchived).toList();
    }
    final docs = await _dataSource.readCollection(collectionPath);
    final all = session.remember(
      'inventory',
      List<InventoryItem>.unmodifiable(_allItems(docs)),
    );
    return all.where((i) => !i.isArchived).toList();
  }

  Future<List<InventoryItem>> getAllItems() async {
    final source = _dataSource;
    if (source is! WorkspaceInventoryExportDataSource) {
      throw const WorkspaceInventoryDataException();
    }
    return _allItems(
      await (source as WorkspaceInventoryExportDataSource).readServerCollection(
        collectionPath,
      ),
    );
  }

  List<InventoryItem> _allItems(List<WorkspaceInventoryDocument> documents) {
    session.requireActive();
    try {
      return documents
          .map((doc) {
            if (doc.data.containsKey('cafeId') &&
                doc.data['cafeId'] != session.cafeId) {
              throw const FormatException('Invalid inventory scope.');
            }
            return InventoryItem.fromMap(doc.id, doc.data);
          })
          .toList(growable: false);
    } on FormatException {
      throw const WorkspaceInventoryDataException();
    }
  }
}
