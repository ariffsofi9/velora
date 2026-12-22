import 'item_history_test_reader.dart';
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/repositories/workspace_inventory_movement_repository.dart';
import 'package:velora/screens/inventory/stock/stock_history_page.dart';
import 'package:velora/screens/inventory/utils_inventory/inventory_sort_helper.dart';
import 'package:velora/screens/inventory/add_item/widgets_add/add_item_text_field.dart'
    show InventoryItemPhoto;
import 'package:velora/screens/inventory/widgets_inventory/inventory_card.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';
import 'package:velora/services/workspace_inventory_update_service.dart';
import 'package:velora/services/workspace_inventory_stock_service.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/inventory/inventory_page.dart';
import 'package:velora/screens/inventory/add_item/add_item_page.dart';
import 'package:velora/screens/inventory/edit_item_page.dart';
import 'package:velora/screens/inventory/item_details_page.dart';
import 'package:velora/screens/inventory/stock/stock_adjustment_page.dart';
import 'package:velora/services/workspace_session.dart';

class _InventorySource implements WorkspaceInventoryDataSource {
  final Stream<List<WorkspaceInventoryDocument>> stream;
  String? watchedPath;
  int watches = 0;

  _InventorySource(this.stream);

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) =>
      throw UnimplementedError();

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) {
    watches++;
    watchedPath = path;
    return stream;
  }
}

class _RetryInventorySource implements WorkspaceInventoryDataSource {
  int watchCount = 0;

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) =>
      throw UnimplementedError();

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) {
    watchCount++;
    if (watchCount == 1) return Stream.error(StateError('unavailable'));
    return Stream.value([_milk()]);
  }
}

final _session = WorkspaceSession.fromVerified(
  const CafeWorkspace(
    cafeId: 'verified-cafe',
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);

WorkspaceInventoryDocument _milk() => WorkspaceInventoryDocument(
  id: 'milk-a',
  data: {
    'name': 'Fresh Milk',
    'category': 'Dairy',
    'quantity': 4,
    'unit': 'L',
    'expiryDate': DateTime.now().add(const Duration(days: 3)),
    'imageUrl': '',
    'createdAt': DateTime.now(),
  },
);

WorkspaceInventoryDocument _item(String id, int quantity) =>
    WorkspaceInventoryDocument(
      id: id,
      data: {
        'name': id,
        'category': 'General',
        'quantity': quantity,
        'unit': 'pcs',
        'expiryDate': DateTime.now().add(const Duration(days: 30)),
        'imageUrl': '',
        'createdAt': DateTime.now(),
      },
    );

Widget _app(WorkspaceInventoryDataSource source, {double textScale = 1}) =>
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: InventoryPage(
        workspaceSession: _session,
        movementReader: EmptyHistoryMovementReader(),
        activityReader: EmptyHistoryActivityReader(),
        repository: WorkspaceInventoryRepository(
          session: _session,
          dataSource: source,
        ),
      ),
    );

