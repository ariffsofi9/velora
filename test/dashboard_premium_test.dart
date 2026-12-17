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
                  nearExpiry: 1,
                  lowStock: 1,
                  notificationBell: const NotificationBell(
                    unreadCount: 2,
                    compact: true,
                  ),
                  recentActivity: const SizedBox(height: 700),
                  onAddTap: () {},
                  onInventoryTap: () {},
                  onSuggestionTap: () {},
                  onAlertTap: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final bar = find.byType(DashboardHeader);
          final position = tester.getTopLeft(bar);
          expect(tester.getSize(bar).height, 48);
          final bell = find.byIcon(Icons.notifications_none_rounded);
          expect(tester.getSize(bell), const Size.square(18));
          expect(
            tester.getSize(find.byType(NotificationBell)),
            const Size.square(48),
          );
          expect(find.text('2'), findsWidgets);
          expect(
            tester.widget<Icon>(bell).color,
            enlarged ? const Color(0xFFC9C9CC) : const Color(0xFF55555A),
          );
          expect(
            tester.getSize(find.byType(CircleAvatar)),
            const Size.square(30),
          );
          expect(find.byIcon(Icons.person_outline), findsOneWidget);
          expect(tester.widget<Text>(find.text('VELORA')).style?.fontSize, 14);
          final businessTitle = find.text(business);
          final personalizedGreeting = find.text(
            enlarged ? 'Selamat kembali, $name.' : 'Welcome back, $name.',
          );
          expect(businessTitle, findsOneWidget);
          expect(personalizedGreeting, findsOneWidget);
          expect(tester.widget<Text>(businessTitle).style?.fontSize, 22);
          expect(tester.widget<Text>(personalizedGreeting).style?.fontSize, 12);
          expect(
            find.text(enlarged ? 'Ringkasan Inventori' : 'Inventory Overview'),
            findsOneWidget,
          );
          expect(
            find.text(enlarged ? 'Jumlah Item' : 'Total Items'),
            findsOneWidget,
          );
          final greeting = find.byType(DashboardGreeting);
          final cardContext = tester.element(greeting);
          final date = find.text(
            MaterialLocalizations.of(
              cardContext,
            ).formatFullDate(DateTime.now()),
          );
          expect(tester.widget<Text>(date).style?.fontSize, 11);
          final card = tester.widget<Container>(
            find.descendant(of: greeting, matching: find.byType(Container)),
          );
          final decoration = card.decoration! as BoxDecoration;
          expect(
            decoration.color,
            Theme.of(cardContext).colorScheme.primaryContainer,
          );
          expect(decoration.borderRadius, BorderRadius.circular(12));
          expect(decoration.gradient, isNull);
          expect(decoration.boxShadow, isNull);
          if (!enlarged && width >= 768) {
            expect(tester.getSize(greeting).height, inInclusiveRange(90, 100));
          }
          final initialGreetingY = tester.getTopLeft(greeting).dy;
          final scrollable = tester.state<ScrollableState>(
            find.byType(Scrollable),
          );
          scrollable.position.jumpTo(24);
          await tester.pumpAndSettle();
          expect(tester.getTopLeft(bar), position);
          expect(find.text('VELORA').hitTestable(), findsOneWidget);
          expect(scrollable.position.pixels, greaterThan(0));
          expect(
            tester.getTopLeft(greeting).dy,
            closeTo(initialGreetingY - 24, .01),
          );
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

  testWidgets('Empty live inventory displays zero counts and guidance', (
    tester,
  ) async {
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
    await tester.scrollUntilVisible(find.text('Your inventory is empty'), 150);
    expect(find.text('Add items to get started'), findsOneWidget);
  });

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

  testWidgets(
    'Summary and both status cards open the existing Inventory destination',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          DashboardContent(
            totalItems: 6,
            nearExpiry: 3,
            lowStock: 4,
            notificationBell: const SizedBox(),
            recentActivity: const SizedBox(),
            onInventoryTap: () => taps++,
            onAddTap: () {},
            onSuggestionTap: () {},
            onAlertTap: () {},
          ),
        ),
      );
      for (final key in [
        'total-count',
        'near-expiry-count',
        'low-stock-count',
      ]) {
        final target = find.byKey(ValueKey(key));
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
      }
      expect(taps, 3);
    },
  );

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
