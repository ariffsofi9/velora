import 'saved_recipe.dart';

class RecipeHistoryEntry {
  final String id;
  final DateTime generatedAt;
  final String provider;
  final SavedRecipeContent recipe;
  final bool canPrepare;
  final List<String> missingIngredients;
  final DateTime checkedAt;

  const RecipeHistoryEntry._({
    required this.id,
    required this.generatedAt,
    required this.provider,
    required this.recipe,
    required this.canPrepare,
    required this.missingIngredients,
    required this.checkedAt,
  });

  factory RecipeHistoryEntry.parse(Object? raw) {
    final data = SavedRecipeValidation.fields(raw, [
      'id',
      'generatedAt',
      'provider',
      'recipe',
      'availability',
    ]);

    final availability = SavedRecipeValidation.fields(data['availability'], [
      'canPrepare',
      'missingIngredients',
      'checkedAt',
    ]);

    final missing = availability['missingIngredients'];
    final canPrepare = availability['canPrepare'];

    if (!SavedRecipeValidation.digest(data['id']) ||
        !['gemini', 'groq', 'deepseek'].contains(data['provider']) ||
        !SavedRecipeValidation.integer(data['generatedAt']) ||
        !SavedRecipeValidation.integer(availability['checkedAt']) ||
        canPrepare is! bool ||
        missing is! List ||
        missing.length > 10 ||
        missing.any((id) => !SavedRecipeValidation.id(id)) ||
        missing.toSet().length != missing.length) {
      SavedRecipeValidation.invalid();
    }

    final recipe = SavedRecipeContent.parse(data['recipe']);
    final ingredientIds = recipe.ingredients.map((i) => i.itemId).toSet();

    if (canPrepare != (missing.isEmpty && recipe.missingIngredients.isEmpty) ||
        missing.any((id) => !ingredientIds.contains(id))) {
      SavedRecipeValidation.invalid();
    }

    final generatedAt = (data['generatedAt'] as num).toInt();
    final checkedAt = (availability['checkedAt'] as num).toInt();

    if (generatedAt > checkedAt ||
        checkedAt - generatedAt >= const Duration(days: 30).inMilliseconds) {
      SavedRecipeValidation.invalid();
    }

    return RecipeHistoryEntry._(
      id: data['id'] as String,
      generatedAt: DateTime.fromMillisecondsSinceEpoch(
        generatedAt,
        isUtc: true,
      ),
      provider: data['provider'] as String,
      recipe: recipe,
      canPrepare: canPrepare,
      missingIngredients: List<String>.unmodifiable(missing),
      checkedAt: DateTime.fromMillisecondsSinceEpoch(checkedAt, isUtc: true),
    );
  }
}

class RecipeHistory {
  final String cafeId;
  final List<RecipeHistoryEntry> entries;

  const RecipeHistory._(this.cafeId, this.entries);

  factory RecipeHistory.parse(Object? raw, {required String expectedCafeId}) {
    final data = SavedRecipeValidation.fields(raw, [
      'schemaVersion',
      'cafeId',
      'entries',
    ]);

    final rows = data['entries'];

    if (data['schemaVersion'] != 1 ||
        !SavedRecipeValidation.id(expectedCafeId) ||
        data['cafeId'] != expectedCafeId ||
        rows is! List ||
        rows.length > 50) {
      SavedRecipeValidation.invalid();
    }

    final entries = rows.map(RecipeHistoryEntry.parse).toList();

    if (entries.map((entry) => entry.id).toSet().length != entries.length) {
      SavedRecipeValidation.invalid();
    }

    return RecipeHistory._(
      expectedCafeId,
      List<RecipeHistoryEntry>.unmodifiable(entries),
    );
  }
}
