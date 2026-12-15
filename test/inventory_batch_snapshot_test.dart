import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_business_date.dart';

void main() {
  final beforeMidnight = DateTime.utc(2026, 12, 8, 15, 59, 59);
  final midnight = DateTime.utc(2026, 12, 8, 16);
  final expiry = DateTime.utc(2026, 12, 8);

  test('Malaysia date before midnight', () {
    expect(InventoryBusinessDate.at(beforeMidnight), expiry);
  });

  test('Malaysia date at midnight', () {
    expect(InventoryBusinessDate.at(midnight), DateTime.utc(2026, 12, 9));
  });

  test('expiry remains usable throughout expiry day', () {
    expect(InventoryBusinessDate.isExpired(expiry, beforeMidnight), isFalse);
  });

  test('expiry changes at Malaysia midnight', () {
    expect(InventoryBusinessDate.isExpired(expiry, midnight), isTrue);
  });

  test('Malaysia year rollover', () {
    expect(
      InventoryBusinessDate.at(DateTime.utc(2026, 12, 31, 16)),
      DateTime.utc(2027, 1, 1),
    );
  });
}
