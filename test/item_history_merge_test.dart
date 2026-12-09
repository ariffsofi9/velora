import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/item_history_merge.dart';

ItemHistoryEntry<String> entry(
  String id, {
  ItemHistorySource source = ItemHistorySource.movement,
  ItemHistoryKind kind = ItemHistoryKind.stockIn,
  String cafeId = 'cafe-a',
  String itemId = 'milk',
  int minute = 1,
}) {
  return ItemHistoryEntry(
    id: id,
    cafeId: cafeId,
    itemId: itemId,
    createdAt: DateTime.utc(2026, 12, 9, 10, minute),
    source: source,
    kind: kind,
    payload: '${source.name}:$id',
  );
}

List<ItemHistoryRecord<String>> merge(
  Iterable<ItemHistoryEntry<String>> entries,
) {
  return ItemHistoryMerge.merge(
    cafeId: 'cafe-a',
    itemId: 'milk',
    entries: entries,
  );
}

void main() {
  test('correlated stock movement and activity appear once', () {
    final result = merge([
      entry('stock_request-a'),
      entry('inventory_stock_request-a', source: ItemHistorySource.activity),
    ]);

    expect(result, hasLength(1));
    expect(result.single.movement?.id, 'stock_request-a');
    expect(result.single.activity?.id, 'inventory_stock_request-a');
    expect(result.single.primary.source, ItemHistorySource.movement);
  });

  test('initial stock and creation correlate without losing data', () {
    final result = merge([
      entry('create_request-a', kind: ItemHistoryKind.initialStock),
      entry(
        'inventory_create_request-a',
        source: ItemHistorySource.activity,
        kind: ItemHistoryKind.initialStock,
      ),
    ]);

    expect(result, hasLength(1));
    expect(result.single.movement, isNotNull);
    expect(result.single.activity, isNotNull);
  });

  test('different transactions with equal timestamps remain separate', () {
    final result = merge([
      entry('stock_a'),
      entry('inventory_stock_b', source: ItemHistorySource.activity),
    ]);

    expect(result, hasLength(2));
  });

  test('stock in and stock out cannot correlate', () {
    final result = merge([
      entry('stock_a'),
      entry(
        'inventory_stock_a',
        source: ItemHistorySource.activity,
        kind: ItemHistoryKind.stockOut,
      ),
    ]);

    expect(result, hasLength(2));
  });

  test('unmatched historical movement remains visible', () {
    final result = merge([entry('legacy-movement')]);

    expect(result, hasLength(1));
    expect(result.single.movement, isNotNull);
    expect(result.single.activity, isNull);
  });

  test('unmatched historical activity remains visible', () {
    final result = merge([
      entry('legacy-activity', source: ItemHistorySource.activity),
    ]);

    expect(result, hasLength(1));
    expect(result.single.activity, isNotNull);
  });

  test('metadata and lifecycle events are retained independently', () {
    final result = merge([
      entry(
        'inventory_updated_a',
        source: ItemHistorySource.activity,
        kind: ItemHistoryKind.other,
      ),
      entry(
        'inventory_archived_a',
        source: ItemHistorySource.activity,
        kind: ItemHistoryKind.other,
      ),
    ]);

    expect(result, hasLength(2));
  });

  test('duplicate records across loaded pages appear once', () {
    final first = entry('stock_a');

    expect(merge([first, first]), hasLength(1));
  });

  test('conflicting repeated identity fails closed', () {
    expect(
      () => merge([entry('stock_a', minute: 1), entry('stock_a', minute: 2)]),
      throwsStateError,
    );
  });

  test('records from another workspace fail closed', () {
    expect(
      () => merge([entry('stock_a'), entry('stock_b', cafeId: 'cafe-b')]),
      throwsStateError,
    );
  });

  test('records for another item fail closed', () {
    expect(
      () => merge([entry('stock_a'), entry('stock_b', itemId: 'sugar')]),
      throwsStateError,
    );
  });

  test('empty record identities fail closed', () {
    expect(() => merge([entry('')]), throwsStateError);
  });

  test('empty workspace scope is rejected', () {
    expect(
      () => ItemHistoryMerge.merge(
        cafeId: '',
        itemId: 'milk',
        entries: [entry('stock_a')],
      ),
      throwsArgumentError,
    );
  });

  test('newest-first ordering is stable for equal dates', () {
    final result = merge([
      entry('stock_z', minute: 1),
      entry('stock_b', minute: 3),
      entry('stock_a', minute: 1),
    ]);

    expect(result.map((record) => record.primary.id), [
      'stock_b',
      'stock_a',
      'stock_z',
    ]);
  });

  test('completed sources provide only the newest two records', () {
    final records = merge([
      entry('stock_a', minute: 1),
      entry('stock_b', minute: 2),
      entry('stock_c', minute: 3),
    ]);

    final result = ItemHistoryMerge.confirmedPreview(
      records: records,
      movementsComplete: true,
      activitiesComplete: true,
    );

    expect(result.map((record) => record.primary.id), ['stock_c', 'stock_b']);
  });

  test('incomplete source with no frontier cannot confirm preview', () {
    final records = merge([entry('stock_a', minute: 1)]);

    expect(
      ItemHistoryMerge.confirmedPreview(
        records: records,
        movementsComplete: true,
        activitiesComplete: false,
      ),
      isEmpty,
    );
  });

  test('preview excludes records at or beyond unresolved frontier', () {
    final records = merge([
      entry('stock_a', minute: 1),
      entry('stock_b', minute: 2),
      entry('stock_c', minute: 3),
    ]);

    final result = ItemHistoryMerge.confirmedPreview(
      records: records,
      movementsComplete: true,
      activitiesComplete: false,
      activityFrontier: DateTime.utc(2026, 12, 9, 10, 2),
    );

    expect(result.map((record) => record.primary.id), ['stock_c']);
  });

  test('empty sources produce an honest empty history', () {
    expect(merge([]), isEmpty);
  });

  test('merged result cannot be modified by presentation', () {
    final records = merge([entry('stock_a')]);

    expect(records.clear, throwsUnsupportedError);
  });
}
