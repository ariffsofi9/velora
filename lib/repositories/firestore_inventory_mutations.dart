import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../logic/inventory_business_date.dart';
import '../logic/inventory_quantity_codec.dart';
import '../models/inventory_item.dart';
import '../services/mutation_recovery_service.dart';
import '../services/workspace_session.dart';

typedef InventoryRow = Map<String, dynamic>;

abstract interface class InventoryTransaction {
  Future<InventoryRow?> read(String path);
  void set(String path, InventoryRow value);
  void update(String path, InventoryRow changes);
}

typedef InventoryAtomic =
    Future<InventoryRow> Function(
      Future<InventoryRow> Function(InventoryTransaction) body,
    );

class _SdkTransaction implements InventoryTransaction {
  final FirebaseFirestore db;
  final Transaction? tx;
  _SdkTransaction(this.db, this.tx);

  @override
  Future<InventoryRow?> read(String path) async {
    final doc = db.doc(path);
    final snapshot =
        await (tx?.get(doc) ??
            doc
                .get(const GetOptions(source: Source.server))
                .timeout(const Duration(seconds: 8)));
    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw const DirectInventoryFailure('unavailable', uncertain: true);
    }
    return snapshot.data();
  }

  @override
  void set(String path, InventoryRow value) => tx!.set(db.doc(path), value);
  @override
  void update(String path, InventoryRow changes) =>
      tx!.update(db.doc(path), changes);
}

class _RecipeTransactionBuffer implements InventoryTransaction {
  final InventoryTransaction delegate;
  final _writes = <void Function()>[];
  final _paths = <String>{};

  _RecipeTransactionBuffer(this.delegate);

  @override
  Future<InventoryRow?> read(String path) async {
    if (_paths.contains(path)) {
      throw const DirectInventoryFailure('invalid-argument');
    }
    return delegate.read(path);
  }

  void _stage(
    String path,
    InventoryRow value,
    void Function(String, InventoryRow) writer,
  ) {
    if (!_paths.add(path)) {
      throw const DirectInventoryFailure('invalid-argument');
    }

    final snapshot = Map<String, dynamic>.of(value);
    _writes.add(() => writer(path, snapshot));
  }

  @override
  void set(String path, InventoryRow value) {
    _stage(path, value, delegate.set);
  }

  @override
  void update(String path, InventoryRow changes) {
    _stage(path, changes, delegate.update);
  }

  void flush() {
    for (final write in _writes) {
      write();
    }
  }
}

class DirectInventoryFailure implements Exception {
  final String code;
  final bool uncertain;
  final String? reason;
  const DirectInventoryFailure(
    this.code, {
    this.uncertain = false,
    this.reason,
  });
}

const _safe = 9007199254740991;
const _marker = 'firestore-v1';
const _prefixes = {
  'create': 'create',
  'update': 'update',
  'adjust-stock': 'stock',
  'lifecycle': 'lifecycle',
};
const _units = {'pcs', 'kg', 'g', 'L', 'ml'};
bool _bounded(Object? n, [int min = 0]) => n is int && n >= min && n <= _safe;
Never _invalid() => throw const DirectInventoryFailure('invalid-argument');
String _text(Object? value, int max, {bool empty = false}) {
  if (value is! String) _invalid();
  final normalized = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  if ((!empty && normalized.isEmpty) ||
      normalized.length > max ||
      RegExp(r'[\x00-\x1f\x7f-\x9f]').hasMatch(normalized)) {
    _invalid();
  }
  return normalized;
}

InventoryRow _metadata(Map<String, Object> request) {
  final expiry = DateTime.tryParse(request['expiryDate'] as String)?.toUtc();
  if (expiry == null ||
      expiry.year < 1 ||
      expiry.year > 9999 ||
      DateTime.utc(expiry.year, expiry.month, expiry.day).toIso8601String() !=
          request['expiryDate'] ||
      !_units.contains(request['unit'])) {
    _invalid();
  }
  final url = _text(request['imageUrl'], 2048, empty: true);
  if (url.isNotEmpty) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.authority.contains('@')) {
      _invalid();
    }
  }
  return {
    'category': _text(request['category'], 60),
    'expiryDate': Timestamp.fromDate(expiry),
    'imageUrl': url,
    'name': _text(request['name'], 100),
    'unit': request['unit'],
  };
}

