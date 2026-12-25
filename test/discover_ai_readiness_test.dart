import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/saved_recipe.dart';
import 'package:velora/screens/suggestions/restock_suggestion_service.dart';
import 'package:velora/widgets/suggestions/empty_card.dart';

import 'workspace_saved_recipe_repository_test.dart' as fixtures;

InventoryItem item(
  String id,
  int quantity,
  int days, {
  String unit = 'kg',
  bool archived = false,
}) {
  final now = DateTime.now();
  final date = DateTime(now.year, now.month, now.day + days);

  return InventoryItem(
    id: id,
    name: id,
    category: 'Food',
    quantity: quantity,
    unit: unit,
    expiryDate: date,
    imageUrl: '',
    createdAt: now,
    lifecycleState: archived
        ? InventoryLifecycleState.archived
        : InventoryLifecycleState.active,
    archivedAt: archived ? now : null,
    archivedBy: archived ? 'owner' : null,
  );
}

void main() {
  final service = RestockSuggestionService();

  test('Expired inventory receives expiry-first guidance', () {
    final result = service.generateSuggestions([
      item('Expired milk', 10, -2, unit: 'L'),
    ]).single;

    expect(result.priorityLabel, 'Expired');
    expect(result.quantity, 10);
    expect(result.unit, 'L');
    expect(result.suggestion, contains('expired stock'));
    expect(result.reason, contains('10 L'));
  });

  test('Low stock retains its actual unit', () {
    final result = service.generateSuggestions([
      item('Chicken wing', 1, 10),
    ]).single;

    expect(result.priorityLabel, 'Low stock');
    expect(result.quantity, 1);
    expect(result.unit, 'kg');
    expect(result.reason, contains('1 kg'));
    expect(result.suggestion, isNot(contains('1-2 days')));
  });

  test('Out-of-stock guidance does not depend on expiry', () {
    final result = service.generateSuggestions([
      item('Empty stock', 0, -2),
    ]).single;

    expect(result.priorityLabel, 'Out of stock');
  });

  test('Shared three-day near-expiry threshold is retained', () {
    final results = service.generateSuggestions([
      item('Due in three days', 10, 3),
      item('Due in four days', 10, 4),
    ]);

    expect(results, hasLength(1));
    expect(results.single.itemName, 'Due in three days');
    expect(results.single.priorityLabel, 'Near expiry');
  });

  test('Archived inventory cannot generate restock advice', () {
    final results = service.generateSuggestions([
      item('Archived item', 0, -2, archived: true),
    ]);

    expect(results, isEmpty);
  });

  test('Duplicate inventory IDs do not duplicate advice', () {
    final same = item('Same item', 1, 10);

    expect(service.generateSuggestions([same, same]), hasLength(1));
  });

  for (final provider in ['groq', 'deepseek', 'gemini']) {
    test('$provider attribution survives saved recipe parsing', () {
      final attribution = fixtures.attribution()..['provider'] = provider;

      final parsed = SavedRecipeAttribution.parse(attribution);
      expect(parsed.provider, provider);
      expect(parsed.toJson(), attribution);

      final record = fixtures.record()..['submittedAttribution'] = attribution;

      final detail = SavedRecipe.parse(
        record,
        projectId: 'velora-spark-test',
        cafeId: 'cafe',
      );

      expect(detail.provenance.attribution.provider, provider);
      expect(detail.provenance.evidence, 'unverified-attribution');

      final summary = SavedRecipeSummary.parse(
        fixtures.summary()..['submittedAttribution'] = attribution,
      );

      expect(summary.provenance.attribution.provider, provider);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('Near expiry empty card follows $brightness theme', (
      tester,
    ) async {
      final theme = ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.brown,
          brightness: brightness,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: EmptyCard(text: 'No items nearing expiry.'),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(EmptyCard),
              matching: find.byType(Container),
            )
            .first,
      );

      final decoration = container.decoration! as BoxDecoration;

      expect(
        decoration.color,
        brightness == Brightness.light
            ? const Color(0xFFF6FAFA)
            : theme.colorScheme.surfaceContainer,
      );

      final text = tester.widget<Text>(find.text('No items nearing expiry.'));

      expect(text.style?.color, theme.colorScheme.onSurfaceVariant);
      expect(tester.takeException(), isNull);
    });
  }
}
