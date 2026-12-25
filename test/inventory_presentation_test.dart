import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'item_history_test_reader.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/logic/inventory_quantity_display.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/screens/inventory/add_item/add_item_page.dart';
import 'package:velora/screens/inventory/add_item/widgets_add/add_item_text_field.dart';
import 'package:velora/screens/inventory/edit_item_page.dart';
import 'package:velora/screens/inventory/item_details_page.dart';
import 'package:velora/screens/inventory/widgets_inventory/inventory_card.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';
import 'package:velora/services/workspace_session.dart';

final _session = WorkspaceSession.fromVerified(
  const CafeWorkspace(
    cafeId: 'inventory-cafe',
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);

class _UnexpectedCreator implements WorkspaceInventoryCreator {
  int calls = 0;

  @override
  Future<WorkspaceInventoryCreateResult> createItem(
    WorkspaceInventoryCreateRequest request,
  ) async {
    calls++;
    throw StateError('An invalid form must never reach the creator.');
  }
}

Finder _inventoryThumbnailFrame() => find.ancestor(
  of: find.byType(InventoryItemPhoto),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Container &&
        widget.constraints?.biggest == const Size.square(38),
  ),
);

void main() {
  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets(
      'Inventory thumbnail renders bundled and broken photos in ${theme.brightness.name}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const prefix = 'https://velora.invalid/inventory-catalog/v1/';
        for (final (reference, expectedProvider) in [
          ('${prefix}fresh-milk', AssetImage),
          ('${prefix}carrot', AssetImage),
          ('${prefix}tomato', AssetImage),
          ('${prefix}missing-image', AssetImage),
          ('https://example.test/item.webp', NetworkImage),
          ('', null),
        ]) {
          final item = InventoryItem(
            id: 'milk',
            name: 'Fresh Milk',
            category: 'Dairy',
            quantity: 2,
            expiryDate: DateTime(2030),
            imageUrl: reference,
            createdAt: DateTime(2026),
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(2)),
                child: child!,
              ),
              home: Scaffold(
                body: InventoryCard(item: item, onTap: () {}),
              ),
            ),
          );
          final thumbnail = find.byType(InventoryItemPhoto);
          expect(tester.getSize(thumbnail), const Size(36, 36));
          final cardSurface = find.descendant(
            of: find.byType(InventoryCard),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Material && widget.shape is RoundedRectangleBorder,
            ),
          );
          final center = tester.getCenter(cardSurface).dy;
          final frame = _inventoryThumbnailFrame();
          final decoration =
              tester.widget<Container>(frame).decoration! as BoxDecoration;
          expect(tester.getSize(cardSurface), const Size(320, 232));
          expect(tester.getSize(frame), const Size.square(38));
          expect(decoration.borderRadius, BorderRadius.circular(8));
          expect((decoration.border! as Border).top.width, 1);
          expect(
            tester.widget<InventoryItemPhoto>(thumbnail).fit,
            BoxFit.contain,
          );
          expect(
            tester
                .widget<ClipRRect>(
                  find.descendant(of: frame, matching: find.byType(ClipRRect)),
                )
                .borderRadius,
            BorderRadius.circular(7),
          );
          expect(tester.getCenter(thumbnail).dy, closeTo(center, .01));
          expect(
            tester.getCenter(find.byIcon(Icons.chevron_right_rounded)).dy,
            closeTo(center, .01),
          );
          expect(
            tester
                .getCenter(
                  find.text(inventoryQuantityDisplay(item.quantity, item.unit)),
                )
                .dy,
            closeTo(center, .01),
          );
          if (expectedProvider == NetworkImage) {
            final image = tester.widget<Image>(find.byType(Image));
            expect((image.image as NetworkImage).url, reference);
          } else if (expectedProvider != null) {
            final image = tester.widget<Image>(find.byType(Image));
            expect(image.image, isA<AssetImage>());
            expect(
              (image.image as AssetImage).assetName,
              'assets/inventory_catalog/photos/${reference.substring(prefix.length)}.webp',
            );
            if (!reference.endsWith('missing-image')) {
              await tester.runAsync(
                () => precacheImage(image.image, tester.element(thumbnail)),
              );
            }
          }
          await tester.pumpAndSettle();
          if (expectedProvider != AssetImage ||
              reference.endsWith('missing-image')) {
            expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
          } else {
            final decoded = tester.renderObject<RenderImage>(
              find.byType(RawImage),
            );
            expect(decoded.image?.width, 320);
            expect(decoded.image?.height, 320);
          }
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
  testWidgets(
    'Thumbnail raster preserves the frame and fits custom image ratios',
    (tester) async {
      const boundaryKey = ValueKey('inventory-thumbnail-raster');
      const imageColor = Color(0xFF1CFD38);
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        for (final size in [
          const Size(64, 64),
          const Size(80, 40),
          const Size(40, 80),
        ]) {
          final square = size.width == size.height;
          final provider = NetworkImage(
            'https://example.test/${theme.brightness.name}-${size.width}-${size.height}.png',
          );
          final decoded = (await tester.runAsync(() async {
            final recorder = ui.PictureRecorder();
            final canvas = ui.Canvas(recorder);
            canvas.drawColor(imageColor, BlendMode.src);
            if (square) {
              canvas.drawRect(
                Rect.fromLTWH(0, 0, size.width / 4, size.height),
                Paint()..color = Colors.white,
              );
            }
            final picture = recorder.endRecording();
            try {
              return await picture.toImage(
                size.width.toInt(),
                size.height.toInt(),
              );
            } finally {
              picture.dispose();
            }
          }))!;
          final cache = PaintingBinding.instance.imageCache;
          cache.putIfAbsent(
            provider,
            () => OneFrameImageStreamCompleter(
              Future.value(ImageInfo(image: decoded)),
            ),
          );
          addTearDown(() => cache.evict(provider));
          final item = InventoryItem(
            id: 'custom-photo',
            name: 'Custom photo',
            category: 'Other',
            quantity: 3,
            expiryDate: DateTime(2030),
            imageUrl: provider.url,
            createdAt: DateTime(2026),
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: RepaintBoundary(
                  key: boundaryKey,
                  child: InventoryCard(item: item, onTap: () {}),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final rendered = tester.renderObject<RenderImage>(
            find.byType(RawImage),
          );
          expect(rendered.image?.width, size.width);
          expect(rendered.image?.height, size.height);
          expect(rendered.fit, BoxFit.contain);
          final frame = _inventoryThumbnailFrame();
          final decoration =
              tester.widget<Container>(frame).decoration! as BoxDecoration;
          final border = (decoration.border! as Border).top.color;
          final colors = theme.colorScheme;
          final dark = theme.brightness == Brightness.dark;
          final card = dark ? colors.surfaceContainerLow : colors.surface;
          expect(border.toARGB32(), dark ? 0xFF2E4345 : 0xFFE5E7EB);
          final boundary = find.byKey(boundaryKey);
          final paint = tester.renderObject<RenderRepaintBoundary>(boundary);
          final origin = tester.getTopLeft(frame) - tester.getTopLeft(boundary);
          await tester.runAsync(() async {
            final image = await paint.toImage(pixelRatio: 2);
            try {
              final bytes = (await image.toByteData())!;
              int pixel(double x, double y) {
                final point = origin + Offset(x, y);
                final index =
                    ((point.dy * 2).floor() * image.width +
                        (point.dx * 2).floor()) *
                    4;
                return Color.fromARGB(
                  bytes.getUint8(index + 3),
                  bytes.getUint8(index),
                  bytes.getUint8(index + 1),
                  bytes.getUint8(index + 2),
                ).toARGB32();
              }

              expect(pixel(.5, .5), card.toARGB32());
              expect(pixel(.5, 19), border.toARGB32());
              expect(pixel(19, 19), imageColor.toARGB32());
              expect(
                pixel(3, 19),
                square
                    ? Colors.white.toARGB32()
                    : size.width > size.height
                    ? imageColor.toARGB32()
                    : decoration.color!.toARGB32(),
              );
              expect(
                pixel(19, 3),
                size.width > size.height
                    ? decoration.color!.toARGB32()
                    : imageColor.toARGB32(),
              );
              if (square) {
                expect(pixel(35, 2), isNot(imageColor.toARGB32()));
              }
            } finally {
              image.dispose();
            }
          });
        }
      }
    },
  );
  testWidgets('Centered quantity stays separate from long item details', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.reset);
    final item = InventoryItem(
      id: 'flour',
      name: 'Wholegrain Stoneground Wheat Flour',
      category: 'Bakery',
      quantity: 1234567,
      unit: 'g',
      expiryDate: DateTime(2030),
      imageUrl: '',
      createdAt: DateTime(2026),
    );
    Widget frame({required bool listPresentation}) => MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: Scaffold(
        body: InventoryCard(
          item: item,
          onTap: () {},
          listPresentation: listPresentation,
        ),
      ),
    );
    await tester.pumpWidget(frame(listPresentation: false));
    expect(
      tester.widget<InventoryItemPhoto>(find.byType(InventoryItemPhoto)).fit,
      BoxFit.cover,
    );
    final card = find.byType(InventoryCard);
    final baselineSize = tester.getSize(card);
    await tester.pumpWidget(frame(listPresentation: true));
    expect(tester.getSize(card), baselineSize);
    Iterable<Rect> glyphs(Finder finder) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: finder, matching: find.byType(RichText)),
      );
      return paragraph
          .getBoxesForSelection(
            TextSelection(
              baseOffset: 0,
              extentOffset: paragraph.text.toPlainText().length,
            ),
          )
          .map(
            (box) => box.toRect().shift(paragraph.localToGlobal(Offset.zero)),
          );
    }

    final quantity = find.text('1234.567 kg');
    final trailing = [
      ...glyphs(quantity),
      tester.getRect(find.byIcon(Icons.chevron_right_rounded)),
    ];
    for (final text in [
      find.text(item.name),
      find.text(item.category),
      find.textContaining('Exp. '),
    ]) {
      for (final glyph in glyphs(text)) {
        expect(trailing.any(glyph.overlaps), isFalse);
      }
    }
    expect(tester.takeException(), isNull);
  });
  final item = InventoryItem(
    id: 'test-item',
    name: 'Fresh milk for coffee',
    category: 'Dairy',
    quantity: 2,
    expiryDate: DateTime.now().add(const Duration(days: 2)),
    imageUrl: '',
    createdAt: DateTime.now(),
  );
  final screens = <String, Widget Function()>{
    'Inventory row': () => Scaffold(
      body: SingleChildScrollView(
        child: InventoryCard(item: item, onTap: () {}),
      ),
    ),
    'Add Item': () => AddItemPage(workspaceSession: _session),
    'Edit Item': () => EditItemPage(item: item, workspaceSession: _session),
    'Item Details': () => ItemDetailsPage(
      item: item,
      workspaceSession: _session,
      movementReader: EmptyHistoryMovementReader(),
      activityReader: EmptyHistoryActivityReader(),
    ),
  };

  testWidgets('Inventory row opens its existing details action', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: InventoryCard(item: item, onTap: () => opened = true),
        ),
      ),
    );

    await tester.tap(find.text(item.name));

    expect(opened, isTrue);
    expect(find.text('Low Stock'), findsOneWidget);
  });

  testWidgets('Add Item keeps required-field validation before saving', (
    tester,
  ) async {
    final creator = _UnexpectedCreator();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AddItemPage(workspaceSession: _session, creator: creator),
      ),
    );

    await tester.ensureVisible(find.text('Save Item'));
    await tester.tap(find.text('Save Item'));
    await tester.pump();

    expect(
      find.text('Please fill item name, quantity and expiry date'),
      findsOneWidget,
    );
    expect(creator.calls, 0);
  });

  testWidgets('Add Item presents the supported inventory fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AddItemPage(workspaceSession: _session),
      ),
    );

    expect(find.text('Item name *'), findsOneWidget);
    expect(find.text('Category *'), findsOneWidget);
    expect(find.text('Quantity *'), findsOneWidget);
    expect(find.text('Expiry date *'), findsOneWidget);
    expect(find.text('Optional'), findsNothing);
    expect(find.text('No photo'), findsOneWidget);
    final placeholder = find.byIcon(Icons.set_meal_outlined);
    expect(placeholder, findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Stored on'), findsOneWidget);
    expect(find.text('Low stock threshold'), findsNothing);
    expect(find.text('Purchase Price (RM)'), findsNothing);
  });

  testWidgets('Item Details exposes trusted stock and edit actions only', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ItemDetailsPage(item: item),
      ),
    );

    expect(find.text('Edit Item'), findsOneWidget);
    for (final heading in ['Storage & Expiry', 'Item History']) {
      final style = tester.widget<Text>(find.text(heading)).style!;
      expect(style.fontSize, 13);
      expect(style.fontWeight, FontWeight.w600);
    }
    expect(find.text('Stock In'), findsOneWidget);
    expect(find.text('Stock Out'), findsOneWidget);
    expect(find.text('Mark as Used'), findsNothing);
    expect(find.text('Delete Item'), findsNothing);
  });

  for (final width in [320.0, 393.0, 768.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'Add Item keeps save reachable at $width and ${scale}x with keyboard',
        (tester) async {
          tester.view.physicalSize = Size(width, width == 320 ? 568 : 852);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          final creator = _UnexpectedCreator();
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: AddItemPage(workspaceSession: _session, creator: creator),
            ),
          );
          await tester.enterText(find.byType(TextField).first, 'Fresh milk');
          tester.view.viewInsets = const FakeViewPadding(bottom: 220);
          await tester.pumpAndSettle();
          final save = find.widgetWithText(FilledButton, 'Save Item');
          await Scrollable.ensureVisible(tester.element(save), alignment: .5);
          await tester.pumpAndSettle();
          expect(save.hitTestable(), findsOneWidget);
          expect(tester.getSize(save).height, greaterThanOrEqualTo(48));
          await tester.tap(save);
          await tester.pump();
          expect(
            find.text('Please fill item name, quantity and expiry date'),
            findsOneWidget,
          );
          expect(creator.calls, 0);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final entry in screens.entries) {
    for (final width in [320.0, 393.0, 768.0, 1280.0]) {
      testWidgets('${entry.key} fits $width at doubled text', (tester) async {
        tester.view.physicalSize = Size(width, width == 320 ? 568 : 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: entry.value(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'Capture canonical Add and Edit forms with local fixtures',
    (tester) async {
      await tester.runAsync(() async {
        final fonts = '${Platform.environment['WINDIR']}/Fonts';
        const sdk = String.fromEnvironment('FLUTTER_SDK');
        for (final (family, path) in [
          ('Roboto', '$fonts/segoeui.ttf'),
          (
            'MaterialIcons',
            '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          ),
        ]) {
          final loader = FontLoader(family)
            ..addFont(File(path).readAsBytes().then(ByteData.sublistView));
          await loader.load();
        }
      });
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final milk = InventoryItem(
        id: 'fixture-milk',
        name: 'Fresh Milk',
        category: 'Dairy',
        quantity: 12,
        unit: 'L',
        expiryDate: DateTime(2026, 12, 15),
        imageUrl: 'https://velora.invalid/inventory-catalog/v1/fresh-milk',
        createdAt: DateTime(2026, 12, 8),
      );
      final pages = <String, Widget>{
        'add': AddItemPage(workspaceSession: _session),
        'edit': EditItemPage(item: milk, workspaceSession: _session),
      };
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        for (final size in [const Size(393, 1000), const Size(768, 1024)]) {
          tester.view.physicalSize = size;
          for (final entry in pages.entries) {
            final key = GlobalKey();
            await tester.pumpWidget(
              RepaintBoundary(
                key: key,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: theme.copyWith(
                    textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
                  ),
                  home: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => entry.value),
                      ),
                      child: const Text('Open fixture'),
                    ),
                  ),
                ),
              ),
            );
            await tester.tap(find.text('Open fixture'));
            await tester.pumpAndSettle();
            if (entry.key == 'edit') {
              final context = tester.element(find.byType(EditItemPage));
              await tester.runAsync(
                () => precacheImage(
                  const AssetImage(
                    'assets/inventory_catalog/photos/fresh-milk.webp',
                  ),
                  context,
                ),
              );
              await tester.pumpAndSettle();
            }
            expect(tester.takeException(), isNull);
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final image = await boundary.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final output = Directory('.dart_tool/batch-04b-captures');
              await output.create(recursive: true);
              await File(
                '${output.path}/${entry.key}-${theme.brightness.name}-${size.width.toInt()}.png',
              ).writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        }
      }
    },
    skip: !const bool.fromEnvironment('BATCH_04B_SCREENSHOT'),
  );
}
