import '../models/inventory_item.dart';
import 'inventory_batch_policy.dart';
import 'inventory_batch_mutations.dart';
import 'inventory_business_date.dart';
import 'inventory_quantity_codec.dart';

/// Local persistence contract, not an activated Firestore schema.
class InventoryBatchSnapshot {
  static const schemaVersion = 2;

  final String itemId;
  final String displayUnit;
  final int version;
  final List<InventoryBatch> batches;

  InventoryBatchSnapshot({
    required this.itemId,
    required this.displayUnit,
    required this.version,
    required Iterable<InventoryBatch> batches,
  }) : batches = List.unmodifiable(batches) {
    if (itemId.isEmpty ||
        itemId.trim() != itemId ||
        itemId.contains('/') ||
        itemId == '.' ||
        itemId == '..' ||
        itemId.length > 128) {
      throw ArgumentError('Invalid item identity.');
    }

    if (version < 1 || version > InventoryBatch.maxQuantity) {
      throw ArgumentError('Invalid item version.');
    }

    final unit = InventoryQuantityCodec.baseUnit(displayUnit);

    if (this.batches.any((batch) => batch.unit != unit)) {
      throw ArgumentError('Batch unit mismatch.');
    }

    InventoryBatchPolicy.physicalStock(this.batches);
  }

  int get physicalStock => InventoryBatchPolicy.physicalStock(batches);

  int usableStockAt(DateTime instant) => InventoryBatchPolicy.usableStock(
    batches,
    InventoryBusinessDate.at(instant),
  );

  int unavailableStockAt(DateTime instant) =>
      physicalStock - usableStockAt(instant);

  String get physicalDisplay =>
      InventoryQuantityCodec.format(physicalStock, displayUnit);

  String usableDisplayAt(DateTime instant) =>
      InventoryQuantityCodec.format(usableStockAt(instant), displayUnit);

  Map<String, Object?> toMap() => {
    'schemaVersion': schemaVersion,
    'itemId': itemId,
    'displayUnit': displayUnit,
    'version': version,
    'physicalBaseQuantity': physicalStock,
    'batches': batches
        .map(
          (batch) => {
            'id': batch.id,
            'unit': batch.unit.name,
            'quantity': batch.quantity,
            'expiryDate': batch.expiryDate?.toIso8601String(),
            'receivedAt': batch.receivedAt.toUtc().toIso8601String(),
          },
        )
        .toList(growable: false),
  };

  factory InventoryBatchSnapshot.fromMap(Map<String, Object?> data) {
    if (data['schemaVersion'] != schemaVersion) {
      throw const FormatException('Unsupported batch schema.');
    }

    final raw = data['batches'];

    if (raw is! List) {
      throw const FormatException('Invalid batch list.');
    }

    final batches = raw
        .map((value) {
          if (value is! Map) {
            throw const FormatException('Invalid batch record.');
          }

          final expiry = value['expiryDate'];
          final received = value['receivedAt'];

          return InventoryBatch(
            id: value['id'] as String,
            unit: BatchUnit.values.byName(value['unit'] as String),
            quantity: value['quantity'] as int,
            expiryDate: expiry == null
                ? null
                : _canonicalDate(expiry as String),
            receivedAt: _canonicalInstant(received as String),
          );
        })
        .toList(growable: false);

    final snapshot = InventoryBatchSnapshot(
      itemId: data['itemId'] as String,
      displayUnit: data['displayUnit'] as String,
      version: data['version'] as int,
      batches: batches,
    );

    if (data['physicalBaseQuantity'] is! int ||
        data['physicalBaseQuantity'] != snapshot.physicalStock) {
      throw const FormatException('Aggregate stock mismatch.');
    }

    return snapshot;
  }

  static DateTime _canonicalInstant(String text) {
    final parsed = DateTime.parse(text);

    if (!parsed.isUtc || parsed.toIso8601String() != text) {
      throw const FormatException('Noncanonical timestamp.');
    }

    return parsed;
  }

  static DateTime _canonicalDate(String text) {
    final parsed = _canonicalInstant(text);
    InventoryBatch.validateDate(parsed);
    return parsed;
  }

  /// Read-only preview. Ambiguous legacy dates are never invented.
  factory InventoryBatchSnapshot.previewLegacy(InventoryItem item) {
    if (item.isArchived) {
      throw StateError('Archived item cannot be migrated here.');
    }

    final expiry = item.expiryDate;

    DateTime? verifiedExpiry;

    if (expiry.isUtc &&
        expiry == DateTime.utc(expiry.year, expiry.month, expiry.day)) {
      verifiedExpiry = expiry;
    }

    return InventoryBatchSnapshot(
      itemId: item.id,
      displayUnit: item.unit,
      version: item.version,
      batches: [
        InventoryBatch(
          id: item.id,
          unit: InventoryQuantityCodec.baseUnit(item.unit),
          quantity: InventoryQuantityCodec.fromLegacyQuantity(
            item.quantity,
            item.unit,
          ),
          expiryDate: verifiedExpiry,
          receivedAt: item.createdAt.toUtc(),
        ),
      ],
    );
  }

  void _checkVersion(int expectedVersion) {
    if (expectedVersion != version) {
      throw StateError('Inventory version conflict.');
    }

    if (version >= InventoryBatch.maxQuantity) {
      throw StateError('Inventory version exhausted.');
    }
  }

  InventoryBatchSnapshot _next(BatchMutationResult result) =>
      InventoryBatchSnapshot(
        itemId: itemId,
        displayUnit: displayUnit,
        version: version + 1,
        batches: result.batches,
      );

  InventoryBatchSnapshot stockIn({
    required InventoryBatch incoming,
    required int expectedVersion,
  }) {
    _checkVersion(expectedVersion);

    return _next(
      InventoryBatchMutations.stockIn(
        batches: batches,
        incoming: incoming,
        expectedUnit: InventoryQuantityCodec.baseUnit(displayUnit),
      ),
    );
  }

  InventoryBatchSnapshot stockOut({
    required String quantity,
    required int expectedVersion,
    required DateTime instant,
  }) {
    _checkVersion(expectedVersion);

    return _next(
      InventoryBatchMutations.stockOut(
        batches: batches,
        quantity: InventoryQuantityCodec.parse(quantity, displayUnit),
        businessDate: InventoryBusinessDate.at(instant),
      ),
    );
  }

  InventoryBatchSnapshot disposeExpired({
    required String batchId,
    required String quantity,
    required String reason,
    required int expectedVersion,
    required DateTime instant,
  }) {
    _checkVersion(expectedVersion);

    if (reason.trim().isEmpty || reason.trim().length > 200) {
      throw ArgumentError('A valid disposal reason is required.');
    }

    return _next(
      InventoryBatchMutations.disposeExpired(
        batches: batches,
        batchId: batchId,
        quantity: InventoryQuantityCodec.parse(quantity, displayUnit),
        businessDate: InventoryBusinessDate.at(instant),
      ),
    );
  }
}
