import 'inventory_quantity_display.dart';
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

String recipeIngredientNameKey(String name) {
  final key = name.trim().toLowerCase().replaceAll(
    RegExp(r'\s+', unicode: true),
    ' ',
  );
  return switch (key) {
    'oil' || 'minyak' || 'minyak masak' => 'cooking oil',
    'garam' || 'table salt' => 'salt',
    _ => key,
  };
}

/// Builds the versioned request for the ingredients displayed in Cook Now.
({
  List<Map<String, Object>> ingredients,
  List<Map<String, String>> requirements,
})?
recipeStockOutPlan(
  SavedRecipeContent recipe,
  Map<String, InventoryItem>? stock,
  DateTime now,
  int portions,
) {
  if (stock == null ||
      recipe.missingIngredients.isNotEmpty ||
      recipe.ingredients.isEmpty ||
      recipe.ingredients.length > 10) {
    return null;
  }
  final ingredients = <Map<String, Object>>[];
  final requirements = <Map<String, String>>[];
  final ids = <String>{};
  for (final ingredient in recipe.ingredients) {
    final row = checkRecipeStock(
      ingredient,
      stock,
      now,
      portions: portions,
      allowUnitNormalization: true,
    );
    if (row.status != RecipeAvailability.available ||
        !ids.add(ingredient.itemId)) {
      return null;
    }
    final item = row.item!;
    if (item.expiryDate !=
        InventoryBusinessDate.calendarDate(item.expiryDate)) {
      return null;
    }
    final quantity = ingredient.quantity.toString();
    final plan = InventoryQuantityCodec.planRecipeDeduction(
      stockQuantity: item.quantity,
      stockUnit: item.unit,
      requiredQuantity: quantity,
      requiredUnit: ingredient.unit,
      portions: portions,
    );
    ingredients.add({
      'itemId': item.id,
      'expectedVersion': item.version,
      'quantity': plan.deductedBase ~/ InventoryQuantityCodec.scale(plan.unit),
      'unit': plan.unit,
    });
    requirements.add({'quantity': quantity, 'unit': ingredient.unit});
  }
  return (ingredients: ingredients, requirements: requirements);
}

/// Read-only serving capacity using the same validated stock plan as Cook Now.
/// Null means unavailable or unsupported data; zero means insufficient stock.
/// This is a planning estimate, not a stock reservation or deduction.
int? recipeServingCapacity(
  SavedRecipeContent recipe,
  Map<String, InventoryItem>? stock,
  DateTime now,
) {
  if (stock == null ||
      recipe.missingIngredients.isNotEmpty ||
      recipe.ingredients.isEmpty ||
      recipe.ingredients.length > 10) {
    return null;
  }

  final ids = <String>{};
  int? capacity;

  try {
    for (final ingredient in recipe.ingredients) {
      if (!ids.add(ingredient.itemId)) return null;

      final row = checkRecipeStock(
        ingredient,
        stock,
        now,
        allowUnitNormalization: true,
      );

      if (row.status != RecipeAvailability.available &&
          row.status != RecipeAvailability.insufficient) {
        return null;
      }

      final item = row.item;
      if (item == null) return null;

      if (item.expiryDate !=
          InventoryBusinessDate.calendarDate(item.expiryDate)) {
        return null;
      }

      final required = InventoryQuantityCodec.recipeRequirementBase(
        ingredient.quantity.toString(),
        ingredient.unit,
        1,
      );

      final available = InventoryQuantityCodec.fromLegacyQuantity(
        item.quantity,
        item.unit,
      );

      final servings = available ~/ required;

      if (capacity == null || servings < capacity) {
        capacity = servings;
      }
    }
    return capacity;
  } on FormatException {
    return null;
  }
}

/// Limits a planning recommendation to whole servings supported by stock.
/// Forecast values are rounded upward; this never changes Cook Now limits.
int? recommendedPreparationServings(double? forecast, int? capacity) {
  if (forecast == null ||
      !forecast.isFinite ||
      forecast < 0 ||
      capacity == null ||
      capacity < 0) {
    return null;
  }

  if (forecast >= capacity) return capacity;
  return forecast.ceil();
}

