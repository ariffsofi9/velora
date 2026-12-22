import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/localization/app_language.dart';
import 'package:velora/core/localization/recipe_title.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/screens/inventory/add_item/widgets_add/add_item_text_field.dart';
import 'package:velora/screens/inventory/widgets_inventory/catalog_ingredient_text.dart';

void main() {
  test(
    'only verified titles are translated and unknown titles stay verbatim',
    () {
      expect(recipeTitleForDisplay('Banana Bread', 'ms'), 'Banana Bread');
      expect(recipeTitleForDisplay('Roti Pisang', 'en'), 'Roti Pisang');
      expect(recipeTitleForDisplay('Banana Bread', 'en'), 'Banana Bread');
      expect(
        recipeTitleForDisplay('Banana Bread with Walnuts', 'ms'),
        'Banana Bread with Walnuts',
      );
      expect(
        recipeTitleForDisplay('  House Special  ', 'ms'),
        '  House Special  ',
      );
    },
  );

  test('established dish names remain natural in both locales', () {
    for (final locale in ['en', 'ms']) {
      for (final title in [
        'Char Kuey Teow',
        'Mee Goreng Udang',
        'Nasi Lemak',
        'French Toast',
        'Spaghetti Carbonara',
      ]) {
        expect(recipeTitleForDisplay(title, locale), title);
      }
    }
  });

  testWidgets('Salt and verified Malay aliases resolve the bundled photo', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final catalog = await InventoryCatalog.load(rootBundle);
      final salt = catalog.items.singleWhere((item) => item.id == 'salt');
      expect(salt.displayName('en'), 'Salt');
      expect(salt.displayName('ms'), 'Garam');
      for (final label in ['Salt', '  sAlT  ', 'Garam', 'Table Salt']) {
        expect(catalog.photoForName(label), salt.photoReference);
      }
      expect(catalog.photoForName('Salted Water'), isNull);
      final asset = InventoryCatalog.photoAsset(salt.photoReference)!;
      expect(asset, 'assets/inventory_catalog/photos/salt.webp');
      expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(0));
    });
  });

  testWidgets(
    'catalog label follows AppLanguage and custom labels stay verbatim',
    (tester) async {
      final catalog = await tester.runAsync(
        () => InventoryCatalog.load(rootBundle),
      );
      expect(catalog!.items, hasLength(196));
      expect(
        catalog.items.every((item) => item.nameMs.trim().isNotEmpty),
        isTrue,
      );
      final lamb = catalog.items.singleWhere((item) => item.id == 'lamb');
      expect(lamb.displayName('ms'), 'Daging Biri-biri Muda');
      expect(catalog.photoForName('Daging Kambing'), lamb.photoReference);
      InventoryItem item(String id, String name, String imageUrl) =>
          InventoryItem(
            id: id,
            name: name,
            category: 'Meat',
            quantity: 1,
            expiryDate: DateTime(2027),
            imageUrl: imageUrl,
            createdAt: DateTime(2026),
          );
      final verified = item('verified', 'Lamb', lamb.photoReference);
      final renamed = item('renamed', 'House Lamb', lamb.photoReference);
      final noIdentity = item('custom', 'Lamb', '');
      final oldLocale = AppLanguage.locale.value;
      addTearDown(() => AppLanguage.locale.value = oldLocale);
      AppLanguage.locale.value = const Locale('en');
      await tester.pumpWidget(
        ValueListenableBuilder<Locale?>(
          valueListenable: AppLanguage.locale,
          builder: (_, locale, _) => MaterialApp(
            locale: locale,
            supportedLocales: AppLanguage.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: Column(
                children: [
                  CatalogIngredientText(verified),
                  CatalogIngredientText(renamed),
                  CatalogIngredientText(noIdentity),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Lamb'), findsNWidgets(2));
      AppLanguage.locale.value = const Locale('ms');
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('Daging Biri-biri Muda'), findsOneWidget);
      expect(find.text('House Lamb'), findsOneWidget);
      expect(find.text('Lamb'), findsOneWidget);
      expect(verified.name, 'Lamb');
      expect(verified.imageUrl, lamb.photoReference);
      AppLanguage.locale.value = const Locale('en');
      await tester.pumpAndSettle();
      expect(find.text('Lamb'), findsNWidgets(2));
    },
  );
}
