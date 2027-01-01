/// Presentation-only quantity formatting.
/// Never use for storage, validation or mutation payloads.
String inventoryQuantityDisplay(
  Object? quantity,
  Object? unit, {
  bool compact = false,
}) {
  final fallback = "$quantity ${compact && unit == 'ml' ? 'mL' : unit}";

  if (quantity is! int ||
      quantity < 0 ||
      quantity > 9007199254740991 ||
      unit is! String) {
    return fallback;
  }

  if ((unit != 'g' && unit != 'ml') || quantity < 1000) {
    return fallback;
  }

  if (compact) {
    final hundredths = (quantity + 5) ~/ 10;
    final fraction = (hundredths % 100)
        .toString()
        .padLeft(2, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    final whole = hundredths ~/ 100;
    final value = fraction.isEmpty ? '$whole' : '$whole.$fraction';
    return "${quantity % 10 == 0 ? '' : '≈ '}$value ${unit == 'g' ? 'kg' : 'L'}";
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