/// Uses the REST document addresses, with an explicit, structurally bound SDK
/// receipt. A legacy writer sees an occupied address and cannot apply it again.
class FirestoreInventoryMutations {
  final InventoryAtomic atomic;
  final InventoryAtomic? readOnly;
  final FutureOr<String> Function(String) sha256;
  final Future<void> Function(WorkspaceSession) checkServer;
  final bool recipeStockOutEnabled;
  FirestoreInventoryMutations({
    required this.atomic,
    required this.sha256,
    required this.checkServer,
    this.readOnly,
    this.recipeStockOutEnabled = false,
  });

  factory FirestoreInventoryMutations.sdk(
    FirebaseFirestore db,
    FutureOr<String> Function(String) sha256,
  ) {
    if (db.app.options.projectId != 'velora-73222') {
      throw StateError('Incorrect inventory project.');
    }
    return FirestoreInventoryMutations(
      sha256: sha256,
      checkServer: (session) async {
        try {
          final snapshot = await db
              .doc('cafes/${session.cafeId}')
              .get(const GetOptions(source: Source.server))
              .timeout(const Duration(seconds: 8));
          if (snapshot.metadata.isFromCache ||
              snapshot.metadata.hasPendingWrites ||
              !snapshot.exists) {
            throw const DirectInventoryFailure('permission-denied');
          }
        } on TimeoutException {
          session.suspendAuthority(
            origin: AuthoritySuspensionOrigin.inventoryServerTimeout,
          );
          throw const DirectInventoryFailure('unavailable');
        } on FirebaseException catch (e) {
          if ([
            'unavailable',
            'network-request-failed',
            'deadline-exceeded',
          ].contains(e.code)) {
            session.suspendAuthority(
              origin: AuthoritySuspensionOrigin.inventoryServerNetworkFailure,
            );
          }
          throw DirectInventoryFailure(e.code, reason: 'firestore-preflight');
        }
      },
      atomic: (body) => db.runTransaction(
        (tx) => body(_SdkTransaction(db, tx)),
        maxAttempts: 1,
      ),
      readOnly: (body) => body(_SdkTransaction(db, null)),
    );
  }

