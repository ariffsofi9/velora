import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/screens/dashboard/dashboard_page.dart';
import 'package:velora/screens/home/widgets_home/notification_bell.dart';
import 'package:velora/widgets/dashboard/dashboard_content.dart';
import 'package:velora/widgets/dashboard/dashboard_header.dart';
import 'package:velora/widgets/dashboard/inventory_health_card.dart';
import 'dashboard_test_fakes.dart';

Widget _app(Widget child, {NavigatorObserver? observer}) => MaterialApp(
  theme: AppTheme.light,
  navigatorObservers: [?observer],
  home: Scaffold(body: child),
);

void main() {
  for (final width in [320.0, 360.0, 393.0, 430.0, 768.0, 1200.0]) {
    for (final enlarged in [false, true]) {
      testWidgets(
        'Dashboard scrolls independently at $width, enlarged=$enlarged',
        (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 550));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          const name = 'Nur Aisyah Ahmad';
          const business = 'Kopi Â· Sore';
          await tester.pumpWidget(
            MaterialApp(
              theme: enlarged ? AppTheme.dark : AppTheme.light,
              locale: enlarged ? const Locale('ms') : const Locale('en'),
              supportedLocales: const [Locale('en'), Locale('ms')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(enlarged ? 1.5 : 1)),
                child: child!,
              ),
              home: Scaffold(
                body: DashboardContent(
                  firstName: name,
                  businessIdentity: business,
                  totalItems: 2,
                  activeMenus: '3',
                  lowStock: 1,
                  notificationBell: const NotificationBell(
                    unreadCount: 2,
                    compact: true,
                  ),
                  recentActivity: const SizedBox(height: 700),
                  briefing: const Text('Forecast fixture'),
                  recommendations: const Text('Recommendation fixture'),
                  businessPerformance: const Text('Performance fixture'),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final greeting = find.byKey(const ValueKey('dashboard-greeting'));
          final notification = find.byType(NotificationBell);
          expect(tester.getSize(notification), const Size.square(48));
          expect(find.text('2'), findsWidgets);
          expect(find.text(business), findsOneWidget);
          expect(
            find.text(
              DashboardContent.greeting(DateTime.now(), name, ms: enlarged),
            ),
            findsOneWidget,
          );
          expect(find.text('VELORA'), findsNothing);
          expect(find.text('Inventory Overview'), findsNothing);
          expect(find.byKey(const ValueKey('total-count')), findsOneWidget);
          expect(
            find.byKey(const ValueKey('active-menu-count')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('low-stock-count')), findsOneWidget);
          final start = tester.getTopLeft(greeting).dy;
          final scrollable = tester.state<ScrollableState>(
            find.byType(Scrollable),
          );
          scrollable.position.jumpTo(24);
          await tester.pumpAndSettle();
          expect(tester.getTopLeft(greeting).dy, closeTo(start - 24, .01));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'Header uses only an existing HTTPS profile image and handles its failure',
    (tester) async {
      await tester.pumpWidget(
        _app(
          const Column(
            children: [
              DashboardHeader(
                notificationBell: SizedBox(),
                photoUrl: 'https://example.invalid/profile.png',
              ),
              DashboardGreeting(firstName: 'Alex Taylor'),
            ],
          ),
        ),
      );
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(
        (avatar.foregroundImage as NetworkImage).url,
        'https://example.invalid/profile.png',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(', Alex Taylor.'), findsOneWidget);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      expect(find.text('A'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Missing profile metadata displays an honest neutral fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            DashboardHeader(notificationBell: SizedBox()),
            DashboardGreeting(),
          ],
        ),
      ),
    );
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(
      tester.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage,
      isNull,
    );
  });
  final cases = [
    (
      const InventoryHealthCard(),
      'Your inventory is empty',
      'Add items to get started',
    ),
    (
      const InventoryHealthCard(total: 4),
      'Your inventory is healthy',
      'Your stock levels are looking good',
    ),
    (
      const InventoryHealthCard(total: 4, nearExpiry: 1),
      'Inventory needs attention',
      '1 expiring soon',
    ),
    (
      const InventoryHealthCard(total: 4, lowStock: 1),
      'Inventory needs attention',
      '1 low stock',
    ),
    (
      const InventoryHealthCard(unavailable: true),
      'Inventory unavailable',
      'Check your connection and try again.',
    ),
  ];
  for (final (card, message, guidance) in cases) {
    testWidgets(
      'Health message: $message (${card.nearExpiry}/${card.lowStock})',
      (tester) async {
        await tester.pumpWidget(_app(card));
        expect(find.text(message), findsOneWidget);
        expect(find.text(guidance), findsOneWidget);
      },
    );
  }

  testWidgets(
    'Empty live inventory displays zero ingredient and low-stock counts',
    (tester) async {
      final db = dashboardFirestore();
      await tester.pumpWidget(
        _app(
          DashboardPage(
            workspaceSession: dashboardSession,
            inventoryRepository: dashboardInventoryRepository(values: const []),
            firestore: db,
            onCheckNotifications: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('total-count'))).data,
        '0',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('total-count')),
        150,
      );
      expect(find.text('Ingredients'), findsOneWidget);
      expect(find.text('Low Stock'), findsOneWidget);
      expect(find.text('0'), findsNWidgets(2));
    },
  );

  testWidgets(
    'Inventory failure displays unavailable health, not zero statistics',
    (tester) async {
      final db = dashboardFirestore();
      await tester.pumpWidget(
        _app(
          DashboardPage(
            workspaceSession: dashboardSession,
            inventoryRepository: dashboardInventoryRepository(
              stream: Stream.error(StateError('offline')),
            ),
            firestore: db,
            onCheckNotifications: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Inventory unavailable'), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.byKey(const ValueKey('total-count')), findsNothing);
    },
  );

  testWidgets('All three summary metrics retain their contextual actions', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        DashboardContent(
          totalItems: 6,
          activeMenus: '2',
          lowStock: 4,
          notificationBell: const SizedBox(),
          recentActivity: const SizedBox(),
          briefing: const SizedBox(),
          recommendations: const SizedBox(),
          businessPerformance: const SizedBox(),
          onInventoryTap: () => taps++,
          onMenuTap: () => taps++,
          onLowStockTap: () => taps++,
        ),
      ),
    );
    for (final key in ['total-count', 'active-menu-count', 'low-stock-count']) {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
    }
    expect(taps, 3);
  });

  testWidgets(
    'Header preserves the supplied full name and shows current date',
    (tester) async {
      await tester.pumpWidget(
        _app(const DashboardGreeting(firstName: 'Alex Taylor')),
      );
      expect(find.textContaining(', Alex Taylor.'), findsOneWidget);
      expect(find.textContaining(', Alex.'), findsNothing);
      final context = tester.element(find.byType(DashboardGreeting));
      expect(
        find.text(
          MaterialLocalizations.of(context).formatFullDate(DateTime.now()),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('First-visit card expands for long Malay text at 320dp', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 550));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const name = 'Nur Aisyah Ahmad Binti Abdul Rahman Muhammad Ismail';
    const business = 'Kedai Kopi dan Dapur Keluarga Seri Taman Bahagia';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        locale: const Locale('ms'),
        supportedLocales: const [Locale('en'), Locale('ms')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(
          body: DashboardGreeting(
            firstName: name,
            businessIdentity: business,
            firstDashboardVisit: Future.value(true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(business), findsOneWidget);
    expect(find.text('Selamat datang ke Velora, $name.'), findsOneWidget);
    expect(
      tester.getSize(find.byType(DashboardGreeting)).height,
      greaterThan(100),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bell uses a safe injected Alerts destination', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(NotificationBell(onTap: () => taps++)));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Notifications'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.notifications_rounded));
    expect(taps, 1);
  });
}
