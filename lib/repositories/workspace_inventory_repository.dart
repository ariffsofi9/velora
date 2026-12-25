import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/inventory_item.dart';
import '../logic/inventory_quantity_codec.dart';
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

class FirestoreWorkspaceInventoryDataSource
    implements WorkspaceInventoryDataSource {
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

  Future<DocumentSnapshot<Map<String, dynamic>>> _readCost(String path) =>
      _firestore.doc(path).get(const GetOptions(source: Source.server));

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

  Future<Map<String, IngredientPurchaseCost>> readPurchaseCosts(
    Iterable<String> itemIds,
  ) async {
    final dataSource = _dataSource;
    if (!session.isActive ||
        !session.isOwner ||
        dataSource is! FirestoreWorkspaceInventoryDataSource) {
      return const {};
    }
    final revision = session.authorityRevision;
    final cafeId = session.cafeId;
    final rows = await Future.wait(
      itemIds.toSet().map((id) async {
        final snapshot = await dataSource._readCost(
          'cafes/$cafeId/ingredient_cost_rates/$id',
        );
        final data = snapshot.data();
        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites ||
            data == null ||
            data['schemaVersion'] != 1 ||
            data['itemId'] != id ||
            data['cafeId'] != cafeId ||
            data['rate'] == null) {
          return null;
        }
        try {
          return MapEntry(id, IngredientPurchaseCost.parse(data['rate']));
        } on FormatException {
          return null;
        }
      }),
    );
    if (!session.isActive ||
        !session.isOwner ||
        session.authorityRevision != revision) {
      return const {};
    }
    return Map.fromEntries(rows.nonNulls);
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

  Future<List<InventoryItem>> readItemsForDatasetPreview() async {
    if (!session.isActive || !session.isOwner) {
      throw const WorkspaceInventoryDataException();
    }
    final revision = session.authorityRevision;
    final docs = await _dataSource.readCollection(collectionPath);
    if (!session.isActive ||
        !session.isOwner ||
        session.authorityRevision != revision) {
      throw const WorkspaceInventoryDataException();
    }
    return List.unmodifiable(_allItems(docs));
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