/// Read-only shortages for forecast demand across registered menus.
/// Requirements are aggregated by inventory ID before subtracting stock.
/// Null means the supplied planning data cannot be qualified.
List<({InventoryItem item, int requiredBase, int shortageBase})>?
forecastRestockShortages(
  Iterable<({SavedRecipeContent recipe, double demand})> plans,
  Map<String, InventoryItem> stock,
  DateTime targetDate,
) {
  final totals = <String, BigInt>{};
  final usable = <String, int>{};
  final limit = BigInt.from(9007199254740991);

  try {
    for (final plan in plans) {
      final demand = plan.demand;
      final recipe = plan.recipe;

      if (!demand.isFinite ||
          demand < 0 ||
          demand > 9007199254740991 ||
          recipe.missingIngredients.isNotEmpty ||
          recipe.ingredients.isEmpty ||
          recipe.ingredients.length > 10) {
        return null;
      }

      if (demand == 0) continue;

      final servings = BigInt.from(demand.ceil());
      final ids = <String>{};

      for (final ingredient in recipe.ingredients) {
        if (!ids.add(ingredient.itemId)) return null;

        final row = checkRecipeStock(
          ingredient,
          stock,
          targetDate,
          allowUnitNormalization: true,
        );

        if (row.status != RecipeAvailability.available &&
            row.status != RecipeAvailability.insufficient &&
            row.status != RecipeAvailability.expired) {
          return null;
        }

        final item = row.item;

        if (item == null ||
            item.isArchived ||
            item.expiryDate !=
                InventoryBusinessDate.calendarDate(item.expiryDate)) {
          return null;
        }

        final required = InventoryQuantityCodec.recipeRequirementBase(
          ingredient.quantity.toString(),
          ingredient.unit,
          1,
        );

        final available = InventoryQuantityCodec.fromLegacyQuantity(
          item.quantity,
          item.unit,
        );

        usable[item.id] = row.status == RecipeAvailability.expired
            ? 0
            : available;

        final total =
            (totals[item.id] ?? BigInt.zero) + BigInt.from(required) * servings;

        if (total > limit) return null;

        totals[item.id] = total;
      }
    }

    final shortages =
        <({InventoryItem item, int requiredBase, int shortageBase})>[];

    for (final entry in totals.entries) {
      final required = entry.value.toInt();
      final shortage = required - usable[entry.key]!;

      if (shortage <= 0) continue;

      final item = stock[entry.key]!;

      // Qualify the display quantity using the existing codec.
      InventoryQuantityCodec.format(shortage, item.unit);

      shortages.add((
        item: item,
        requiredBase: required,
        shortageBase: shortage,
      ));
    }

    // Compare relative shortages rather than incompatible physical units.
    shortages.sort((a, b) {
      final left = BigInt.from(a.shortageBase) * BigInt.from(b.requiredBase);
      final right = BigInt.from(b.shortageBase) * BigInt.from(a.requiredBase);
      final ratio = right.compareTo(left);

      return ratio != 0 ? ratio : a.item.id.compareTo(b.item.id);
    });

    return shortages;
  } on FormatException {
    return null;
  }
}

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
  Map<String, InventoryItem> declaredStock,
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
  final declaredStock = <String, InventoryItem>{};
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
      allowUnitNormalization: true,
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
      issues.add(RecipeAvailability.missing);
      declaredIngredients[ingredient.name] = RecipeAvailability.missing;
      continue;
    }
    final match = matches.single;
    declaredStock[ingredient.name] = match;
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
    declaredStock: declaredStock,
    nearExpiry: nearExpiry,
  );
}

({
  RecipeAvailability status,
  String required,
  String? shortage,
  String? remaining,
  String? available,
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
  final candidate = stock?[ingredient.itemId];
  final item = candidate?.id == ingredient.itemId ? candidate : null;
  var required = '${ingredient.quantity} ${ingredient.unit} × $portions';
  String? stockAvailable;
  ({
    RecipeAvailability status,
    String required,
    String? shortage,
    String? remaining,
    String? available,
    InventoryItem? item,
  })
  row(RecipeAvailability status, {String? shortage, String? remaining}) => (
    status: status,
    required: required,
    shortage: shortage,
    remaining: remaining,
    available: stockAvailable,
    item: item,
  );
  try {
    final base = InventoryQuantityCodec.recipeRequirementBase(
      ingredient.quantity.toString(),
      ingredient.unit,
      portions,
    );
    required = inventoryBaseQuantityDisplay(base, ingredient.unit);
    if (stock == null) return row(RecipeAvailability.unknown);
    if (item == null || item.isArchived) return row(RecipeAvailability.missing);
    final unit = item.unit;
    if (InventoryQuantityCodec.baseUnit(unit) !=
        InventoryQuantityCodec.baseUnit(ingredient.unit)) {
      return row(RecipeAvailability.unsupported);
    }
    final available = InventoryQuantityCodec.fromLegacyQuantity(
      item.quantity,
      unit,
    );
    stockAvailable = inventoryBaseQuantityDisplay(available, ingredient.unit);
    if (InventoryBusinessDate.isExpired(item.expiryDate, now)) {
      return row(RecipeAvailability.expired);
    }
    if (allowUnitNormalization &&
        item.expiryDate !=
            InventoryBusinessDate.calendarDate(item.expiryDate)) {
      return row(RecipeAvailability.unsupported);
    }
    if (base > available) {
      return row(
        RecipeAvailability.insufficient,
        shortage: inventoryBaseQuantityDisplay(
          base - available,
          ingredient.unit,
        ),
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
        remaining: inventoryBaseQuantityDisplay(plan.remainingBase, unit),
      );
    }
    return row(
      RecipeAvailability.available,
      remaining: inventoryBaseQuantityDisplay(available - base, unit),
    );
  } on FormatException {
    return row(RecipeAvailability.unsupported);
  }
}
