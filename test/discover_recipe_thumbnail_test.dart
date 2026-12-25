import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const asset = 'assets/recipe_catalog/photos/fried_rice.jpg';

  Map<String, dynamic> entry({
    String path = asset,
    List<String> titles = const ['Fried Rice', 'Nasi Goreng'],
  }) => {
    'asset': path,
    'titles': titles,
    'source': 'Synthetic test source',
    'license': 'Synthetic test license',
    'credit': 'Test fixture',
  };

  Map<String, String> parse(List entries) => DiscoverRecipePhotoCatalog.parse(
    jsonEncode({'schemaVersion': 1, 'recipes': entries}),
  );

  test('Exact bilingual aliases resolve', () {
    final catalog = parse([entry()]);

    expect(catalog['fried rice'], asset);
    expect(catalog['nasi goreng'], asset);
    expect(
      catalog[DiscoverRecipePhotoCatalog.normalize(' FRIED  Rice ')],
      asset,
    );
  });

  test('Char Kuey Teow photo requires a consistent noodle identity', () async {
    const title = 'Char Kuey Teow';
    final verified = DiscoverRecipePhotoCatalog.titleWithVerifiedIngredients;
    expect(
      await DiscoverRecipePhotoCatalog.resolve(
        verified(title, ['Kuetiau', 'Light soy sauce', 'Chives']),
      ),
      'assets/recipe_catalog/photos/char_kway_teow.webp',
    );
    for (final ingredients in [
      <String>[],
      ['Yellow Noodles'],
      ['Kuetiau', 'Mee Kuning'],
    ]) {
      expect(
        await DiscoverRecipePhotoCatalog.resolve(verified(title, ingredients)),
        isNull,
      );
    }
    expect(
      await DiscoverRecipePhotoCatalog.resolve(
        verified('Char Koay Teow', ['flat rice noodle']),
      ),
      'assets/recipe_catalog/photos/char_kway_teow.webp',
    );
    expect(await DiscoverRecipePhotoCatalog.resolve('Banana Pancake'), isNull);
    expect(
      await DiscoverRecipePhotoCatalog.resolve('Tomato Cucumber Salad'),
      isNull,
    );
  });

  test(
    'Mee Goreng aliases use the existing yellow-noodle reference photo',
    () async {
      const photo = 'assets/recipe_catalog/photos/mee_goreng.webp';
      final verified = DiscoverRecipePhotoCatalog.titleWithVerifiedIngredients;
      for (final title in [
        'Mee Goreng',
        'Mi Goreng',
        'Mee Goreng Ayam',
        'Mi Goreng Ayam',
        '  "Chicken Fried Noodles!"  ',
      ]) {
        expect(
          await DiscoverRecipePhotoCatalog.resolve(
            verified(title, ['Mi Kuning', 'Chicken', 'Dark soy sauce']),
          ),
          photo,
        );
      }
      expect(
        await DiscoverRecipePhotoCatalog.resolve(
          verified('Mee Goreng Ayam', const []),
        ),
        photo,
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve(
          verified('Chicken Fried Noodles', ['Flat Rice Noodles']),
        ),
        isNull,
      );
      expect(await DiscoverRecipePhotoCatalog.resolve('Fried noodles'), isNull);
      expect(
        await DiscoverRecipePhotoCatalog.resolve('Chicken Chow Mein'),
        isNull,
      );
    },
  );

  test('AI Batch 07C exact bilingual photo aliases', () async {
    const expected = {
      'Burger Daging': 'beef_burger',
      'Burger Ayam': 'chicken_burger',
      'Latte Ais': 'iced_latte',
      'Smoothie Mangga': 'mango_smoothie',
      'Spageti Carbonara': 'spaghetti_carbonara',
    };

    for (final entry in expected.entries) {
      final asset = 'assets/recipe_catalog/photos/${entry.value}.webp';

      expect(
        await DiscoverRecipePhotoCatalog.resolve(entry.key),
        asset,
        reason: entry.key,
      );

      expect(
        await DiscoverRecipePhotoCatalog.resolve(
          '  ${entry.key.toUpperCase()}!  ',
        ),
        asset,
      );

      expect(
        await DiscoverRecipePhotoCatalog.matchMenuPhoto(entry.key, const []),
        entry.value,
      );
    }

    for (final title in [
      'Burger',
      'Burger Ikan',
      'Latte Ais Pisang',
      'Smoothie Mangga Strawberi',
      'Spageti Carbonara Udang',
    ]) {
      expect(
        await DiscoverRecipePhotoCatalog.resolve(title),
        isNull,
        reason: title,
      );
    }
  });

  test('Unrelated and partial titles never match', () {
    final catalog = parse([entry()]);

    expect(catalog['rice'], isNull);
    expect(catalog['chicken fried rice'], isNull);
    expect(catalog['unknown recipe'], isNull);
  });

  test(
    'Catalog identifiers, punctuation and verified aliases resolve',
    () async {
      expect(
        await DiscoverRecipePhotoCatalog.resolve('chicken-fried-rice'),
        'assets/recipe_catalog/photos/chicken_fried_rice.webp',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('Fish & Chips!'),
        'assets/recipe_catalog/photos/fish_and_chips.webp',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('Mac & Cheese'),
        'assets/recipe_catalog/photos/macaroni_and_cheese.webp',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('Prawn Mac & Cheese!'),
        isNull,
      );
    },
  );

  test(
    'Quoted exact aliases resolve and uncataloged dishes stay unmatched',
    () async {
      expect(
        await DiscoverRecipePhotoCatalog.resolve(' “TELUR   DADAR!” '),
        'assets/recipe_catalog/photos/omelette.jpg',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('"Roti Pisang".'),
        'assets/recipe_catalog/photos/banana_bread.jpg',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve("'Nasi Lemak'"),
        'assets/recipe_catalog/photos/nasi_lemak.webp',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('‘Matcha Latte’.'),
        'assets/recipe_catalog/photos/matcha_latte.webp',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('‘Chicken Teriyaki’'),
        isNull,
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('Cucumber Tomato Salad'),
        'assets/recipe_catalog/photos/cucumber_tomato_salad.webp',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('Onion Tomato Soup'),
        isNull,
      );
    },
  );

  test('Remote and unsafe paths are rejected', () {
    expect(parse([entry(path: 'https://example.com/photo.jpg')]), isEmpty);

    expect(
      parse([entry(path: 'assets/recipe_catalog/photos/../photo.jpg')]),
      isEmpty,
    );
  });

  test('Missing attribution is rejected', () {
    final invalid = entry()..remove('license');
    expect(parse([invalid]), isEmpty);
  });

  test('Ambiguous titles fall back instead of guessing', () {
    final catalog = parse([
      entry(),
      entry(path: 'assets/recipe_catalog/photos/other.jpg'),
    ]);

    expect(catalog['fried rice'], isNull);
    expect(catalog['nasi goreng'], isNull);
  });

  test(
    'Verified bilingual photo resolves and decodes from the offline bundle',
    () async {
      final path = await DiscoverRecipePhotoCatalog.resolve('Banana Bread');
      expect(path, 'assets/recipe_catalog/photos/banana_bread.jpg');
      expect(await DiscoverRecipePhotoCatalog.resolve('Roti Pisang'), path);
      final data = await rootBundle.load(path!);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 1024);
      expect(frame.image.height, 681);
      frame.image.dispose();
      codec.dispose();
    },
  );

  test(
    'Every bundled recipe photo has a unique asset and exact titles',
    () async {
      final raw = await rootBundle.loadString(
        'assets/recipe_catalog/recipes.json',
      );
      final manifest = jsonDecode(raw) as Map<String, dynamic>;
      final recipes = (manifest['recipes'] as List)
          .cast<Map<String, dynamic>>();
      final assets = <String>{};
      final titles = <String>{};

      for (final recipe in recipes) {
        final path = recipe['asset'] as String;
        expect(assets.add(path), isTrue, reason: path);
        for (final title in (recipe['titles'] as List).cast<String>()) {
          expect(
            titles.add(DiscoverRecipePhotoCatalog.normalize(title)),
            isTrue,
            reason: title,
          );
          expect(await DiscoverRecipePhotoCatalog.resolve(title), path);
        }

        final data = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      }

      expect(assets.length, greaterThan(1));
      expect(
        await DiscoverRecipePhotoCatalog.resolve('  NASI   GORENG  '),
        'assets/recipe_catalog/photos/nasi_goreng.webp',
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('Spicy Nasi Goreng'),
        isNull,
      );
      expect(
        await DiscoverRecipePhotoCatalog.resolve('Malaysian Chicken Chop'),
        isNull,
      );
    },
  );

  for (final brightness in Brightness.values) {
    for (final ms in [false, true]) {
      testWidgets('72dp fallback: $brightness Malay=$ms', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: Center(
                child: DiscoverRecipeThumbnail(
                  title: 'Unmatched synthetic recipe',
                  ms: ms,
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(
          tester.getSize(find.byType(DiscoverRecipeThumbnail)),
          const Size(72, 72),
        );

        expect(find.byIcon(Icons.restaurant_menu_outlined), findsOneWidget);

        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final width in [320.0, 359.0, 360.0, 393.0, 768.0]) {
    testWidgets('Thumbnail adapts to viewport $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 852);

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: DiscoverRecipeThumbnail(
                title: '__responsive_test_missing_recipe__',
                ms: false,
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final expected = width < 360 ? 56.0 : 72.0;

      expect(
        tester.getSize(find.byType(DiscoverRecipeThumbnail)),
        Size(expected, expected),
      );

      expect(tester.takeException(), isNull);
    });
  }
}
