import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/logic/low_stock_policy.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/home/widgets_home/notification_bell.dart';
import 'package:velora/screens/inventory/item_details_page.dart';
import 'package:velora/screens/notifications/app_notification.dart';
import 'package:velora/screens/notifications/notification_service.dart';
import 'package:velora/screens/notifications/notifications_page.dart';
import 'package:velora/services/workspace_session.dart';

final _clock = DateTime(2026, 12, 12, 12);

class _InventorySource implements WorkspaceInventoryDataSource {
  _InventorySource(this.updates);
  final Stream<List<WorkspaceInventoryDocument>> Function() updates;
  String? watchedPath;

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) =>
      throw UnimplementedError();

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) {
    watchedPath = path;
    return updates();
  }
}

class _Preferences extends Fake implements SharedPreferences {
  bool failing = false;
  String? value;

  @override
  String? getString(String key) => value;

  @override
  Future<bool> setString(String key, String next) async {
    if (failing) return false;
    value = next;
    return true;
  }
}

WorkspaceInventoryDocument _item(
  String id,
  String name,
  int quantity,
  int expiryDays,
) => WorkspaceInventoryDocument(
  id: id,
  data: {
    'name': name,
    'category': 'General',
    'quantity': quantity,
    'unit': 'pcs',
    'expiryDate': _clock.add(Duration(days: expiryDays)),
    'imageUrl': '',
    'createdAt': _clock,
  },
);

class _Fixture {
  _Fixture({
    List<WorkspaceInventoryDocument> items = const [],
    CafeRole role = CafeRole.staff,
    String cafe = 'alerts-cafe',
    _InventorySource? source,
    _Preferences? preferences,
    DateTime Function()? now,
  }) {
    session = WorkspaceSession.fromVerified(
      CafeWorkspace(
        cafeId: cafe,
        uid: role == CafeRole.owner ? 'owner-a' : 'staff-a',
        ownerUid: 'owner-a',
        role: role,
      ),
    );
    this.source = source ?? _InventorySource(() => Stream.value(items));
    repository = WorkspaceInventoryRepository(
      session: session,
      dataSource: this.source,
    );
    service = NotificationService(
      session: session,
      isCurrent: () => current,
      now: now ?? () => _clock,
      preferences: preferences == null
          ? SharedPreferences.getInstance
          : () async => preferences,
    );
    addTearDown(service.dispose);
  }

  bool current = true;
  late final _InventorySource source;
  late final WorkspaceSession session;
  late final WorkspaceInventoryRepository repository;
  late final NotificationService service;

  Future<void> observe(List<WorkspaceInventoryDocument> items) =>
      service.observe([
        for (final item in items) InventoryItem.fromMap(item.id, item.data),
      ]);

  NotificationsPage page({StockAttention? focus}) => NotificationsPage(
    workspaceSession: session,
    repository: repository,
    notifications: service,
    initialStockAttention: focus,
  );

  AppNotification entry(String id, NotificationKind kind) =>
      service.history.singleWhere(
        (entry) =>
            entry.condition?.itemId == id && entry.condition?.kind == kind,
      );
}

Widget _app(
  Widget child, {
  double scale = 1,
  ThemeMode mode = ThemeMode.light,
  Locale locale = const Locale('en'),
  bool use24HourFormat = false,
}) => MaterialApp(
  theme: AppTheme.light,
  darkTheme: AppTheme.dark,
  themeMode: mode,
  locale: locale,
  supportedLocales: const [Locale('en'), Locale('ms')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, screen) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      alwaysUse24HourFormat: use24HourFormat,
    ),
    child: screen!,
  ),
  home: child,
);