  Future<InventoryRow> execute(
    String operation,
    Map<String, Object> request,
    WorkspaceSession session,
    void Function() check, {
    bool observe = false,
    String? recipeDeductionUnit,
    bool validateRecipePlan = false,
    Timestamp? recipeReceiptTime,
  }) async {
    if (operation == 'recipe-stock-out') {
      if (!observe && !recipeStockOutEnabled) {
        throw const DirectInventoryFailure('unavailable');
      }
      return _executeRecipeOperation(request, session, check, observe: observe);
    }
    mutationJournalCanonicalJson(operation, request);

    if (recipeDeductionUnit != null &&
        (operation != 'adjust-stock' ||
            request['direction'] != 'out' ||
            !_units.contains(recipeDeductionUnit))) {
      _invalid();
    }
    final key = request['idempotencyKey'] as String;
    if (!RegExp(r'^[A-Za-z0-9_-]{16,128}$').hasMatch(key) ||
        request['expectedCafeId'] != session.cafeId ||
        request['expectedMembershipGeneration'] !=
            session.membershipGeneration) {
      _invalid();
    }
    final hash = await sha256(
      '${session.uid}\u0000${session.cafeId}\u0000$key',
    );
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)) _invalid();
    final itemId = operation == 'create'
        ? 'item_$hash'
        : request['itemId'] as String;
    final activityId = 'inventory_${_prefixes[operation]}_$hash';
    final prefix = 'cafes/${session.cafeId}';
    final itemPath = '$prefix/inventory/$itemId';
    final activityPath = '$prefix/activities/$activityId';
    final movementPath = switch (operation) {
      'create' => '$prefix/inventory_movements/create_$hash',
      'adjust-stock' => '$prefix/inventory_movements/stock_$hash',
      _ => null,
    };
    final metadata = ['create', 'update'].contains(operation)
        ? _metadata(request)
        : null;
    final reason = _text(request['reason'] ?? '', 200, empty: true);
    final identity = {
      'cafeId': session.cafeId,
      'itemId': itemId,
      'actorUid': session.uid,
      'requestHash': hash,
      'schemaVersion': 1,
    };
    final binding = {
      ...identity,
      'operationKey': key,
      'generation': session.membershipGeneration,
      'payloadHash': _marker,
      'metadata': ?metadata,
    };
    check();
    var phase = 'firestore-transaction-read';
    try {
      return await (observe ? readOnly ?? atomic : atomic)((tx) async {
        check();
        final mapping = await tx.read('user_cafe_memberships/${session.uid}');
        if (mapping == null ||
            mapping['status'] != 'active' ||
            mapping['schemaVersion'] != 1 ||
            mapping['uid'] != session.uid ||
            mapping['cafeId'] != session.cafeId ||
            (mapping.containsKey('membershipGeneration')
                    ? mapping['membershipGeneration']
                    : 0) !=
                session.membershipGeneration) {
          throw const DirectInventoryFailure(
            'permission-denied',
            reason: 'firestore-membership',
          );
        }
        final receipt = await tx.read(activityPath);
        final movement = movementPath == null
            ? null
            : await tx.read(movementPath);
        final item = await tx.read(itemPath);
        check();
        phase = 'firestore-transaction-commit';
        if (observe ||
            receipt != null ||
            movement != null ||
            (operation == 'create' && item != null)) {
          final manualUnit = request['movementUnit'];
          if (operation == 'adjust-stock' &&
              manualUnit != null &&
              receipt != null &&
              receipt['unit'] != manualUnit) {
            throw const DirectInventoryFailure(
              'already-exists',
              uncertain: true,
              reason: 'stock-unit-mismatch',
            );
          }
          final result = _observed(
            operation,
            request,
            binding,
            receipt,
            item,
            movement,
            reason,
          );
          if (recipeDeductionUnit != null &&
              receipt != null &&
              (receipt['unit'] != recipeDeductionUnit ||
                  (recipeReceiptTime != null &&
                      receipt['createdAt'] != recipeReceiptTime))) {
            throw const DirectInventoryFailure(
              'already-exists',
              uncertain: true,
              reason: 'recipe-unit-mismatch',
            );
          }

          if (observe) {
            return result == null
                ? {'state': 'unknown'}
                : {'state': 'committed', 'result': result};
          }
          if (result == null) {
            throw const DirectInventoryFailure(
              'already-exists',
              uncertain: true,
            );
          }
          return {
            ...result,
            if (operation == 'create') 'created': false,
            if (operation == 'adjust-stock') 'adjusted': false,
            if (operation == 'lifecycle') 'changed': false,
          };
        }
        final now = FieldValue.serverTimestamp();
        final audit = {...binding, 'createdAt': now};
        final ack = {'itemId': itemId, 'cafeId': session.cafeId};
        if (operation == 'create') {
          final quantity = request['quantity'] as int;
          tx.set(itemPath, {
            ...metadata!,
            'quantity': quantity,
            'cafeId': session.cafeId,
            'schemaVersion': 1,
            'lifecycleState': 'active',
            'createdBy': session.uid,
            'createdAt': now,
            'updatedAt': now,
            'createRequestHash': hash,
            'createPayloadHash': _marker,
            'directActivityId': activityId,
          });
          tx.set(movementPath!, {
            ...identity,
            'type': 'initial_stock',
            'quantity': quantity,
            'unit': metadata['unit'],
            'createdAt': now,
          });
          tx.set(activityPath, {
            ...audit,
            'type': 'inventory_created',
            'itemName': metadata['name'],
            'quantity': quantity,
            'unit': metadata['unit'],
          });
          return {...ack, 'created': true};
        }
        if (item == null) throw const DirectInventoryFailure('not-found');
        final parsed = InventoryItem.fromMap(itemId, item);
        if (item.containsKey('cafeId') && item['cafeId'] != session.cafeId) {
          throw const DirectInventoryFailure('failed-precondition');
        }
        if (parsed.version != request['expectedVersion']) {
          throw const DirectInventoryFailure('aborted');
        }
        if (operation != 'lifecycle' && parsed.isArchived) {
          throw const DirectInventoryFailure('failed-precondition');
        }
        final next = parsed.version + 1;
        final changes = <String, dynamic>{
          'updatedAt': now,
          'updatedBy': session.uid,
          'directActivityId': activityId,
          'version': next,
        };
        if (operation == 'update') {
          final changed = {
            for (final e in metadata!.entries)
              if (e.value != item[e.key]) e.key: e.value,
          };
          final updated = changed.isNotEmpty;
          if (updated) {
            if (!_bounded(next, 1)) {
              throw const DirectInventoryFailure('out-of-range');
            }
            tx.update(itemPath, {
              ...changes,
              ...changed,
              'lastUpdateRequestHash': hash,
            });
          }
          final version = updated ? next : parsed.version;
          tx.set(activityPath, {
            ...audit,
            'type': updated ? 'inventory_updated' : 'inventory_update_noop',
            'fromVersion': parsed.version,
            'resultVersion': version,
            'updated': updated,
            'changedFields': changed.keys.toList()..sort(),
          });
          return {...ack, 'version': version, 'updated': updated};
        }
        if (!_bounded(next, 1)) {
          throw const DirectInventoryFailure('out-of-range');
        }
        if (operation == 'adjust-stock') {
          final amount = request['quantity'] as int;
          final incoming = request['direction'] == 'in';
          final delta = incoming ? amount : -amount;
          final movementUnit =
              recipeDeductionUnit ??
              (request['movementUnit'] as String?) ??
              parsed.unit;
          final factor = switch ((parsed.unit, movementUnit)) {
            ('kg', 'g') || ('L', 'ml') => 1000,
            _ when parsed.unit == movementUnit => 1,
            _ => 0,
          };

          if (factor == 0 || parsed.quantity > _safe ~/ factor) {
            _invalid();
          }

          final previousQuantity = parsed.quantity * factor;
          var quantity = previousQuantity + delta;
          if (quantity < 0) {
            throw const DirectInventoryFailure(
              'failed-precondition',
              reason: 'insufficient-stock',
            );
          }
          if (validateRecipePlan) {
            if (InventoryBusinessDate.isExpired(
              parsed.expiryDate,
              DateTime.now(),
            )) {
              throw const DirectInventoryFailure(
                'failed-precondition',
                reason: 'ingredient-expired',
              );
            }
            try {
              final plan = InventoryQuantityCodec.planRecipeDeduction(
                stockQuantity: parsed.quantity,
                stockUnit: parsed.unit,
                requiredQuantity: amount.toString(),
                requiredUnit: movementUnit,
              );
              if (plan.unit != movementUnit) _invalid();
              quantity = plan.quantity;
            } on FormatException {
              throw const DirectInventoryFailure(
                'failed-precondition',
                reason: 'ingredient-quantity-unavailable',
              );
            }
          }
          if (!_bounded(quantity)) {
            throw const DirectInventoryFailure('out-of-range');
          }
          final stock = {
            'fromVersion': parsed.version,
            'resultVersion': next,
            'direction': request['direction'],
            'quantity': amount,
            'unit': movementUnit,
            'previousQuantity': previousQuantity,
            'resultingQuantity': quantity,
            'reason': reason,
          };
          tx.update(itemPath, {
            ...changes,
            'quantity': quantity,
            if (movementUnit != parsed.unit) 'unit': movementUnit,
            'lastStockRequestHash': hash,
          });
          tx.set(movementPath!, {
            ...identity,
            ...stock,
            'createdAt': now,
            'payloadHash': _marker,
            'type': incoming ? 'stock_in' : 'stock_out',
            'delta': delta,
          });
          tx.set(activityPath, {
            ...audit,
            ...stock,
            'type': 'inventory_stock_adjusted',
            'itemName': parsed.name,
          });
          return {
            ...ack,
            'direction': request['direction'],
            'quantity': amount,
            'resultingQuantity': quantity,
            'version': next,
            'adjusted': true,
          };
        }
        final archive = request['action'] == 'archive';
        if (archive == parsed.isArchived || (archive && parsed.quantity != 0)) {
          throw const DirectInventoryFailure('failed-precondition');
        }
        final state = archive ? 'archived' : 'active';
        tx.update(itemPath, {
          ...changes,
          'lifecycleState': state,
          'lastLifecycleRequestHash': hash,
          'archivedAt': archive ? now : FieldValue.delete(),
          'archivedBy': archive ? session.uid : FieldValue.delete(),
        });
        tx.set(activityPath, {
          ...audit,
          'type': archive ? 'inventory_archived' : 'inventory_restored',
          'itemName': parsed.name,
          'fromState': parsed.lifecycleState.name,
          'resultState': state,
          'fromVersion': parsed.version,
          'resultVersion': next,
          'preservedQuantity': parsed.quantity,
        });
        return {
          ...ack,
          'lifecycleState': state,
          'version': next,
          'changed': true,
        };
      });
    } on FirebaseException catch (e) {
      final definite = [
        'permission-denied',
        'unauthenticated',
        'invalid-argument',
        'aborted',
      ].contains(e.code);
      throw DirectInventoryFailure(e.code, uncertain: !definite, reason: phase);
    }
  }

  Future<InventoryRow> _executeRecipeOperation(
    Map<String, Object> request,
    WorkspaceSession session,
    void Function() check, {
    required bool observe,
  }) async {
    final snapshot = Map<String, Object>.unmodifiable(request);
    final payload = mutationJournalCanonicalJson('recipe-stock-out', snapshot);
    final operationId = snapshot['idempotencyKey'] as String;
    if (snapshot['expectedCafeId'] != session.cafeId ||
        snapshot['expectedMembershipGeneration'] !=
            session.membershipGeneration ||
        !RegExp(r'^[A-Za-z0-9_-]{16,128}$').hasMatch(operationId)) {
      _invalid();
    }
    final items = recipeStockOutItems(snapshot);
    final operationHash = await sha256(
      'recipe-stock-out.v1\u0000${session.uid}\u0000${session.cafeId}\u0000$operationId',
    );
    final payloadHash = await sha256(payload);
    final ingredientBinding = <String, Map<String, Object?>>{
      for (final item in items)
        item['itemId'] as String: {
          'quantity': item['quantity'],
          'unit': item['unit'],
          'expectedVersion': item['expectedVersion'],
        },
    };
    final receiptPath =
        'cafes/${session.cafeId}/recipe_stock_receipts/$operationHash';
    final binding = {
      'schemaVersion': 1,
      'operationId': operationId,
      'cafeId': session.cafeId,
      'actorUid': session.uid,
      'generation': session.membershipGeneration,
      'payloadHash': payloadHash,
    };

    check();
    try {
      return await (observe ? readOnly ?? atomic : atomic)((transaction) async {
        await _checkRecipeAuthority(transaction, session);
        check();
        final receipt = await transaction.read(receiptPath);
        final receiptTime = receipt?['createdAt'];
        var validReceiptShape = true;
        if (receipt != null) {
          final legacyShape =
              receipt.length == binding.length + 1 &&
              !receipt.containsKey('ingredientCount') &&
              !receipt.containsKey('ingredients');

          final storedIngredients = receipt['ingredients'];

          final extendedShape =
              receipt.length == binding.length + 3 &&
              receipt['ingredientCount'] is int &&
              receipt['ingredientCount'] == items.length &&
              storedIngredients is Map &&
              storedIngredients.length == ingredientBinding.length &&
              ingredientBinding.entries.every((entry) {
                final stored = storedIngredients[entry.key];
                return stored is Map &&
                    stored.length == entry.value.length &&
                    stored['quantity'] is int &&
                    stored['expectedVersion'] is int &&
                    entry.value.entries.every(
                      (field) => stored[field.key] == field.value,
                    );
              });

          validReceiptShape = legacyShape || extendedShape;
        }
        if (receipt != null &&
            (!validReceiptShape ||
                binding.entries.any(
                  (entry) => receipt[entry.key] != entry.value,
                ) ||
                receiptTime is! Timestamp)) {
          throw const DirectInventoryFailure(
            'already-exists',
            uncertain: true,
            reason: 'recipe-receipt-conflict',
          );
        }
        if (observe && receipt == null) return {'state': 'unknown'};
        final buffer = _RecipeTransactionBuffer(transaction);
        final writer = FirestoreInventoryMutations(
          atomic: (body) => body(buffer),
          sha256: sha256,
          checkServer: checkServer,
        );
        final results = <Map<String, Object>>[];
        for (final item in items) {
          final childKey = await sha256(
            '$operationHash\u0000${item['itemId']}',
          );
          final result = await writer.execute(
            'adjust-stock',
            {
              ...session.mutationData,
              'idempotencyKey': childKey,
              'itemId': item['itemId']!,
              'expectedVersion': item['expectedVersion']!,
              'direction': 'out',
              'quantity': item['quantity']!,
              'reason': 'Recipe stock-out $payloadHash',
            },
            session,
            check,
            observe: receipt != null,
            recipeDeductionUnit: item['unit'] as String,
            validateRecipePlan: true,
            recipeReceiptTime: receiptTime as Timestamp?,
          );
          if (receipt == null && result['adjusted'] != true) {
            throw const DirectInventoryFailure(
              'already-exists',
              uncertain: true,
              reason: 'orphan-recipe-receipt',
            );
          }
          if (receipt != null && result['state'] != 'committed') {
            if (observe) return {'state': 'unknown'};
            throw const DirectInventoryFailure(
              'already-exists',
              uncertain: true,
              reason: 'mixed-recipe-receipts',
            );
          }
          final stock = receipt == null ? result : result['result'] as Map;
          results.add({
            'itemId': stock['itemId'] as String,
            'quantity': stock['quantity'] as int,
            'version': stock['version'] as int,
            'resultingQuantity': stock['resultingQuantity'] as int,
            'unit': item['unit']!,
          });
        }
        check();
        final result =
            validateMutationAcknowledgement('recipe-stock-out', snapshot, {
              'cafeId': session.cafeId,
              'operationId': operationId,
              'adjusted': receipt == null || observe,
              'results': results,
            });
        if (observe) return {'state': 'committed', 'result': result};
        if (receipt == null) {
          buffer.set(receiptPath, {
            ...binding,
            'createdAt': FieldValue.serverTimestamp(),
            'ingredientCount': items.length,
            'ingredients': ingredientBinding,
          });
          buffer.flush();
        }
        return Map<String, dynamic>.of(result);
      });
    } on FirebaseException catch (error) {
      throw DirectInventoryFailure(
        error.code,
        uncertain: ![
          'permission-denied',
          'unauthenticated',
          'invalid-argument',
          'aborted',
        ].contains(error.code),
        reason: 'recipe-transaction',
      );
    }
  }

  Future<void> _checkRecipeAuthority(
    InventoryTransaction tx,
    WorkspaceSession session,
  ) async {
    final cafe = await tx.read('cafes/${session.cafeId}');
    if (!session.isActive ||
        cafe?['status'] != 'active' ||
        cafe?['schemaVersion'] != 1 ||
        cafe?['ownerUid'] != session.ownerUid) {
      throw const DirectInventoryFailure('permission-denied');
    }
    Future<bool> authorized(String uid, String role, int? expected) async {
      final mapping = await tx.read('user_cafe_memberships/$uid');
      final member = await tx.read('cafes/${session.cafeId}/members/$uid');
      bool linked(InventoryRow? entry) =>
          entry?['schemaVersion'] == 1 &&
          entry?['status'] == 'active' &&
          entry?['uid'] == uid &&
          entry?['cafeId'] == session.cafeId;
      final generation = mapping?['membershipGeneration'];
      return linked(mapping) &&
          linked(member) &&
          member?['role'] == role &&
          mapping!.containsKey('membershipGeneration') ==
              member!.containsKey('membershipGeneration') &&
          generation == member['membershipGeneration'] &&
          (!mapping.containsKey('membershipGeneration') ||
              _bounded(generation)) &&
          (expected == null || (generation ?? 0) == expected);
    }

    if ((session.uid == session.ownerUid) != session.isOwner ||
        !await authorized(
          session.uid,
          session.role.name,
          session.membershipGeneration,
        ) ||
        (!session.isOwner &&
            !await authorized(session.ownerUid, 'owner', null))) {
      throw const DirectInventoryFailure('permission-denied');
    }
  }

  /// Atomically executes existing integer stock-out requests.
  ///
  /// This is a repository primitive, not a public Cook Now dispatch
  /// path. Durable recipe-level recovery and authorization wiring
  /// must be completed before exposing it to the application.
  Future<InventoryRow> executeRecipeStockOut(
    List<Map<String, Object>> requests,
    WorkspaceSession session,
    void Function() check, {
    Map<String, String> deductionUnits = const {},
  }) async {
    final units = Map<String, String>.unmodifiable(deductionUnits);
    final requestedIds = requests.map((r) => r['itemId']).toSet();

    if (units.keys.any((id) => !requestedIds.contains(id)) ||
        units.values.any((unit) => !_units.contains(unit))) {
      _invalid();
    }
    if (requests.isEmpty || requests.length > 10) {
      _invalid();
    }

    final snapshots = requests
        .map((request) => Map<String, Object>.unmodifiable(request))
        .toList(growable: false);

    final itemIds = <String>{};
    final keys = <String>{};

    for (final request in snapshots) {
      mutationJournalCanonicalJson('adjust-stock', request);

      if (request['direction'] != 'out' ||
          request['expectedCafeId'] != session.cafeId ||
          request['expectedMembershipGeneration'] !=
              session.membershipGeneration ||
          !itemIds.add(request['itemId'] as String) ||
          !keys.add(request['idempotencyKey'] as String)) {
        _invalid();
      }
    }

    check();

    if (!session.isActive) {
      throw const DirectInventoryFailure('permission-denied');
    }

    await checkServer(session);
    check();

    return atomic((transaction) async {
      check();

      final buffered = _RecipeTransactionBuffer(transaction);

      final existingWriter = FirestoreInventoryMutations(
        atomic: (body) => body(buffered),
        sha256: sha256,
        checkServer: checkServer,
      );

      final results = <InventoryRow>[];

      for (final request in snapshots) {
        check();

        final result = await existingWriter.execute(
          'adjust-stock',
          request,
          session,
          check,
          recipeDeductionUnit: units[request['itemId']],
        );

        results.add(result);
      }

      final newlyAdjusted = results
          .where((result) => result['adjusted'] == true)
          .length;

      // A mixed receipt state must never apply only the missing items.
      if (newlyAdjusted != 0 && newlyAdjusted != snapshots.length) {
        throw const DirectInventoryFailure(
          'failed-precondition',
          uncertain: true,
          reason: 'mixed-recipe-receipts',
        );
      }

      check();

      if (!session.isActive) {
        throw const DirectInventoryFailure('permission-denied');
      }

      buffered.flush();

      return {
        'cafeId': session.cafeId,
        'adjusted': newlyAdjusted == snapshots.length,
        'itemCount': snapshots.length,
        'results': results,
      };
    });
  }

  InventoryRow? _observed(
    String op,
    Map<String, Object> r,
    InventoryRow binding,
    InventoryRow? a,
    InventoryRow? item,
    InventoryRow? movement,
    String reason,
  ) {
    if (a == null ||
        item == null ||
        a['createdAt'] is! Timestamp ||
        binding.entries.any(
          (e) => e.key == 'metadata'
              ? a[e.key] is! Map || !mapEquals(e.value as Map, a[e.key] as Map)
              : a[e.key] != e.value,
        )) {
      return null;
    }
    final ack = {'cafeId': a['cafeId'], 'itemId': a['itemId']};
    if (op == 'create' || op == 'adjust-stock') {
      if (movement == null ||
          [
            'cafeId',
            'itemId',
            'actorUid',
            'requestHash',
            'schemaVersion',
            'createdAt',
            'quantity',
            'unit',
          ].any((k) => movement[k] != a[k]) ||
          a['quantity'] != r['quantity']) {
        return null;
      }
      if (op == 'create') {
        return a['type'] == 'inventory_created' &&
                a['itemName'] == binding['metadata']['name'] &&
                a['unit'] == binding['metadata']['unit'] &&
                movement['type'] == 'initial_stock' &&
                item['createRequestHash'] == a['requestHash'] &&
                item['createPayloadHash'] == _marker &&
                item['createdBy'] == a['actorUid'] &&
                item['cafeId'] == a['cafeId']
            ? {...ack, 'created': true}
            : null;
      }
    }
    final version = r['expectedVersion'] as int;
    if (a['fromVersion'] != version || !_bounded(a['resultVersion'], 1)) {
      return null;
    }
    if (op == 'update') {
      final updated = a['updated'];
      final fields = a['changedFields'];
      if (updated is! bool ||
          fields is! List ||
          fields.toSet().length != fields.length ||
          fields.any((k) => !(binding['metadata'] as Map).containsKey(k)) ||
          updated != fields.isNotEmpty ||
          a['resultVersion'] != version + (updated ? 1 : 0) ||
          a['type'] !=
              (updated ? 'inventory_updated' : 'inventory_update_noop')) {
        return null;
      }
      return {...ack, 'updated': updated, 'version': a['resultVersion']};
    }
    if (a['resultVersion'] != version + 1) return null;
    if (op == 'lifecycle') {
      final archive = r['action'] == 'archive';
      if (a['type'] !=
              (archive ? 'inventory_archived' : 'inventory_restored') ||
          a['fromState'] != (archive ? 'active' : 'archived') ||
          a['resultState'] != (archive ? 'archived' : 'active') ||
          !_bounded(a['preservedQuantity'])) {
        return null;
      }
      return {
        ...ack,
        'lifecycleState': a['resultState'],
        'changed': true,
        'version': a['resultVersion'],
      };
    }
    final delta = (r['quantity'] as int) * (r['direction'] == 'in' ? 1 : -1);
    if (a['type'] != 'inventory_stock_adjusted' ||
        a['direction'] != r['direction'] ||
        !_units.contains(a['unit']) ||
        a['reason'] != reason ||
        !_bounded(a['previousQuantity']) ||
        !_bounded(a['resultingQuantity']) ||
        a['previousQuantity'] + delta != a['resultingQuantity'] ||
        movement!['delta'] != delta ||
        movement['type'] != (delta > 0 ? 'stock_in' : 'stock_out') ||
        [
          'reason',
          'previousQuantity',
          'resultingQuantity',
          'payloadHash',
          'fromVersion',
          'resultVersion',
          'direction',
        ].any((k) => movement[k] != a[k])) {
      return null;
    }
    return {
      ...ack,
      'direction': a['direction'],
      'quantity': a['quantity'],
      'adjusted': true,
      'resultingQuantity': a['resultingQuantity'],
      'version': a['resultVersion'],
    };
  }
}
