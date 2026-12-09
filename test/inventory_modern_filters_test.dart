import 'package:flutter_test/flutter_test.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/screens/inventory/utils_inventory/inventory_sort_helper.dart';
import 'package:velora/screens/inventory/widgets_inventory/inventory_filter_chips.dart';

InventoryItem item(String id, int quantity, int days) {
  return InventoryItem.fromMap(id, {
    'name': id,
    'category': 'Dairy',
    'quantity': quantity,
    'unit': 'L',
    'expiryDate': DateTime.now().add(Duration(days: days)),
    'createdAt': DateTime.now(),
    'imageUrl': '',
  });
}

void main() {
  test('all five inventory filters are available', () {
    expect(InventoryFilterChips.filters, [
      'All Items',
      'Low Stock',
      'Near Expiry',
      'Out of Stock',
      'Expired',
    ]);
  });

  test('Out of Stock excludes positive quantities', () {
    final items = [
      item('empty', 0, 10),
      item('low', 2, 10),
      item('normal', 12, 10),
    ];

    expect(
      InventorySortHelper.filterItems(
        items,
        'Out of Stock',
      ).map((item) => item.id),
      ['empty'],
    );
  });

  test('Expired excludes today and future expiry', () {
    final items = [
      item('expired', 12, -2),
      item('today', 12, 0),
      item('future', 12, 10),
    ];

    expect(
      InventorySortHelper.filterItems(items, 'Expired').map((item) => item.id),
      ['expired'],
    );
  });

  test('Low stock and expired classifications can overlap', () {
    final items = [item('milk', 2, -2)];

    expect(InventorySortHelper.filterItems(items, 'Low Stock'), hasLength(1));

    expect(InventorySortHelper.filterItems(items, 'Expired'), hasLength(1));
  });
}