Finder _row(AppNotification entry) => find.byKey(ValueKey(entry.id));
Finder _dot(AppNotification entry) =>
    find.byKey(ValueKey('unread-${entry.id}'));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Canonical notifications group policy results and preserve each condition',
    (tester) async {
      final items = [
        _item('low', 'Coffee Beans', 5, 2),
        _item('above', 'Tea Leaves', 6, 20),
        _item('out', 'Sugar', 0, 20),
        _item('expiry', 'Fresh Milk', 12, 1),
        _item('expired', 'Expired Cream', 12, -1),
        _item('healthy', 'Rice', 20, 20),
      ];
      final f = _Fixture(items: items);
      await f.observe(items);
      await tester.pumpWidget(_app(f.page()));
      await tester.pumpAndSettle();

      expect(f.source.watchedPath, 'cafes/alerts-cafe/inventory');
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('5 unread'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('STOCK ALERTS'), findsNothing);
      expect(find.text('EXPIRY ALERTS'), findsNothing);
      expect(find.text('Coffee Beans'), findsOneWidget);
      expect(f.service.unreadCount, 5);

      final expand = find.text('View 1 more');
      expect(expand, findsOneWidget);
      await tester.ensureVisible(expand);
      await tester.tap(expand);
      await tester.pumpAndSettle();

      expect(find.text('Coffee Beans'), findsNWidgets(2));
      expect(find.text('Show less'), findsOneWidget);
      expect(f.service.unreadCount, 5);
      expect(find.text('Tea Leaves'), findsNothing);
      expect(find.text('Rice'), findsNothing);
      expect(find.text('Low stock: 5 pcs left'), findsOneWidget);
      expect(find.text('Out of stock: 0 pcs'), findsOneWidget);
      expect(find.text('Expires tomorrow'), findsOneWidget);
      expect(find.text('Expired yesterday'), findsOneWidget);
      final coffeeStock = f.entry('low', NotificationKind.lowStock);
      final coffeeExpiry = f.entry('low', NotificationKind.nearExpiry);
      expect(
        find.descendant(
          of: _row(coffeeStock),
          matching: find.text('Expires in 2 days'),
        ),
        findsOneWidget,
      );
      final card = find.byKey(const ValueKey('notification-group-today'));
      for (final entry in [coffeeStock, coffeeExpiry]) {
        expect(
          find.descendant(of: card, matching: _row(entry)),
          findsOneWidget,
        );
        expect(
          tester.getTopLeft(_row(entry)).dy,
          greaterThan(tester.getTopLeft(find.text('Today')).dy),
        );
      }
      expect(
        find.descendant(of: card, matching: find.byType(Divider)),
        findsNothing,
      );

      final collapse = find.text('Show less');
      await tester.ensureVisible(collapse);
      await tester.tap(collapse);
      await tester.pumpAndSettle();

      expect(find.text('Coffee Beans'), findsOneWidget);
      expect(find.text('View 1 more'), findsOneWidget);
      expect(f.service.unreadCount, 5);
      expect(tester.takeException(), isNull);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(Dismissible), findsNothing);
      expect(find.text('All'), findsNothing);
      expect(find.text('Mark all as read'), findsOneWidget);
    },
  );

  for (final ms in [false, true]) {
    testWidgets(
      'Stored timestamps control local grouping and order (Malay=$ms)',
      (tester) async {
        final items = [
          _item('morning', 'Rice', 2, 20),
          _item('night', 'Flour', 0, 20),
          _item('older', 'Tea', 2, 20),
          _item('midnight', 'Sugar', 3, 20),
        ];
        final times = [
          DateTime(2026, 12, 12, 8, 37).toUtc(),
          DateTime(2026, 12, 11, 23, 59).toUtc(),
          DateTime(2026, 12, 3, 14, 5),
          DateTime(2026, 12, 12, 0, 1).toUtc(),
        ];
        var now = _clock;
        final f = _Fixture(items: items, now: () => now);
        // The service's insertion order differs from timestamp order.
        for (final (index, item) in items.indexed) {
          now = times[index];
          await f.observe([item]);
        }
        now = _clock;
        await tester.pumpWidget(
          _app(
            f.page(focus: StockAttention.outOfStock),
            locale: Locale(ms ? 'ms' : 'en'),
            mode: ms ? ThemeMode.dark : ThemeMode.light,
            use24HourFormat: ms,
          ),
        );
        await tester.pumpAndSettle();
        final labels = ms
            ? ['Hari ini', 'Semalam', 'Terdahulu']
            : ['Today', 'Yesterday', 'Earlier'];
        final groupNames = ['today', 'yesterday', 'earlier', 'today'];
        for (final label in labels) {
          expect(find.text(label), findsOneWidget);
          expect(tester.widget<Text>(find.text(label)).style?.fontSize, 13);
        }
        final records = [
          f.entry('morning', NotificationKind.lowStock),
          f.entry('night', NotificationKind.outOfStock),
          f.entry('older', NotificationKind.lowStock),
          f.entry('midnight', NotificationKind.lowStock),
        ];
        final positions = <double>[];
        for (final (index, entry) in records.indexed) {
          final row = _row(entry);
          final group = find.byKey(
            ValueKey('notification-group-${groupNames[index]}'),
          );
          expect(find.descendant(of: group, matching: row), findsOneWidget);
          final individualCard = find.ancestor(
            of: row,
            matching: find.descendant(
              of: group,
              matching: find.byType(Material),
            ),
          );
          expect(individualCard, findsOneWidget);
          expect(
            tester.widget<Material>(individualCard).color,
            ms ? const Color(0xFF29292B) : const Color(0xFFF6F6F7),
          );
          final shape = tester.widget<Material>(individualCard).shape;
          expect(shape, isA<RoundedRectangleBorder>());
          final roundedShape = shape! as RoundedRectangleBorder;
          expect(roundedShape.borderRadius, BorderRadius.circular(13));
          expect(
            roundedShape.side,
            ms ? BorderSide.none : const BorderSide(color: Color(0xFFD6D6DA)),
          );
          expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
          final context = tester.element(row);
          final l10n = MaterialLocalizations.of(context);
          final local = times[index].toLocal();
          final time = l10n.formatTimeOfDay(
            TimeOfDay.fromDateTime(local),
            alwaysUse24HourFormat: ms,
          );
          final stamp = groupNames[index] == 'earlier'
              ? '${l10n.formatShortDate(local)} · $time'
              : time;
          final label = find.descendant(of: row, matching: find.text(stamp));
          expect(label, findsOneWidget);
          expect(tester.widget<Text>(label).style?.fontSize, 11);
          positions.add(tester.getTopLeft(row).dy);
        }
        expect(positions[0], lessThan(positions[3]));
        expect(positions[3], lessThan(positions[1]));
        expect(positions[1], lessThan(positions[2]));
        expect(f.service.unreadCount, 4);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Empty inventory displays an authorized empty state', (
    tester,
  ) async {
    final f = _Fixture();
    await f.service.load();
    await tester.pumpWidget(_app(f.page()));
    await tester.pumpAndSettle();
    expect(find.text('No notifications yet.'), findsOneWidget);
    expect(find.text('0 unread'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Mark all as read'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('Resolved and unavailable items keep their stored records', (
    tester,
  ) async {
    final original = [
      _item('restocked', 'Flour', 0, 20),
      _item('removed', 'Old milk', 10, -1),
    ];
    final current = [_item('restocked', 'Flour', 20, 20)];
    final f = _Fixture(items: current);
    await f.observe(original);
    await f.observe(current);
    await tester.pumpWidget(_app(f.page()));
    await tester.pumpAndSettle();

    expect(
      find.text('Out-of-stock alert. Current stock: 20 pcs'),
      findsOneWidget,
    );
    final historical = _row(f.entry('removed', NotificationKind.expired));
    expect(find.text('Old milk: Expired yesterday.'), findsOneWidget);
    expect(
      find.descendant(
        of: historical,
        matching: find.byIcon(Icons.chevron_right),
      ),
      findsNothing,
    );
    await tester.tap(historical);
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailsPage), findsNothing);
    expect(historical, findsOneWidget);
    expect(f.service.unreadCount, 1);
  });

  for (final role in [CafeRole.owner, CafeRole.staff]) {
    testWidgets(
      '${role.name} reads once and opens the original matching item',
      (tester) async {
        final items = [
          _item('out', 'Coffee', 0, 20),
          _item('low', 'Coffee', 5, 20),
        ];
        final f = _Fixture(items: items, role: role);
        await f.observe(items);
        await tester.pumpWidget(_app(f.page(focus: StockAttention.outOfStock)));
        await tester.pumpAndSettle();
        final out = f.entry('out', NotificationKind.outOfStock);
        final low = f.entry('low', NotificationKind.lowStock);
        expect(
          tester.getTopLeft(_row(out)).dy,
          lessThan(tester.getTopLeft(_row(low)).dy),
        );
        expect(f.service.unreadCount, 2);
        expect(_dot(out), findsOneWidget);
        final tap = tester
            .widget<InkWell>(
              find.descendant(of: _row(out), matching: find.byType(InkWell)),
            )
            .onTap!;
        tap();
        tap();
        await tester.pumpAndSettle();
        final details = tester.widget<ItemDetailsPage>(
          find.byType(ItemDetailsPage),
        );
        expect(details.item.id, 'out');
        expect(details.repository, same(f.repository));
        expect(details.workspaceSession, same(f.session));
        expect(f.service.unreadCount, 1);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(_dot(out), findsNothing);
        expect(_row(out), findsOneWidget);
        await tester.tap(_row(out));
        await tester.pumpAndSettle();
        expect(find.byType(ItemDetailsPage), findsOneWidget);
        expect(f.service.unreadCount, 1);
      },
    );
  }

  testWidgets('Bulk read keeps rows and failed writes keep unread state', (
    tester,
  ) async {
    final items = [_item('low', 'Coffee Beans', 2, 2)];
    final prefs = _Preferences();
    final f = _Fixture(items: items, preferences: prefs);
    await f.observe(items);
    await tester.pumpWidget(_app(f.page()));
    await tester.pumpAndSettle();
    prefs.failing = true;
    final row = _row(f.entry('low', NotificationKind.lowStock));
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailsPage), findsNothing);
    expect(
      find.text('Notification changes could not be saved. Try again.'),
      findsOneWidget,
    );
    expect(f.service.unreadCount, 2);

    final readAll = find.widgetWithText(TextButton, 'Mark all as read');
    prefs.failing = false;
    await tester.tap(readAll);
    await tester.pumpAndSettle();
    expect(f.service.unreadCount, 0);
    expect(f.service.history, hasLength(2));
    expect(find.text('Coffee Beans'), findsNWidgets(2));
    expect(tester.widget<TextButton>(readAll).onPressed, isNull);
  });

  testWidgets(
    'Stale callbacks fail after workspace replacement and inventory denial',
    (tester) async {
      final oldItems = [_item('same-id', 'Previous café item', 0, 20)];
      final nextItems = [_item('same-id', 'Current café item', 2, 20)];
      final updates = StreamController<List<WorkspaceInventoryDocument>>();
      addTearDown(updates.close);
      final old = _Fixture(items: oldItems);
      final next = _Fixture(
        cafe: 'new-cafe',
        source: _InventorySource(() => updates.stream),
      );
      await old.observe(oldItems);
      await next.observe(nextItems);
      await tester.pumpWidget(_app(old.page()));
      await tester.pumpAndSettle();
      final oldEntry = old.entry('same-id', NotificationKind.outOfStock);
      final oldTap = tester
          .widget<InkWell>(
            find.descendant(of: _row(oldEntry), matching: find.byType(InkWell)),
          )
          .onTap!;
      await tester.pumpWidget(_app(next.page()));
      updates.add(nextItems);
      await tester.pumpAndSettle();
      oldTap();
      await tester.pumpAndSettle();
      expect(find.text('Previous café item'), findsNothing);
      expect(find.text('Current café item'), findsOneWidget);
      expect(find.byType(ItemDetailsPage), findsNothing);
      expect(old.service.unreadCount, 1);
      expect(next.service.unreadCount, 1);
      expect(next.source.watchedPath, 'cafes/new-cafe/inventory');
      updates.addError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Current café item'), findsNothing);
      expect(find.text('Retry notifications'), findsOneWidget);
    },
  );

  testWidgets('Loading, scoped errors and unverified access are distinct', (
    tester,
  ) async {
    final controller = StreamController<List<WorkspaceInventoryDocument>>();
    addTearDown(controller.close);
    final f = _Fixture(source: _InventorySource(() => controller.stream));
    await f.service.load();
    await tester.pumpWidget(_app(f.page()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    controller.addError(StateError('permission denied'));
    await tester.pumpAndSettle();
    expect(find.text('Retry notifications'), findsOneWidget);
    f.session.suspendAuthority();
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Notifications are unavailable until workspace access is verified.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(_app(const Scaffold(body: NotificationBell())));
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pump();
    expect(
      find.text('Notifications are unavailable right now.'),
      findsOneWidget,
    );
  });

  for (final width in [320.0, 360.0, 393.0, 430.0, 768.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        for (final language in ['en', 'ms']) {
          testWidgets(
            'Notifications fit ${width}dp ${scale}x ${mode.name} $language',
            (tester) async {
              final items = [_item('low', 'Extra long ingredient name', 2, 2)];
              final f = _Fixture(items: items);
              await f.observe(items);
              tester.view.physicalSize = Size(width, 800);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.reset);
              await tester.pumpWidget(
                _app(
                  f.page(),
                  scale: scale,
                  mode: mode,
                  locale: Locale(language),
                ),
              );
              await tester.pumpAndSettle();
              final ms = language == 'ms';
              final title = find.text(ms ? 'Pemberitahuan' : 'Notifications');
              expect(title, findsOneWidget);
              expect(tester.getCenter(title).dx, closeTo(width / 2, 1));
              expect(
                tester.getBottomLeft(title).dy,
                lessThan(tester.getBottomLeft(find.byType(AppBar)).dy),
              );
              expect(find.text(ms ? 'Hari ini' : 'Today'), findsOneWidget);
              final expiryLabel = find.text(
                ms ? 'Luput dalam 2 hari' : 'Expires in 2 days',
              );
              final stockRow = _row(f.entry('low', NotificationKind.lowStock));
              final expiryRow = _row(
                f.entry('low', NotificationKind.nearExpiry),
              );
              expect(
                find.descendant(of: stockRow, matching: expiryLabel),
                findsOneWidget,
              );
              final action = find.text(
                ms ? 'Tandakan semua dibaca' : 'Mark all as read',
              );
              expect(action.hitTestable(), findsOneWidget);
              await tester.tap(action);
              await tester.pumpAndSettle();
              expect(f.service.unreadCount, 0);
              await tester.scrollUntilVisible(expiryRow, 140);
              await tester.pumpAndSettle();
              expect(
                find.descendant(of: expiryRow, matching: expiryLabel),
                findsOneWidget,
              );
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  }
}