void main() {
  for (final width in [320.0, 360.0, 393.0, 430.0]) {
    testWidgets('Inventory count and compact search at $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final events = StreamController<List<WorkspaceInventoryDocument>>();
      addTearDown(() {
        unawaited(events.close());
      });
      final source = _InventorySource(events.stream);
      final ms = width == 320 || width == 393;
      final app = _app(source, textScale: ms ? 2 : 1) as MaterialApp;
      await tester.pumpWidget(
        MaterialApp(
          theme: ms ? AppTheme.dark : AppTheme.light,
          locale: Locale(ms ? 'ms' : 'en'),
          supportedLocales: const [Locale('en'), Locale('ms')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: app.builder,
          home: app.home,
        ),
      );
      events.add([_milk()]);
      await tester.pumpAndSettle();
      final count = find.byKey(const ValueKey('inventory-title-count'));
      final input = find.byType(TextField);
      final searchSurface = find.byKey(
        const ValueKey('inventory-search-surface'),
      );
      expect(
        find.descendant(of: find.byType(AppBar), matching: count),
        findsOneWidget,
      );
      expect(tester.widget<Text>(count).data, '1 item');
      expect(
        tester.getCenter(count).dx,
        greaterThan(
          tester.getCenter(find.text(ms ? 'Inventori' : 'Inventory')).dx,
        ),
      );
      expect(tester.getSize(searchSurface).height, 38);
      expect(
        tester.widget<DecoratedBox>(searchSurface).decoration,
        isA<BoxDecoration>().having(
          (decoration) => decoration.color,
          'fill',
          ms ? const Color(0xFF303032) : const Color(0xFFEBEBED),
        ),
      );
      expect(find.byTooltip('Filter inventory'), findsNothing);
      final filterLabel = find.text(ms ? 'Penapis' : 'Filters');
      final sortLabel = find.text(ms ? 'Susun mengikut' : 'Sort by');
      final filterTarget = find.ancestor(
        of: filterLabel,
        matching: find.byType(InkWell),
      );
      final filterSurface = find.ancestor(
        of: filterLabel,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container && widget.constraints?.minHeight == 32,
        ),
      );
      final material = find.ancestor(
        of: find.byType(InventoryItemPhoto),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Material && widget.shape is RoundedRectangleBorder,
        ),
      );
      final sortSurface = find.ancestor(
        of: sortLabel,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container && widget.constraints?.minHeight == 32,
        ),
      );
      final filtersBottom = [
        tester.getBottomLeft(filterSurface).dy,
        tester.getBottomLeft(sortSurface).dy,
      ].reduce((a, b) => a > b ? a : b);
      final visibleGap = tester.getTopLeft(material).dy - filtersBottom;
      expect(visibleGap, inInclusiveRange(9.99, 12.01));
      final listWidth = switch (width) {
        320 => 292.0,
        360 => 332.0,
        393 => 361.0,
        _ => 398.0,
      };
      expect(tester.getSize(material).width, listWidth);
      expect(tester.getSize(input), Size(listWidth, 48));
      expect(
        tester.getSize(find.byType(InventoryItemPhoto)),
        const Size.square(36),
      );
      expect(
        tester.getTopLeft(input).dy -
            tester.getBottomLeft(find.byType(AppBar)).dy,
        24,
      );
      expect(
        tester.getTopRight(count).dx,
        closeTo(tester.getTopRight(input).dx, 1),
      );
      expect(tester.getSize(filterTarget).height, greaterThanOrEqualTo(48));
      final idleDecoration =
          tester.widget<Container>(filterSurface).decoration as BoxDecoration;

      final filterInk = tester.widget<InkWell>(filterTarget);

      expect(filterInk.splashFactory, NoSplash.splashFactory);
      expect(filterInk.highlightColor, Colors.transparent);
      expect(filterInk.splashColor, Colors.transparent);
      expect(filterInk.onHighlightChanged, isNotNull);

      final gesture = await tester.startGesture(
        tester.getCenter(filterSurface),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final pressedDecoration =
          tester.widget<Container>(filterSurface).decoration as BoxDecoration;

      expect(pressedDecoration.color, isNot(idleDecoration.color));
      expect(pressedDecoration.border, idleDecoration.border);
      expect(pressedDecoration.borderRadius, BorderRadius.circular(8));
      expect(tester.getSize(filterTarget).height, greaterThanOrEqualTo(48));

      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(
        (tester.widget<Container>(filterSurface).decoration as BoxDecoration)
            .color,
        idleDecoration.color,
      );
      expect(
        tester.getTopLeft(filterSurface).dy -
            tester.getBottomLeft(searchSurface).dy,
        closeTo(11, .01),
      );
      if (!ms) {
        expect(tester.getSize(filterSurface).height, 32);
        expect(
          tester.getCenter(filterLabel).dy,
          tester.getCenter(sortLabel).dy,
        );
      }
      events.add([_milk(), _item('Green Apple', 5)]);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(count).data, ms ? '2 item' : '2 items');
      await tester.enterText(input, 'milk');
      await tester.pumpAndSettle();
      final decorator = tester.widget<InputDecorator>(
        find.descendant(of: input, matching: find.byType(InputDecorator)),
      );
      expect(decorator.isFocused, isTrue);
      expect(
        (decorator.decoration.focusedBorder! as OutlineInputBorder)
            .borderSide
            .color,
        Colors.transparent,
      );
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isTrue);
      expect(
        editable.cursorColor,
        Theme.of(tester.element(input)).colorScheme.primary,
      );
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'milk',
          selection: TextSelection(baseOffset: 1, extentOffset: 3),
        ),
      );
      await tester.pump();
      expect(
        editable.controller.selection,
        const TextSelection(baseOffset: 1, extentOffset: 3),
      );
      expect(tester.getSize(input), Size(listWidth, 48));
      expect(tester.getSize(searchSurface).height, 38);
      expect(find.text('Green Apple'), findsNothing);
      expect(
        tester.widget<Text>(count).data,
        ms ? '1 daripada 2 item' : '1 of 2 items',
      );
      expect(
        tester.widget<Text>(count).semanticsLabel,
        ms ? '1 daripada 2 item ditunjukkan' : '1 of 2 items shown',
      );
      expect(source.watches, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('empty verified cafe shows the normal empty state', (
    tester,
  ) async {
    final source = _InventorySource(Stream.value(const []));

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();

    expect(source.watchedPath, 'cafes/verified-cafe/inventory');
    expect(find.text('Your inventory is empty'), findsOneWidget);
    expect(find.text('Something went wrong.'), findsNothing);
  });

  testWidgets('populated cafe renders scoped inventory and keeps filtering', (
    tester,
  ) async {
    final source = _InventorySource(Stream.value([_milk()]));

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();

    expect(source.watchedPath, 'cafes/verified-cafe/inventory');
    expect(find.text('Fresh Milk'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'coffee');
    await tester.pump();
    expect(find.text('No matching items found.'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await tester.pump();
    expect(find.text('Fresh Milk'), findsOneWidget);
  });

  testWidgets('loading state is distinct from empty and error states', (
    tester,
  ) async {
    final controller = StreamController<List<WorkspaceInventoryDocument>>();
    addTearDown(controller.close);

    await tester.pumpWidget(_app(_InventorySource(controller.stream)));
    await tester.pump();

    expect(find.byKey(const ValueKey('inventory-loading')), findsOneWidget);
    expect(find.text('Your inventory is empty'), findsNothing);
    expect(find.byKey(const ValueKey('inventory-read-error')), findsNothing);
  });

  testWidgets('category and sort controls expose current inventory options', (
    tester,
  ) async {
    final source = _InventorySource(Stream.value([_milk()]));

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('inventory-sort-order')), findsNothing);
    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    for (final label in [
      'All Items',
      'Low Stock',
      'Near Expiry',
      'Out of Stock',
      'Expired',
    ]) {
      expect(find.widgetWithText(MenuItemButton, label), findsOneWidget);
    }
    await tester.tap(find.widgetWithText(MenuItemButton, 'All Items'));
    await tester.pumpAndSettle();
    await _openFilters(tester);

    expect(
      find.byKey(const ValueKey('inventory-category-filter')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('inventory-sort-order')), findsOneWidget);
    expect(find.text('All Categories'), findsOneWidget);
    expect(find.text('Expiry Soonest'), findsOneWidget);
  });

  for (final language in ['en', 'ms']) {
    testWidgets(
      'Inventory edge indicator follows scrolling and fades out ($language)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(language == 'en' ? 1280 : 393, 800);
        addTearDown(tester.view.reset);
        final items = StreamController<List<WorkspaceInventoryDocument>>();
        addTearDown(items.close);
        final app = _app(_InventorySource(items.stream)) as MaterialApp;
        await tester.pumpWidget(
          MaterialApp(
            theme: language == 'en' ? AppTheme.light : AppTheme.dark,
            locale: Locale(language),
            supportedLocales: const [Locale('en'), Locale('ms')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: app.builder,
            home: app.home,
          ),
        );
        items.add([
          for (var index = 0; index < 24; index++)
            _item('Ingredient $index', index + 1),
        ]);
        await tester.pumpAndSettle();
        final indicator = find.byType(RawScrollbar);
        final bar = tester.widget<RawScrollbar>(indicator);
        expect(bar.thickness, 2);
        expect(bar.interactive, isFalse);
        expect(bar.scrollbarOrientation, ScrollbarOrientation.right);
        expect(
          tester.getRect(indicator).right,
          tester.getRect(find.byType(Scaffold)).right,
        );
        expect(
          tester.getRect(find.byType(CustomScrollView)).width,
          language == 'en' ? 840 : 393,
        );
        final painter = tester
            .widgetList<CustomPaint>(
              find.descendant(
                of: indicator,
                matching: find.byType(CustomPaint),
              ),
            )
            .map((paint) => paint.foregroundPainter)
            .whereType<ScrollbarPainter>()
            .single;
        final scrollable = find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        );
        final position = tester.state<ScrollableState>(scrollable).position;
        expect(painter.fadeoutOpacityAnimation.value, 0);
        position.jumpTo(position.maxScrollExtent / 4);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        final firstOffset = painter.getThumbScrollOffset();
        expect(painter.fadeoutOpacityAnimation.value, greaterThan(0));
        position.jumpTo(position.maxScrollExtent / 2);
        await tester.pump(const Duration(milliseconds: 120));
        expect(painter.getThumbScrollOffset(), greaterThan(firstOffset));
        final size = tester.getSize(indicator);
        final paintedEdges = await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          painter.paint(ui.Canvas(recorder), size);
          final picture = recorder.endRecording();
          final width = size.width.round();
          final height = size.height.round();
          final image = await picture.toImage(width, height);
          try {
            final pixels = (await image.toByteData())!;
            bool paintedAt(int x) => Iterable<int>.generate(
              height,
            ).any((y) => pixels.getUint8(4 * (y * width + x) + 3) != 0);
            return (left: paintedAt(0), right: paintedAt(width - 1));
          } finally {
            image.dispose();
            picture.dispose();
          }
        });
        expect(paintedEdges, (left: false, right: true));
        expect(painter.hitTest(Offset(size.width - 1, 100)), isFalse);
        await tester.pumpAndSettle(const Duration(seconds: 1));
        expect(painter.fadeoutOpacityAnimation.value, 0);
        items.add([_milk()]);
        await tester.pumpAndSettle();
        expect(position.maxScrollExtent, 0);
        expect(painter.fadeoutOpacityAnimation.value, 0);
      },
    );
  }
  testWidgets('inventory controls fit a 320px screen at doubled text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _app(_InventorySource(Stream.value([_milk()])), textScale: 2),
    );
    await tester.pumpAndSettle();

    await _openFilters(tester);
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('inventory-category-filter')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('inventory-sort-order')), findsOneWidget);
  });

  testWidgets('filter drafts discard on close and reset when applied', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_InventorySource(Stream.value([_milk(), _item('Other', 10)]))),
    );
    await tester.pumpAndSettle();
    await _select(tester, 'inventory-category-filter', 'Dairy');
    expect(find.text('Other'), findsNothing);

    final reset = find.text('Reset category and sort');
    await _openFilters(tester);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await _closeFilters(tester);
    expect(find.text('Other'), findsNothing);

    await _openFilters(tester);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);
  });

  testWidgets('malformed scoped inventory fails with a generic safe message', (
    tester,
  ) async {
    final malformed = WorkspaceInventoryDocument(
      id: 'bad-item',
      data: {
        'name': 'Bad item',
        'category': 'General',
        'quantity': 'unknown',
        'unit': 'pcs',
        'expiryDate': DateTime.now(),
        'createdAt': DateTime.now(),
      },
    );
    final source = _InventorySource(Stream.value([malformed]));

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();

    expect(find.text('Inventory could not be loaded.'), findsOneWidget);
    expect(find.textContaining('unknown'), findsNothing);
    expect(find.textContaining('Invalid inventory'), findsNothing);
  });

  testWidgets('Low Stock filter uses shared below equal and above boundary', (
    tester,
  ) async {
    final source = _InventorySource(
      Stream.value([_item('below', 4), _item('equal', 5), _item('above', 6)]),
    );

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();
    await _selectStatus(tester, 'Low Stock');
    await tester.pump();

    expect(find.text('below'), findsOneWidget);
    expect(find.text('equal'), findsOneWidget);
    expect(find.text('above'), findsNothing);
  });

  testWidgets('repository errors preserve the inventory error state', (
    tester,
  ) async {
    final source = _InventorySource(
      Stream.error(StateError('permission denied')),
    );

    await tester.pumpWidget(_app(source));
    await tester.pump();

    expect(find.text('Inventory could not be loaded.'), findsOneWidget);
    expect(find.text('Your inventory is empty'), findsNothing);
  });

  testWidgets('Retry creates a fresh scoped subscription and can recover', (
    tester,
  ) async {
    final source = _RetryInventorySource();

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();
    expect(find.text('Inventory could not be loaded.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(source.watchCount, 2);
    expect(find.text('Fresh Milk'), findsOneWidget);
    expect(find.text('Inventory could not be loaded.'), findsNothing);
  });

  testWidgets(
    'default Add Edit Stock and Archive are contained while details remain readable',
    (tester) async {
      final source = _InventorySource(Stream.value([_milk()]));
      await tester.pumpWidget(_app(source));
      await tester.pumpAndSettle();
      expect(find.text('4 L'), findsOneWidget);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.byType(AddItemPage), findsNothing);
      expect(find.text(_unavailable), findsOneWidget);
      await tester.tap(find.text('Fresh Milk'));
      await tester.pumpAndSettle();
      final details = tester.widget<ItemDetailsPage>(
        find.byType(ItemDetailsPage),
      );
      expect(details.workspaceSession, same(_session));
      expect(details.repository!.session, same(_session));
      expect(find.text('4 L'), findsOneWidget);
      expect(find.byKey(const ValueKey('item-details-overflow')), findsNothing);
      for (final label in ['Stock In', 'Stock Out', 'Edit Item']) {
        tester
            .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
            .clearSnackBars();

        await tester.pumpAndSettle();

        final scrollable = find.descendant(
          of: find.byType(ItemDetailsPage),
          matching: find.byType(Scrollable),
        );

        expect(scrollable, findsOneWidget);

        final position = tester.state<ScrollableState>(scrollable).position;

        position.jumpTo(position.minScrollExtent);
        await tester.pumpAndSettle();

        final action = find.text(label);

        if (action.evaluate().isEmpty) {
          await tester.scrollUntilVisible(action, 180, scrollable: scrollable);
        }

        expect(
          action,
          findsOneWidget,
          reason: 'Missing inventory action: $label',
        );

        await tester.ensureVisible(action);
        await tester.pumpAndSettle();

        expect(
          action.hitTestable(),
          findsOneWidget,
          reason: 'Inventory action is not tappable: $label',
        );

        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(find.byType(ItemDetailsPage), findsOneWidget);
        expect(find.byType(StockInPage), findsNothing);
        expect(find.byType(StockOutPage), findsNothing);
        expect(find.byType(EditItemPage), findsNothing);
        expect(find.text('Remove item?'), findsNothing);
        expect(find.text(_unavailable), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );

  for (final role in CafeRole.values) {
    testWidgets('${role.name} reads only the verified cafe', (tester) async {
      final session = _newSession(role: role);
      final source = _InventorySource(Stream.value([_milk()]));
      final repository = WorkspaceInventoryRepository(
        session: session,
        dataSource: source,
      );
      await tester.pumpWidget(_journey(session, repository));
      await tester.pumpAndSettle();
      expect(source.watchedPath, 'cafes/verified-cafe/inventory');
      expect(find.text('Fresh Milk'), findsOneWidget);
    });
  }

  testWidgets('empty-state Add also remains contained', (tester) async {
    await tester.pumpWidget(_app(_InventorySource(Stream.value(const []))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add Item'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Item'));
    await tester.pumpAndSettle();
    expect(find.byType(AddItemPage), findsNothing);
    expect(find.text(_unavailable), findsOneWidget);
  });

  testWidgets('pending old read cannot appear after replacement', (
    tester,
  ) async {
    final oldEvents = StreamController<List<WorkspaceInventoryDocument>>();
    final newEvents = StreamController<List<WorkspaceInventoryDocument>>();
    final oldSession = _newSession();
    final newSession = _newSession(cafe: 'other-cafe');
    final oldRepo = WorkspaceInventoryRepository(
      session: oldSession,
      dataSource: _InventorySource(oldEvents.stream),
    );
    final newRepo = WorkspaceInventoryRepository(
      session: newSession,
      dataSource: _InventorySource(newEvents.stream),
    );
    await tester.pumpWidget(_journey(oldSession, oldRepo));
    await tester.pumpWidget(_journey(newSession, newRepo));
    oldEvents.add([_milk()]);
    await tester.pump();
    expect(find.text('Fresh Milk'), findsNothing);
    expect(find.byKey(const ValueKey('inventory-loading')), findsOneWidget);
    newEvents.add([_item('Current item', 6)]);
    await tester.pumpAndSettle();
    expect(find.text('Current item'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    unawaited(oldEvents.close());
    unawaited(newEvents.close());
  });

  testWidgets(
    'repository from a different session is rejected before subscribing',
    (tester) async {
      final source = _InventorySource(Stream.value([_milk()]));
      final repository = WorkspaceInventoryRepository(
        session: _newSession(),
        dataSource: source,
      );
      await tester.pumpWidget(_journey(_newSession(), repository));
      await tester.pumpAndSettle();
      expect(source.watches, 0);
      expect(
        find.byKey(const ValueKey('inventory-read-error')),
        findsOneWidget,
      );
      expect(find.text('Fresh Milk'), findsNothing);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Retry'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.byType(AddItemPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final change in ['identity', 'generation', 'account', 'cafe']) {
    testWidgets(
      '$change replacement immediately hides old items and suppresses late responses',
      (tester) async {
        final oldEvents = StreamController<List<WorkspaceInventoryDocument>>();
        final newEvents = StreamController<List<WorkspaceInventoryDocument>>();
        final oldSession = _newSession();
        final newSession = _newSession(
          cafe: change == 'cafe' ? 'other-cafe' : 'verified-cafe',
          uid: change == 'account' ? 'other-user' : 'staff-a',
          generation: change == 'generation' ? 2 : 1,
        );
        final oldRepository = WorkspaceInventoryRepository(
          session: oldSession,
          dataSource: _InventorySource(oldEvents.stream),
        );
        final source = _InventorySource(newEvents.stream);
        final newRepository = WorkspaceInventoryRepository(
          session: newSession,
          dataSource: source,
        );
        await tester.pumpWidget(_journey(oldSession, oldRepository));
        oldEvents.add([_milk()]);
        await tester.pumpAndSettle();
        expect(find.text('Fresh Milk'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'milk');
        await tester.pumpWidget(_journey(newSession, newRepository));
        expect(find.text('Fresh Milk'), findsNothing);
        expect(find.byKey(const ValueKey('inventory-loading')), findsOneWidget);
        oldEvents.add([_item('stale result', 7)]);
        await tester.pump();
        expect(find.text('stale result'), findsNothing);
        newEvents.add([_item('replacement', 9)]);
        await tester.pumpAndSettle();
        expect(find.text('replacement'), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
        expect(source.watchedPath, 'cafes/${newSession.cafeId}/inventory');
        await tester.pumpWidget(const SizedBox());
        unawaited(oldEvents.close());
        unawaited(newEvents.close());
      },
    );
  }

  testWidgets('same-field replacement with the old repository fails closed', (
    tester,
  ) async {
    final session = _newSession();
    final source = _InventorySource(Stream.value([_milk()]));
    final repository = WorkspaceInventoryRepository(
      session: session,
      dataSource: source,
    );
    await tester.pumpWidget(_journey(session, repository));
    await tester.pumpAndSettle();
    await _openFilters(tester);
    expect(
      find.byKey(const ValueKey('inventory-category-filter')),
      findsOneWidget,
    );
    await tester.pumpWidget(_journey(_newSession(), repository));
    expect(find.text('Fresh Milk'), findsNothing);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('inventory-category-filter')),
      findsNothing,
    );
    expect(source.watches, 1);
    expect(find.byKey(const ValueKey('inventory-read-error')), findsOneWidget);
  });

  for (final populated in [false, true]) {
    testWidgets(
      'invalidation hides ${populated ? 'published' : 'pending'} data and blocks retry/navigation',
      (tester) async {
        final events = StreamController<List<WorkspaceInventoryDocument>>();
        final source = _InventorySource(events.stream);
        final session = _newSession();
        final repository = WorkspaceInventoryRepository(
          session: session,
          dataSource: source,
        );
        await tester.pumpWidget(_journey(session, repository));
        if (populated) {
          events.add([_milk()]);
          await tester.pumpAndSettle();
          expect(find.text('Fresh Milk'), findsOneWidget);
        }
        session.invalidate();
        events.add([_item('late after logout', 2)]);
        await tester.pumpWidget(_journey(session, repository));
        await tester.pumpAndSettle();
        expect(find.text('Fresh Milk'), findsNothing);
        expect(find.text('late after logout'), findsNothing);
        expect(
          find.byKey(const ValueKey('inventory-read-error')),
          findsOneWidget,
        );
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        expect(find.byType(AddItemPage), findsNothing);
        expect(source.watches, 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        unawaited(events.close());
      },
    );
  }

  testWidgets('logout removes the inventory route while a read is pending', (
    tester,
  ) async {
    final events = StreamController<List<WorkspaceInventoryDocument>>();
    final session = _newSession();
    final repository = WorkspaceInventoryRepository(
      session: session,
      dataSource: _InventorySource(events.stream),
    );
    await tester.pumpWidget(_journey(session, repository));
    session.invalidate();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Signed out'))),
    );
    events.add([_milk()]);
    await tester.pumpAndSettle();
    expect(find.text('Signed out'), findsOneWidget);
    expect(find.text('Fresh Milk'), findsNothing);
    expect(tester.takeException(), isNull);
    unawaited(events.close());
  });

  testWidgets('removed category and clear filters synchronize form fields', (
    tester,
  ) async {
    final events = StreamController<List<WorkspaceInventoryDocument>>();
    await tester.pumpWidget(_app(_InventorySource(events.stream)));
    events.add([_milk(), _item('Other', 10)]);
    await tester.pumpAndSettle();
    await _select(tester, 'inventory-category-filter', 'Dairy');
    await _select(
      tester,
      'inventory-sort-order',
      InventorySortOption.quantity.label,
    );
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Clear filters'));
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    await _openFilters(tester);
    expect(
      tester
          .state<FormFieldState<String>>(
            find.byKey(const ValueKey('inventory-category-filter')),
          )
          .value,
      'All Categories',
    );
    expect(
      tester
          .state<FormFieldState<InventorySortOption>>(
            find.byKey(const ValueKey('inventory-sort-order')),
          )
          .value,
      InventorySortOption.expiry,
    );
    await _closeFilters(tester);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await _select(tester, 'inventory-category-filter', 'Dairy');
    events.add([_item('Other', 10)]);
    await tester.pumpAndSettle();
    await _openFilters(tester);
    expect(
      tester
          .state<FormFieldState<String>>(
            find.byKey(const ValueKey('inventory-category-filter')),
          )
          .value,
      'All Categories',
    );
    await _closeFilters(tester);
    await tester.ensureVisible(find.text('Other'));
    expect(find.text('Other'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    unawaited(events.close());
  });

  testWidgets('search category status and sorting controls work together', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _InventorySource(
          Stream.value([
            _item('Zebra', 3),
            _item('Apple', 1),
            _item('Large', 9),
            _milk(),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _selectCompactSort(tester, InventorySortOption.name);
    expect(
      tester
          .widgetList<InventoryCard>(find.byType(InventoryCard))
          .map((w) => w.item.name)
          .first,
      'Apple',
    );
    await _selectCompactSort(tester, InventorySortOption.quantity);
    expect(
      tester
          .widgetList<InventoryCard>(find.byType(InventoryCard))
          .map((w) => w.item.quantity)
          .first,
      1,
    );
    await _select(tester, 'inventory-category-filter', 'General');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 800));
    await tester.pumpAndSettle();
    await _selectStatus(tester, 'Low Stock');
    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<MenuItemButton>(
            find.widgetWithText(MenuItemButton, 'Low Stock'),
          )
          .trailingIcon,
      isA<Icon>().having((icon) => icon.icon, 'selected', Icons.check),
    );
    await tester.tap(find.widgetWithText(MenuItemButton, 'Low Stock'));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(find.byType(TextField)),
      alignment: 0.5,
    );
    await tester.enterText(find.byType(TextField), '  EB  ');
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<InventoryCard>(find.byType(InventoryCard))
          .map((w) => w.item.name),
      ['Zebra'],
    );
  });

  testWidgets('details preserve scoped read-only Stock History navigation', (
    tester,
  ) async {
    final reader = _MovementReader();
    final source = _InventorySource(Stream.value([_milk()]));
    final repository = WorkspaceInventoryRepository(
      session: _session,
      dataSource: source,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: InventoryPage(
          workspaceSession: _session,
          repository: repository,
          movementReader: reader,
          activityReader: EmptyHistoryActivityReader(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fresh Milk'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Item History'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Item History'));
    await tester.pumpAndSettle();
    final history = tester.widget<StockHistoryPage>(
      find.byType(StockHistoryPage),
    );
    expect(history.workspaceSession, same(_session));
    expect(history.item.id, 'milk-a');
    expect(reader.items, ['milk-a', 'milk-a']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'invalidated and mismatched detail contexts hide item information',
    (tester) async {
      final session = _newSession();
      final repository = WorkspaceInventoryRepository(
        session: session,
        dataSource: _InventorySource(Stream.value([])),
      );
      final item = InventoryItem.fromMap(_milk().id, _milk().data);
      Widget details(WorkspaceSession contextSession) => MaterialApp(
        home: ItemDetailsPage(
          item: item,
          workspaceSession: contextSession,
          movementReader: EmptyHistoryMovementReader(),
          activityReader: EmptyHistoryActivityReader(),
          repository: repository,
        ),
      );
      await tester.pumpWidget(details(session));
      expect(find.text('Fresh Milk'), findsOneWidget);
      session.invalidate();
      await tester.pumpWidget(details(session));
      expect(find.text('Fresh Milk'), findsNothing);
      expect(
        find.text('Workspace access could not be verified.'),
        findsOneWidget,
      );
      await tester.pumpWidget(details(_newSession()));
      expect(find.text('Fresh Milk'), findsNothing);
    },
  );

  testWidgets(
    'explicit injected mutation adapters remain available without dispatch on navigation',
    (tester) async {
      final adapters = _MutationAdapters();
      final source = _InventorySource(Stream.value([_milk()]));
      final repository = WorkspaceInventoryRepository(
        session: _session,
        dataSource: source,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: InventoryPage(
            workspaceSession: _session,
            movementReader: EmptyHistoryMovementReader(),
            activityReader: EmptyHistoryActivityReader(),
            repository: repository,
            inventoryCreator: adapters,
            inventoryUpdater: adapters,
            stockAdjuster: adapters,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AddItemPage>(find.byType(AddItemPage)).creator,
        same(adapters),
      );
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fresh Milk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Item'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditItemPage>(find.byType(EditItemPage)).updater,
        same(adapters),
      );
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stock In'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<StockInPage>(find.byType(StockInPage)).adjuster,
        same(adapters),
      );
      expect(adapters.dispatches, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final direction in StockAdjustmentType.values) {
    testWidgets(
      'inventory stock selection opens ${direction.name} without dispatch',
      (tester) async {
        final session = _newSession();
        final adapters = _MutationAdapters();
        final repository = WorkspaceInventoryRepository(
          session: session,
          dataSource: _InventorySource(Stream.value([_milk()])),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: InventoryPage(
              workspaceSession: session,
              repository: repository,
              stockAdjuster: adapters,
              stockAction: direction,
              showStandaloneAdd: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final search = find.byType(TextField);
        expect(
          (tester.widget<TextField>(search).decoration!.focusedBorder!
                  as OutlineInputBorder)
              .borderSide
              .color,
          Theme.of(tester.element(search)).colorScheme.primary,
        );
        await tester.tap(find.text('Fresh Milk'));
        await tester.pumpAndSettle();
        final form = tester.widget<StockAdjustmentPage>(
          find.byType(StockAdjustmentPage),
        );
        expect(form.type, direction);
        expect(form.workspaceSession, same(session));
        expect(form.repository, same(repository));
        expect(form.adjuster, same(adapters));
        expect(form.item.id, 'milk-a');
        expect(adapters.dispatches, 0);
      },
    );
  }
}

const _unavailable =
    'Inventory changes are unavailable until secure workspace updates are enabled.';

WorkspaceSession _newSession({
  String cafe = 'verified-cafe',
  String uid = 'staff-a',
  int generation = 1,
  CafeRole role = CafeRole.staff,
}) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: cafe,
    uid: role == CafeRole.owner ? 'owner-a' : uid,
    ownerUid: 'owner-a',
    role: role,
    membershipGeneration: generation,
  ),
);

Widget _journey(
  WorkspaceSession session,
  WorkspaceInventoryRepository repository,
) => MaterialApp(
  theme: AppTheme.light,
  home: InventoryPage(workspaceSession: session, repository: repository),
);

Future<void> _openFilters(WidgetTester tester) async {
  final button = find.text('Filters');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MenuItemButton, 'Category and sort'));
  await tester.pumpAndSettle();
}

Future<void> _selectStatus(WidgetTester tester, String status) async {
  final button = find.text('Filters');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MenuItemButton, status));
  await tester.pumpAndSettle();
}

Future<void> _selectCompactSort(
  WidgetTester tester,
  InventorySortOption sort,
) async {
  await tester.tap(find.text('Sort by'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MenuItemButton, sort.label));
  await tester.pumpAndSettle();
}

Future<void> _closeFilters(WidgetTester tester) async {
  await tester.tap(find.byType(CloseButton));
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, String key, String value) async {
  await _openFilters(tester);
  final dropdown = find.byKey(ValueKey(key));
  await tester.ensureVisible(dropdown);
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.text(value).last);
  await tester.pumpAndSettle();
  final apply = find.text('Apply filters');
  await tester.ensureVisible(apply);
  await tester.tap(apply);
  await tester.pumpAndSettle();
}

class _MovementReader implements WorkspaceInventoryMovementReader {
  final items = <String>[];
  @override
  Future<WorkspaceMovementPage> getItemMovements(
    String itemId, {
    WorkspaceMovementCursor? cursor,
  }) async {
    items.add(itemId);
    return const WorkspaceMovementPage(movements: []);
  }
}

class _MutationAdapters
    implements
        WorkspaceInventoryCreator,
        WorkspaceInventoryUpdater,
        WorkspaceInventoryStockAdjuster {
  int dispatches = 0;
  @override
  dynamic noSuchMethod(Invocation invocation) {
    dispatches++;
    throw StateError('Unexpected mutation dispatch');
  }
}
