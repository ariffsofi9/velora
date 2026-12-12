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

  test('Unrelated and partial titles never match', () {
    final catalog = parse([entry()]);

    expect(catalog['rice'], isNull);
    expect(catalog['chicken fried rice'], isNull);
    expect(catalog['unknown recipe'], isNull);
  });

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
