import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/screens/home/widgets_home/bottom_bar.dart';
import 'package:velora/screens/inventory/inventory_page.dart';
import 'package:velora/screens/inventory/widgets_inventory/inventory_card.dart';

import 'dashboard_test_fakes.dart';

final _bar = find.byType(VeloraBottomBar);
final _pill = find.byKey(const ValueKey('navigation-selected-pill'));

Finder _inBar(Finder matching) => find.descendant(of: _bar, matching: matching);

Widget _app({
  ThemeMode mode = ThemeMode.light,
  Locale locale = const Locale('en'),
  double scale = 1,
  bool reducedMotion = false,
  bool extendBody = false,
  Widget body = const SizedBox.expand(key: ValueKey('navigation-body')),
  ValueChanged<int>? onTap,
}) {
  var index = 0;
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('ms')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: mode,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: reducedMotion,
      ),
      child: child!,
    ),
    home: StatefulBuilder(
      builder: (context, setState) => Scaffold(
        extendBody: extendBody,
        body: body,
        bottomNavigationBar: VeloraBottomBar(
          currentIndex: index,
          onTap: (value) {
            onTap?.call(value);
            setState(() => index = value);
          },
        ),
      ),
    ),
  );
}

void main() {
  for (final width in [320.0, 360.0, 393.0, 430.0, 768.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        for (final language in ['en', 'ms']) {
          testWidgets(
            'Geometry at ${width}dp ${scale}x ${mode.name} $language',
            (tester) async {
              tester.view.devicePixelRatio = 1;
              tester.view.physicalSize = Size(width, 800);
              tester.view.padding = const FakeViewPadding(bottom: 24);
              addTearDown(tester.view.reset);
              await tester.pumpWidget(
                _app(mode: mode, locale: Locale(language), scale: scale),
              );
              await tester.pumpAndSettle();

              final barBounds = tester.getRect(_bar);
              expect(barBounds.width, width);
              expect(barBounds.bottom, 800);
              final floating = tester.getRect(
                find.byKey(const ValueKey('floating-navigation-container')),
              );
              expect(floating.width, width - 28 > 520 ? 520 : width - 28);
              expect(floating.center.dx, width / 2);
              expect(floating.bottom, 770);
              expect(
                tester
                    .getRect(find.byKey(const ValueKey('navigation-body')))
                    .bottom,
                tester.getRect(_bar).top,
              );
              final labels = language == 'ms'
                  ? ['Utama', 'Inventori', 'Analisis', 'Akaun']
                  : ['Home', 'Inventory', 'Insights', 'Account'];
              final tabRects = <Rect>[];
              final labelRects = <Rect>[];
              for (final label in labels) {
                final text = _inBar(find.text(label));
                final target = find.ancestor(
                  of: text,
                  matching: find.byType(InkWell),
                );
                final bounds = tester.getRect(target);
                final textBounds = tester.getRect(text);
                tabRects.add(bounds);
                labelRects.add(textBounds);
                expect(bounds.width, greaterThanOrEqualTo(48));
                expect(bounds.height, greaterThanOrEqualTo(48));
                expect(bounds.contains(textBounds.topLeft), isTrue);
                expect(bounds.bottom, greaterThan(textBounds.bottom));
                expect(text.hitTestable(), findsOneWidget);
              }
              expect(
                find.byTooltip(language == 'ms' ? 'Tambah Item' : 'Add Item'),
                findsNothing,
              );
              final barRect = tester.getRect(_bar);
              final indicatorRect = tester.getRect(_pill);
              await tester.pumpWidget(
                _app(
                  mode: mode,
                  locale: Locale(language),
                  scale: scale,
                  extendBody: true,
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.getRect(_bar), barRect);
              expect(tester.getRect(_pill), indicatorRect);
              for (final (index, label) in labels.indexed) {
                final text = _inBar(find.text(label));
                final target = find.ancestor(
                  of: text,
                  matching: find.byType(InkWell),
                );
                expect(tester.getRect(target), tabRects[index]);
                expect(tester.getRect(text), labelRects[index]);
                expect(text.hitTestable(), findsOneWidget);
              }
              expect(
                tester
                    .getRect(find.byKey(const ValueKey('navigation-body')))
                    .bottom,
                barRect.bottom,
              );
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  }

  testWidgets('Embedded Inventory keeps its last card clear of the pill', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 800);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    final repository = dashboardInventoryRepository();
    final scroll = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    Future<Rect> lastCardRect({required bool extended}) async {
      await tester.pumpWidget(
        _app(
          extendBody: extended,
          body: InventoryPage(
            workspaceSession: dashboardSession,
            repository: repository,
            showStandaloneAdd: false,
            reserveBottomNavigationInset: extended,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final position = tester.state<ScrollableState>(scroll).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final card = find.byType(InventoryCard).last;
      final item = tester.getRect(card);
      expect(item.bottom, lessThan(tester.getRect(_bar).top));
      expect(card.hitTestable(), findsOneWidget);
      return item;
    }

    final baseline = await lastCardRect(extended: false);
    expect(baseline.left, 16);
    expect(baseline.right, 377);
    expect(await lastCardRect(extended: true), baseline);
  });

  testWidgets('Body extension keeps the existing keyboard inset', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 800);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    final body = find.byKey(const ValueKey('navigation-body'));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    final bodyRect = tester.getRect(body);
    final barRect = tester.getRect(_bar);
    expect(bodyRect.bottom, 500);
    await tester.pumpWidget(_app(extendBody: true));
    await tester.pumpAndSettle();
    expect(tester.getRect(body), bodyRect);
    expect(tester.getRect(_bar), barRect);
  });

  testWidgets('Indicator slides while all four tab labels stay fixed', (
    tester,
  ) async {
    final taps = <int>[];
    await tester.pumpWidget(_app(onTap: taps.add));

    final home = _inBar(find.text('Home'));
    final discover = _inBar(find.text('Insights'));
    final homePosition = tester.getCenter(home);
    final discoverPosition = tester.getCenter(discover);
    final start = tester.getCenter(_pill);
    expect(start.dx, closeTo(homePosition.dx, .01));
    expect(
      tester.getSemantics(home).flagsCollection.isSelected.toBoolOrNull(),
      true,
    );
    await tester.tap(discover);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    final midpoint = tester.getCenter(_pill);
    expect(midpoint.dx, greaterThan(start.dx));
    expect(midpoint.dx, lessThan(discoverPosition.dx));
    expect(tester.getCenter(home), homePosition);
    expect(tester.getCenter(discover), discoverPosition);
    await tester.pumpAndSettle();
    expect(tester.getCenter(_pill).dx, closeTo(discoverPosition.dx, .01));
    expect(
      tester.getSemantics(home).flagsCollection.isSelected.toBoolOrNull(),
      false,
    );
    expect(
      tester.getSemantics(discover).flagsCollection.isSelected.toBoolOrNull(),
      true,
    );

    expect(find.byTooltip('Add Item'), findsNothing);
    expect(taps, [2]);
    expect(tester.getCenter(_pill).dx, closeTo(discoverPosition.dx, .01));
  });

  testWidgets(
    'Reduced motion jumps to the correct tab and tracks viewport resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(768, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(reducedMotion: true));
      final profile = _inBar(find.text('Account'));
      await tester.tap(profile);
      await tester.pump();
      expect(
        tester.getCenter(_pill).dx,
        closeTo(tester.getCenter(profile).dx, .01),
      );

      tester.view.physicalSize = const Size(320, 800);
      await tester.pump();
      expect(
        tester.getCenter(_pill).dx,
        closeTo(tester.getCenter(profile).dx, .01),
      );
      expect(tester.widget<VeloraBottomBar>(_bar).currentIndex, 3);
      expect(tester.takeException(), isNull);
    },
  );
}
