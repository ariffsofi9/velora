import '../models/inventory_item.dart';
import '../models/saved_recipe.dart';
import 'inventory_business_date.dart';
import 'inventory_expiry_policy.dart';
import 'inventory_quantity_codec.dart';

enum RecipeAvailability {
  available,
  missing,
  insufficient,
  expired,
  unsupported,
  unknown,
}

String recipeIngredientNameKey(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+', unicode: true), ' ');

/// Inventory rows whose values can change availability for this recipe.
Map<String, ({String name, int quantity, String unit, DateTime expiry})>
recipeInventoryState(
  SavedRecipeContent recipe,
  Map<String, InventoryItem> stock,
) {
  final ids = recipe.ingredients.map((ingredient) => ingredient.itemId).toSet();
  final names = recipe.missingIngredients
      .map((ingredient) => recipeIngredientNameKey(ingredient.name))
      .toSet();
  return {
    for (final item in stock.values)
      if (!item.isArchived &&
          (ids.contains(item.id) ||
              names.contains(recipeIngredientNameKey(item.name))))
        item.id: (
          name: recipeIngredientNameKey(item.name),
          quantity: item.quantity,
          unit: item.unit,
          expiry: item.expiryDate,
        ),
  };
}

({
  Set<RecipeAvailability> issues,
  Map<String, RecipeAvailability> declaredIngredients,
  bool nearExpiry,
})
previewRecipeAvailability(
  SavedRecipeContent recipe,
  Map<String, InventoryItem>? stock,
  DateTime now, {
  int portions = 1,
}) {
  final issues = <RecipeAvailability>{};
  final declaredIngredients = <String, RecipeAvailability>{};
  var nearExpiry = false;
  final assignedIds = recipe.ingredients
      .map((ingredient) => ingredient.itemId)
      .toSet();

  RecipeAvailability check(SavedRecipeIngredient ingredient) {
    final row = checkRecipeStock(
      ingredient,
      stock,
      now,
      portions: portions,
      availabilityOnly: true,
    );
    if (row.status == RecipeAvailability.available) {
      nearExpiry |=
          InventoryBusinessDate.daysUntil(row.item!.expiryDate, now) <=
          InventoryExpiryPolicy.nearExpiryDays;
    } else {
      issues.add(row.status);
    }
    return row.status;
  }

  for (final ingredient in recipe.ingredients) {
    check(ingredient);
  }
  for (final ingredient in recipe.missingIngredients) {
    if (stock == null) {
      issues.add(RecipeAvailability.unknown);
      declaredIngredients[ingredient.name] = RecipeAvailability.unknown;
      continue;
    }
    final key = recipeIngredientNameKey(ingredient.name);
    final matches = stock.values
        .where(
          (item) =>
              !item.isArchived && recipeIngredientNameKey(item.name) == key,
        )
        .take(2)
        .toList();
    if (matches.length != 1 || !assignedIds.add(matches.single.id)) {
      declaredIngredients[ingredient.name] = RecipeAvailability.missing;
      continue;
    }
    final match = matches.single;
    final expiry = match.expiryDate;
    if (expiry.year < 1 ||
        expiry.year > 9999 ||
        expiry != InventoryBusinessDate.calendarDate(expiry)) {
      issues.add(RecipeAvailability.unsupported);
      declaredIngredients[ingredient.name] = RecipeAvailability.unsupported;
      continue;
    }
    final requirement = SavedRecipeIngredient.parse({
      'itemId': match.id,
      'quantity': ingredient.quantity,
      'unit': ingredient.unit,
    });
    declaredIngredients[ingredient.name] = check(requirement);
  }
  return (
    issues: issues,
    declaredIngredients: declaredIngredients,
    nearExpiry: nearExpiry,
  );
}

({
  RecipeAvailability status,
  String required,
  String? shortage,
  String? remaining,
  InventoryItem? item,
})
checkRecipeStock(
  SavedRecipeIngredient ingredient,
  Map<String, InventoryItem>? stock,
  DateTime now, {
  int portions = 1,
  bool availabilityOnly = false,
  bool allowUnitNormalization = false,
}) {
  final item = stock?[ingredient.itemId];
  var required = '${ingredient.quantity} ${ingredient.unit} × $portions';
  ({
    RecipeAvailability status,
    String required,
    String? shortage,
    String? remaining,
    InventoryItem? item,
  })
  row(RecipeAvailability status, {String? shortage, String? remaining}) => (
    status: status,
    required: required,
    shortage: shortage,
    remaining: remaining,
    item: item,
  );
  try {
    final base =
        InventoryQuantityCodec.parse(
          ingredient.quantity.toString(),
          ingredient.unit,
        ) *
        portions;
    required =
        '${InventoryQuantityCodec.format(base, ingredient.unit)} ${ingredient.unit}';
    if (stock == null) return row(RecipeAvailability.unknown);
    if (item == null || item.isArchived) return row(RecipeAvailability.missing);
    if (InventoryBusinessDate.isExpired(item.expiryDate, now)) {
      return row(RecipeAvailability.expired);
    }
    final unit = item.unit;
    if (InventoryQuantityCodec.baseUnit(unit) !=
        InventoryQuantityCodec.baseUnit(ingredient.unit)) {
      return row(RecipeAvailability.unsupported);
    }
    final available = InventoryQuantityCodec.fromLegacyQuantity(
      item.quantity,
      unit,
    );
    if (base > available) {
      return row(
        RecipeAvailability.insufficient,
        shortage:
            '${InventoryQuantityCodec.format(base - available, ingredient.unit)} ${ingredient.unit}',
      );
    }
    if (!availabilityOnly &&
        !allowUnitNormalization &&
        base % InventoryQuantityCodec.scale(unit) != 0) {
      return row(RecipeAvailability.unsupported);
    }

    if (allowUnitNormalization) {
      final plan = InventoryQuantityCodec.planRecipeDeduction(
        stockQuantity: item.quantity,
        stockUnit: unit,
        requiredQuantity: ingredient.quantity.toString(),
        requiredUnit: ingredient.unit,
        portions: portions,
      );

      return row(
        RecipeAvailability.available,
        remaining:
            '${InventoryQuantityCodec.format(plan.remainingBase, unit)} $unit',
      );
    }
    return row(
      RecipeAvailability.available,
      remaining:
          '${InventoryQuantityCodec.format(available - base, unit)} $unit',
    );
  } on FormatException {
    return row(RecipeAvailability.unsupported);
  }
}
