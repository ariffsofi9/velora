import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/screens/dashboard/dashboard_page.dart';
import 'package:velora/screens/home/widgets_home/notification_bell.dart';
import 'package:velora/widgets/dashboard/dashboard_content.dart';
import 'package:velora/widgets/dashboard/dashboard_header.dart';
import 'package:velora/widgets/dashboard/inventory_health_card.dart';
import 'dashboard_test_fakes.dart';
import 'package:velora/widgets/dashboard/activity_thumbnail.dart';

Widget _app(Widget child, {NavigatorObserver? observer}) => MaterialApp(
  theme: AppTheme.light,
  navigatorObservers: [?observer],
  home: Scaffold(body: child),
);

void main() {
  testWidgets(
    'Header uses only an existing HTTPS profile image and handles its failure',
    (tester) async {
      await tester.pumpWidget(
        _app(
          const DashboardHeader(
            notificationBell: SizedBox(),
            firstName: 'Alex Taylor',
            photoUrl: 'https://example.invalid/profile.png',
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
      final initial = find.byKey(const ValueKey('profile-initial'));
      expect(initial, findsOneWidget);
      expect(tester.widget<Text>(initial).data, 'A');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Missing profile metadata displays an honest neutral fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const DashboardHeader(notificationBell: SizedBox())),
    );
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(
      tester.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage,
      isNull,
    );
  });
  testWidgets(
    'Missing and device-local ingredient images show a neutral fallback',
    (tester) async {
      await tester.pumpWidget(
        _app(
          const Row(
            children: [
              ActivityThumbnail(imageUrl: ''),
              ActivityThumbnail(imageUrl: '/device/milk.png'),
            ],
          ),
        ),
      );
      expect(find.byIcon(Icons.kitchen_outlined), findsNWidgets(2));
      expect(find.byType(Image), findsNothing);
    },
  );

  testWidgets('Stored HTTPS ingredient URL is used without an invented image', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const ActivityThumbnail(imageUrl: 'https://example.invalid/milk.png'),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect(
      (image.image as NetworkImage).url,
      'https://example.invalid/milk.png',
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.kitchen_outlined), findsOneWidget);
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
        _app(
          const DashboardHeader(
            notificationBell: SizedBox(),
            firstName: 'Alex Taylor',
          ),
        ),
      );
      expect(find.textContaining(', Alex Taylor.'), findsOneWidget);
      expect(find.textContaining(', Alex.'), findsNothing);
      final context = tester.element(find.byType(DashboardHeader));
      expect(
        find.text(
          MaterialLocalizations.of(context).formatFullDate(DateTime.now()),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Bell uses a safe injected Alerts destination', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(NotificationBell(onTap: () => taps++)));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Alerts'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.notifications_rounded));
    expect(taps, 1);
  });
}
