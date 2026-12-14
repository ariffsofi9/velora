/// Presentation-only quantity formatting.
/// Never use for storage, validation or mutation payloads.
String inventoryQuantityDisplay(Object? quantity, Object? unit) {
  final fallback = '$quantity $unit';

  if (quantity is! int ||
      quantity < 0 ||
      quantity > 9007199254740991 ||
      unit is! String) {
    return fallback;
  }

  if ((unit != 'g' && unit != 'ml') || quantity < 1000) {
    return fallback;
  }

  final whole = quantity ~/ 1000;
  final remainder = quantity % 1000;
  final displayUnit = unit == 'g' ? 'kg' : 'L';

  if (remainder == 0) {
    return '$whole $displayUnit';
  }

  final fraction = remainder
      .toString()
      .padLeft(3, '0')
      .replaceFirst(RegExp(r'0+$'), '');

  return '$whole.$fraction $displayUnit';
}

/// Presentation only: formats an integer base quantity.
String inventoryBaseQuantityDisplay(int base, String unit) {
  final baseUnit = switch (unit) {
    'kg' || 'g' => 'g',
    'L' || 'ml' => 'ml',
    _ => unit,
  };

  return inventoryQuantityDisplay(base, baseUnit);
}
