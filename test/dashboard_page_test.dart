import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:velora/services/business_insights_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:velora/logic/low_stock_policy.dart';
import 'package:velora/widgets/dashboard/dashboard_header.dart';
import 'package:velora/widgets/dashboard/dashboard_content.dart';
import 'package:velora/repositories/workspace_activity_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/dashboard/dashboard_page.dart';
import 'package:velora/screens/home/widgets_home/bottom_bar.dart';
import 'package:velora/screens/home/widgets_home/recent_activity_card.dart';
import 'package:velora/screens/notifications/notification_service.dart';
import 'package:velora/screens/notifications/notifications_page.dart';
import 'package:velora/screens/suggestions/business_insights_page.dart';
import 'suggestions_page_fixture.dart';
import 'dashboard_test_fakes.dart';
import 'home_saved_recipes_injection_test.dart' show E8SavedFixture, e8Session;

BusinessInsightsService _shortcutInsights(WorkspaceSession session) =>
    BusinessInsightsService(
      workspace: session,
      currentWorkspace: () => session,
      transport: BusinessInsightsTransport(
        origin: Uri.parse('https://insights.example.test'),
        freshToken: () async => 'fixture-token',
        requireCurrent: () {},
        client: MockClient(
          (_) async => http.Response(
            '{"error":"unavailable"}',
            503,
            headers: {'content-type': 'application/json'},
          ),
        ),
      ),
    );

class _RouteObserver extends NavigatorObserver {
  Route<dynamic>? latest;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      latest = route;
}

class _RefreshInventorySource implements WorkspaceInventoryDataSource {
  final changes =
      StreamController<List<WorkspaceInventoryDocument>>.broadcast();

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) =>
      changes.stream;

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) async =>
      const [];
}

class _DiscoverInventorySource implements WorkspaceInventoryDataSource {
  final paths = <String>[];

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) {
    paths.add(path);
    return Stream.value(const []);
  }

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) =>
      throw UnimplementedError();
}

Widget app(Widget child, {double scale = 1, NavigatorObserver? observer}) =>
    MaterialApp(
      theme: AppTheme.light,
      navigatorObservers: [?observer],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: child,
    );

void main() {
  test(
    'V46 preparation preference uses expiry only after exact demand ties',
    () {
      BusinessDemandForecast forecast(
        String id,
        double tomorrow,
        double later,
      ) => BusinessDemandForecast(
        menuId: id,
        menuName: id,
        model: 'moving-average',
        observations: 14,
        validationObservations: 3,
        mae: 0,
        rmse: 0,
        mape: null,
        daily: {'2027-01-01': tomorrow, '2027-01-02': later},
      );
      const target = '2027-01-01';
      int compare(
        BusinessDemandForecast a,
        BusinessDemandForecast b, {
        bool near = true,
      }) => comparePreparationEvidence(
        a,
        b,
        target,
        aNearExpiry: near,
        bNearExpiry: false,
      );
      final ordinary = forecast('a', 10, 10);
      expect(compare(forecast('z', 9, 10), ordinary), greaterThan(0));
      expect(compare(forecast('z', 9, 11), ordinary), greaterThan(0));
      expect(compare(forecast('z', 10, 10), ordinary), lessThan(0));
      expect(
        compare(forecast('z', 10, 10), ordinary, near: false),
        greaterThan(0),
      );
    },
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final tablet in [false, true]) {
    testWidgets(
      'V46-R1 evidence and stock-backed promotion on ${tablet ? 'Malay tablet' : 'English phone'}',
      (tester) async {
        await tester.runAsync(() async {
          final loader = FontLoader('Plus Jakarta Sans');
          for (final weight in ['Regular', 'Medium', 'SemiBold']) {
            loader.addFont(
              rootBundle.load(
                'assets/fonts/plus_jakarta_sans/PlusJakartaSans-$weight.ttf',
              ),
            );
          }
          await loader.load();
        });
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = tablet
            ? const Size(1024, 900)
            : const Size(393, 852);
        addTearDown(tester.view.reset);
        final session = e8Session(
          role: tablet ? CafeRole.staff : CafeRole.owner,
        );
        final today = DateTime.parse(
          '${malaysiaBusinessDate(DateTime.now())}T00:00:00Z',
        );
        final target = today
            .add(const Duration(days: 1))
            .toIso8601String()
            .substring(0, 10);
        final firestore = dashboardFirestore();
        Future<void> mount({
          required bool withSales,
          bool complete = true,
          String forecastCase = '',
        }) async {
          final inventory = WorkspaceInventoryRepository(
            session: session,
            dataSource: DashboardInventorySource(
              Stream.value([
                for (final (id, name, quantity) in [
                  ('ready-stock', 'Rice', 2000),
                  ('low-stock', 'Flour', 0),
                  if (forecastCase == 'archived')
                    ('archived-stock', 'Archived rice', 9000),
                ])
                  WorkspaceInventoryDocument(
                    id: id,
                    data: {
                      'name': name,
                      'category': 'Dry',
                      'quantity': quantity,
                      'unit': 'g',
                      'expiryDate': DateTime.utc(2099),
                      'imageUrl': '',
                      'createdAt': DateTime.utc(2026),
                      if (id == 'archived-stock') ...{
                        'lifecycleState': 'archived',
                        'archivedAt': DateTime.utc(2026),
                        'archivedBy': session.ownerUid,
                      },
                    },
                  ),
              ]),
            ),
          );

          final service = BusinessInsightsService(
            workspace: session,
            currentWorkspace: () => session,
            transport: BusinessInsightsTransport(
              origin: Uri.https('dashboard.invalid', ''),
              freshToken: () async => 'fixture',
              requireCurrent: () {},
              client: MockClient((request) async {
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                final menuRead = request.url.path == '/workspace-menu/list';
                expect(body['expectedCafeId'], session.cafeId);
                expect(
                  body['expectedMembershipGeneration'],
                  session.membershipGeneration,
                );
                if (!menuRead) {
                  expect(request.url.path, '/business-insights/read');
                }
                final history = <Map<String, Object?>>[];
                if (!menuRead && forecastCase.isNotEmpty) {
                  for (var offset = 1; offset <= 14; offset++) {
                    final date = today
                        .subtract(Duration(days: offset))
                        .toIso8601String()
                        .substring(0, 10);
                    if (!date.startsWith('${body['month']}-')) continue;
                    for (final (id, name, quantity, series) in [
                      ('ready', 'Ready Menu', 30, 0),
                      if (forecastCase == 'archived')
                        ('archived', 'Archived Menu', 45, 1),
                    ]) {
                      history.add({
                        'eventId': (offset + series * 100)
                            .toRadixString(16)
                            .padLeft(64, '0'),
                        'menuId': id,
                        'menuName': name,
                        'quantity': quantity,
                        'businessDate': date,
                        'revenueSen': quantity * 500,
                        'type': 'sale',
                        'originalEventId': null,
                      });
                    }
                  }
                }
                return http.Response(
                  jsonEncode({
                    'schemaVersion': 1,
                    'cafeId': session.cafeId,
                    if (menuRead)
                      'menus': [
                        for (final (id, name, item) in [
                          ('unready', 'Top Menu', 'low-stock'),
                          (
                            'ready',
                            'Ready Menu',
                            forecastCase == 'missing'
                                ? 'missing-stock'
                                : 'ready-stock',
                          ),
                          if (forecastCase == 'archived')
                            ('archived', 'Archived Menu', 'archived-stock'),
                        ])
                          {
                            'menuId': id,
                            'menuName': name,
                            'cafeId': session.cafeId,
                            'configuration': 'registered',
                            'state': 'active',
                            'servingYield': 2,
                            'version': 1,
                            'sellingPriceSen': 500,
                            'ingredientRequirements': [
                              {
                                'itemId': item,
                                'unit':
                                    forecastCase == 'unusable' && id == 'ready'
                                    ? 'ml'
                                    : 'g',
                                'quantity': '100',
                              },
                            ],
                          },
                      ]
                    else ...{
                      'month': body['month'],
                      'coverage': {
                        'salesComplete': complete,
                        'movementsComplete': true,
                        'receiptsComplete': true,
                        'unmatchedRecipeMovements': 0,
                      },
                      'inventory': {'items': []},
                      if (complete) ...{
                        'salesHistory': history,
                        'sales': {
                          'totals': {
                            'quantity': withSales ? 7 : 0,
                            'revenueSen': withSales ? 700000 : 0,
                          },
                          'daily': [
                            if (withSales &&
                                body['month'] ==
                                    today.toIso8601String().substring(0, 7))
                              {
                                'date': today.toIso8601String().substring(
                                  0,
                                  10,
                                ),
                                'revenueSen': 700000,
                              },
                          ],
                          'slowMoving': [],
                          'bestSelling': [
                            if (withSales) ...[
                              {'menuId': 'unready', 'quantity': 20},
                              {'menuId': 'ready', 'quantity': 5},
                            ],
                          ],
                        },
                      },
                    },
                  }),
                  200,
                  headers: {'content-type': 'application/json'},
                );
              }),
            ),
          );
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(tablet ? 'ms' : 'en'),
              supportedLocales: const [Locale('en'), Locale('ms')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: tablet ? AppTheme.dark : AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.2)),
                child: child!,
              ),
              home: DashboardPage(
                key: ValueKey((withSales, complete, forecastCase)),
                workspaceSession: session,
                firestore: firestore,
                inventoryRepository: inventory,
                businessInsightsService: service,
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> visible(String text) async {
          final label = find.textContaining(text);
          await tester.scrollUntilVisible(label, 120);
          expect(label, findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        await mount(withSales: false);
        final overview = find.byKey(
          const ValueKey('dashboard-business-overview'),
        );
        expect(
          find.descendant(of: overview, matching: find.text(businessMoneyLabel(0))),
          findsOneWidget,
        );
        expect(
          find.descendant(of: overview, matching: find.text('-')),
          tablet ? findsNothing : findsOneWidget,
        );
        expect(
          find.descendant(of: overview, matching: find.byType(Card)),
          findsNothing,
        );
        final recommendations = find.descendant(
          of: find.byKey(const ValueKey('dashboard-recommendations')),
          matching: find.byType(Card),
        );
        await tester.scrollUntilVisible(recommendations.first, 100);
        expect(recommendations, findsNWidgets(4));
        final firstSize = tester.getSize(recommendations.first);
        final outline = tablet
            ? AppTheme.dark.colorScheme.outline
            : const Color(0xFFAEB7B7);
        void checkOutline(ShapeBorder? shape) {
          final side = (shape! as RoundedRectangleBorder).side;
          expect(side.width, 1);
          expect(side.color, outline);
        }

        checkOutline(tester.widget<Card>(overview).shape);
        for (final card in tester.widgetList<Card>(recommendations)) {
          checkOutline(card.shape);
        }
        for (final key in [
          'total-count',
          'active-menu-count',
          'low-stock-count',
        ]) {
          final material = tester
              .widgetList<Material>(
                find.ancestor(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(Material),
                ),
              )
              .firstWhere(
                (material) => material.shape is RoundedRectangleBorder,
              );
          checkOutline(material.shape);
        }

        debugPrint(
          "Recommendation geometry tablet=$tablet height=${firstSize.height} gap=${tester.getTopLeft(find.byKey(const ValueKey('dashboard-recommendations'))).dy - tester.getBottomLeft(find.widgetWithText(TextButton, tablet ? 'Lihat ramalan' : 'View Forecast')).dy}",
        );
        expect(firstSize.height, lessThanOrEqualTo(tablet ? 117 : 145));
        final heading = find.text(
          tablet ? 'Cadangan untuk anda' : 'Recommended for You',
        );
        final forecast = find.widgetWithText(
          TextButton,
          tablet ? 'Lihat ramalan' : 'View Forecast',
        );
        expect(
          tester.getTopLeft(heading).dy - tester.getBottomLeft(forecast).dy,
          closeTo(12, 0.1),
        );
        for (var i = 1; i < 4; i++) {
          expect(tester.getSize(recommendations.at(i)), firstSize);
        }
        await visible(
          tablet
              ? 'Kelompok sedia. Ramalan tiada.'
              : 'Batch ready. Forecast unavailable.',
        );
        await visible(
          tablet
              ? 'Tiada menu sedia dengan bukti jualan.'
              : 'No sales-backed, ready menu.',
        );
        await visible(
          tablet ? 'Peringatan ambang stok.' : 'Stock threshold reminder.',
        );

        await mount(withSales: true);
        final overviewTitle = find.text(
          tablet ? 'Ringkasan Perniagaan' : 'Business Overview',
        );
        expect(tester.widget<Text>(overviewTitle).maxLines, 1);
        expect(tester.widget<AppBar>(find.byType(AppBar)).toolbarHeight, 48);
        expect(
          find.byKey(const ValueKey('dashboard-sales-chart')),
          findsOneWidget,
        );
        expect(find.text(businessMoneyLabel(700000)), findsOneWidget);
        expect(find.byKey(const ValueKey('revenue-chart')), findsOneWidget);
        final sharedChart = tester.widget<BusinessRevenueChart>(
          find.byKey(const ValueKey('dashboard-sales-chart')),
        );
        expect(sharedChart.framed, isFalse);
        final chartHitArea = find.byKey(const ValueKey('revenue-chart'));
        await tester.ensureVisible(chartHitArea);
        await tester.pumpAndSettle();
        final chartBounds = tester.getRect(chartHitArea);
        final overviewSize = tester.getSize(overview);
        debugPrint(
          'R20 ${tablet ? 'tablet' : 'phone'} '
          'card=${overviewSize.width}x${overviewSize.height} plot=${chartBounds.height}',
        );
        final baselineHeight = tablet ? 408.0 : 430.0;
        expect(overviewSize.width, tablet ? 992.0 : 361.0);
        expect(1 - overviewSize.height / baselineHeight, inInclusiveRange(.19, .25));
        expect(chartBounds.height, lessThan(128));
        for (final button in tester.widgetList<TextButton>(
          find.descendant(of: overview, matching: find.byType(TextButton)),
        )) {
          expect(tester.getSize(find.byWidget(button)).height, greaterThanOrEqualTo(48));
        }
        final axisLabels = find.descendant(
          of: overview,
          matching: find.byWidgetPredicate(
            (widget) => widget is Text && RegExp(r'^RM[0-9,]+$').hasMatch(widget.data ?? ''),
          ),
        );
        final axisRects = axisLabels.evaluate().map((element) {
          return tester.getRect(find.byElementPredicate((candidate) => identical(candidate, element)));
        }).toList()..sort((a, b) => a.top.compareTo(b.top));
        expect(axisRects.length, greaterThan(1));
        for (var i = 1; i < axisRects.length; i++) {
          expect(axisRects[i].top, greaterThanOrEqualTo(axisRects[i - 1].bottom - 0.01));
        }
        final recorded = sharedChart.rows.indexWhere(
          (row) => row['revenueSen'] == 700000,
        );
        expect(recorded, greaterThanOrEqualTo(0));
        await tester.tapAt(
          Offset(
            chartBounds.left +
                chartBounds.width * (recorded + .5) / sharedChart.rows.length,
            chartBounds.center.dy,
          ),
        );
        await tester.pump();
        final tooltip = tester.widget<Text>(
          find.byKey(const ValueKey('selected-revenue')),
        );
        expect(tooltip.data, contains(businessMoneyLabel(700000)));

        final portrait = tester.view.physicalSize;
        tester.view.physicalSize = Size(portrait.height, portrait.width);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('selected-revenue')), findsOneWidget);
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = portrait;
        await tester.pumpAndSettle();


        await visible(
          tablet
              ? '5 hidangan jualan bersih'
              : '5 net servings sold this month',
        );
        expect(find.text('Top Menu'), findsNothing);
        expect(
          find.textContaining(
            tablet ? '20 hidangan jualan bersih' : '20 net servings sold',
          ),
          findsNothing,
        );
        expect(
          find.textContaining(
            RegExp(r'discount|diskaun', caseSensitive: false),
          ),
          findsNothing,
        );

        if (!tablet) {
          await mount(withSales: true, forecastCase: 'shortage');
          await visible('Restock 1000 g for $target forecast demand.');
          expect(
            find.textContaining('Stock threshold reminder.'),
            findsNothing,
          );

          await mount(withSales: true, forecastCase: 'missing');
          await visible('Stock threshold reminder.');

          await mount(withSales: true, forecastCase: 'unusable');
          await visible('Stock threshold reminder.');

          await mount(withSales: true, forecastCase: 'archived');
          await visible('Prepare 20 servings tomorrow.');
          expect(find.text('Ready Menu'), findsWidgets);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard-recommendations')),
              matching: find.text('Archived Menu'),
            ),
            findsNothing,
          );
        }

        await mount(withSales: false, complete: false);
        await visible(
          tablet
              ? 'Liputan jualan tidak lengkap.'
              : 'Sales coverage incomplete.',
        );
      },
    );
  }

  testWidgets(
    'Dashboard reads scoped business data once and discards stale workspace results',
    (tester) async {
      final owner = e8Session();
      final staff = WorkspaceSession.fromVerified(
        const CafeWorkspace(
          cafeId: 'other-cafe',
          uid: 'staff-b',
          ownerUid: 'owner-b',
          role: CafeRole.staff,
        ),
      );
      final ownerMonth = Completer<http.Response>();
      final routes = <(String, String)>[];
      final now = DateTime.now();
      final priorMonth = businessForecastPriorMonth(now);
      final currentMonth = malaysiaBusinessDate(now).substring(0, 7);
      final monthReads = <(String, String)>[];
      http.Response monthResponse(String cafeId, String month, int revenue) =>
          http.Response(
            jsonEncode({
              'schemaVersion': 1,
              'cafeId': cafeId,
              'month': month,
              'coverage': {
                'salesComplete': true,
                'movementsComplete': true,
                'receiptsComplete': true,
                'unmatchedRecipeMovements': 0,
              },
              'inventory': {'items': []},
              'sales': {
                'totals': {
                  'quantity': revenue == 0 ? 0 : 1,
                  'revenueSen': revenue,
                },
                'daily': [],
                'bestSelling': [],
                'slowMoving': [],
              },
              'salesHistory': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );

      BusinessInsightsService service(WorkspaceSession session) {
        return BusinessInsightsService(
          workspace: session,
          currentWorkspace: () => session,
          transport: BusinessInsightsTransport(
            client: MockClient((request) async {
              routes.add((session.cafeId, request.url.path));
              if (request.url.path == '/business-insights/read') {
                final month =
                    (jsonDecode(request.body) as Map)['month'] as String;
                monthReads.add((session.cafeId, month));
                if (identical(owner, session) && month == currentMonth) {
                  return ownerMonth.future;
                }
                return monthResponse(session.cafeId, month, 0);
              }
              return http.Response(
                jsonEncode({
                  'schemaVersion': 1,
                  'cafeId': session.cafeId,
                  'menus': [],
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }),
            origin: Uri.https('dashboard.invalid'),
            freshToken: () async => 'synthetic.token',
            requireCurrent: () {},
          ),
        );
      }

      final firestore = dashboardFirestore();
      Widget dashboard(
        WorkspaceSession session,
        BusinessInsightsService insights,
      ) => app(
        DashboardPage(
          workspaceSession: session,
          firestore: firestore,
          inventoryRepository: WorkspaceInventoryRepository(
            session: session,
            dataSource: DashboardInventorySource(Stream.value(const [])),
          ),
          businessInsightsService: insights,
        ),
      );

      await tester.pumpWidget(dashboard(owner, service(owner)));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('active-menu-count')))
            .data,
        '0',
      );
      await tester.scrollUntilVisible(find.text('Loading performance...'), 200);
      expect(routes, [
        (owner.cafeId, '/workspace-menu/list'),
        (owner.cafeId, '/business-insights/read'),
        if (priorMonth != null) (owner.cafeId, '/business-insights/read'),
      ]);

      await tester.pumpWidget(dashboard(staff, service(staff)));
      await tester.pumpAndSettle();
      ownerMonth.complete(monthResponse(owner.cafeId, currentMonth, 99999));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('RM 0.00'), 200);
      expect(find.text('RM 999.99'), findsNothing);
      expect(find.text('Unable to load performance.'), findsNothing);
      expect(routes.where((route) => route.$1 == staff.cafeId), [
        (staff.cafeId, '/workspace-menu/list'),
        (staff.cafeId, '/business-insights/read'),
        if (priorMonth != null) (staff.cafeId, '/business-insights/read'),
      ]);
      expect(monthReads, [
        (owner.cafeId, currentMonth),
        if (priorMonth != null) (owner.cafeId, priorMonth),
        (staff.cafeId, currentMonth),
        if (priorMonth != null) (staff.cafeId, priorMonth),
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Dashboard time-based greeting persists through destination visibility changes',
    (tester) async {
      final secondUser = WorkspaceSession.fromVerified(
        const CafeWorkspace(
          cafeId: 'dashboard-cafe',
          uid: 'staff-b',
          ownerUid: 'owner-a',
          role: CafeRole.staff,
        ),
      );
      final firestore = dashboardFirestore();
      Future<void> show(WorkspaceSession session, String greeting) async {
        final inventory = WorkspaceInventoryRepository(
          session: session,
          dataSource: DashboardInventorySource(Stream.value(const [])),
        );
        final tab = ValueNotifier(0);
        addTearDown(tab.dispose);
        await tester.pumpWidget(
          app(
            ValueListenableBuilder<int>(
              valueListenable: tab,
              child: DashboardPage(
                workspaceSession: session,
                inventoryRepository: inventory,
                firestore: firestore,
              ),
              builder: (context, index, dashboard) => IndexedStack(
                index: index,
                children: [dashboard!, const SizedBox()],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(greeting), findsOneWidget);
        tab.value = 1;
        await tester.pump();
        tab.value = 0;
        await tester.pumpAndSettle();
        expect(find.text(greeting), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }

      await show(
        dashboardSession,
        DashboardContent.greeting(DateTime.now(), null, ms: false),
      );
      await show(
        dashboardSession,
        DashboardContent.greeting(DateTime.now(), null, ms: false),
      );
      await show(
        secondUser,
        DashboardContent.greeting(DateTime.now(), null, ms: false),
      );
      await show(
        secondUser,
        DashboardContent.greeting(DateTime.now(), null, ms: false),
      );
    },
  );

  testWidgets(
    'Dashboard refreshes recent activity after inventory stream changes',
    (tester) async {
      final inventory = _RefreshInventorySource();
      final activity = _ActivitySource();
      final session = dashboardSession;

      addTearDown(inventory.changes.close);

      final inventoryRepository = WorkspaceInventoryRepository(
        session: session,
        dataSource: inventory,
      );
      final activityRepository = WorkspaceActivityRepository(
        session: session,
        dataSource: activity,
      );

      final firestore = dashboardFirestore();

      Widget screen() => app(
        DashboardPage(
          workspaceSession: session,
          inventoryRepository: inventoryRepository,
          activityRepository: activityRepository,
          firestore: firestore,
        ),
      );

      await tester.pumpWidget(screen());
      await tester.pump();

      inventory.changes.add(const []);
      await tester.pump();
      await tester.pump();

      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dashboard-greeting')), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Recent Activity'), 250);

      expect(activity.paths, hasLength(1));

      activity.pending.removeAt(0).complete([_activityDocument('before', 1)]);

      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('recent-before')), findsOneWidget);

      // Ordinary widget rebuild must not issue another activity query.
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();
      expect(activity.paths, hasLength(1));

      // A subsequent verified inventory emission must refresh the card.
      inventory.changes.add(const []);
      await tester.pump();
      await tester.pump();

      expect(activity.paths, hasLength(2));

      activity.pending.removeAt(0).complete([_activityDocument('after', 2)]);

      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('recent-after')), findsOneWidget);
      expect(find.byKey(const ValueKey('recent-before')), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('dashboard-greeting')),
        -200,
      );
      expect(find.byKey(const ValueKey('dashboard-greeting')), findsOneWidget);
      expect(activity.paths, [
        'cafes/dashboard-cafe/activities',
        'cafes/dashboard-cafe/activities',
      ]);
      expect(activity.cursors, [null, null]);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('Dashboard badge follows the shared inbox and new alerts', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 12, 12);
    final docs = [
      WorkspaceInventoryDocument(
        id: 'milk',
        data: {
          'name': 'Milk',
          'category': 'General',
          'quantity': 2,
          'unit': 'L',
          'createdAt': now,
          'expiryDate': now.add(const Duration(days: 2)),
        },
      ),
    ];
    final inventory = dashboardInventoryRepository(
      stream: Stream.multi((controller) {
        controller.add(docs);
        controller.close();
      }),
    );
    final service = NotificationService(
      session: dashboardSession,
      isCurrent: () => true,
      now: () => now,
    );
    addTearDown(service.dispose);
    final item = InventoryItem.fromMap(docs.single.id, docs.single.data);
    await service.observe([item]);
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => DashboardPage(
            workspaceSession: dashboardSession,
            inventoryRepository: inventory,
            notifications: service,
            firestore: dashboardFirestore(),
            onAlertTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => NotificationsPage(
                  workspaceSession: dashboardSession,
                  repository: inventory,
                  notifications: service,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final badge = find.byKey(const ValueKey('notification-unread-badge'));
    expect((tester.widget<Badge>(badge).label as Text).data, '2');
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('2 unread'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(find.text('0 unread'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);
    await service.observe([item]);
    await tester.pump();
    expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);
    final out = InventoryItem.fromMap(docs.single.id, {
      ...docs.single.data,
      'quantity': 0,
    });
    await service.observe([out]);
    await tester.pump();
    expect(tester.widget<Badge>(badge).isLabelVisible, isTrue);
    expect((tester.widget<Badge>(badge).label as Text).data, '1');
  });

  for (final replacement in ['repository', 'workspace']) {
    testWidgets(
      'Insights route closes on $replacement replacement without popping unrelated routes',
      (tester) async {
        var session = e8Session();
        final first = E8SavedFixture(session);
        final next = E8SavedFixture(session);
        var saved = first.repository;
        var insightsService = _shortcutInsights(session);
        final source = _DiscoverInventorySource();
        var inventory = WorkspaceInventoryRepository(
          session: session,
          dataSource: source,
        );
        final db = dashboardFirestore();
        final observer = _RouteObserver();
        late StateSetter update;
        await tester.pumpWidget(
          app(
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return DashboardPage(
                  workspaceSession: session,
                  inventoryRepository: inventory,
                  savedRecipesRepository: saved,
                  businessInsightsService: insightsService,
                  firestore: db,
                );
              },
            ),
            observer: observer,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('AI Tips'), findsNothing);
        await tester.scrollUntilVisible(
          find.widgetWithText(TextButton, 'View All'),
          150,
        );
        await tester.ensureVisible(find.widgetWithText(TextButton, 'View All'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'View All'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<BusinessInsightsPage>(find.byType(BusinessInsightsPage))
              .savedRecipes,
          same(first.repository),
        );
        expect(
          find.byKey(const ValueKey('discover-saved-recipes')),
          findsNothing,
        );
        expect(first.operations, isEmpty);
        final outer = observer.latest!.navigator!;
        outer.push<void>(
          MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('Unrelated route')),
          ),
        );
        await tester.pumpAndSettle();
        final watches = source.paths.length;
        update(() {
          if (replacement == 'repository') {
            saved = next.repository;
          } else {
            session = e8Session();
            insightsService = _shortcutInsights(session);
            inventory = WorkspaceInventoryRepository(
              session: session,
              dataSource: _DiscoverInventorySource(),
            );
          }
        });
        await tester.pumpAndSettle();
        expect(find.text('Unrelated route'), findsOneWidget);
        outer.pop();
        await tester.pumpAndSettle();
        expect(find.byType(SuggestionsPage), findsNothing);
        expect(find.text('Shared workspace library'), findsNothing);
        if (replacement == 'repository') {
          expect(source.paths.length, watches);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await first.repository.list(mode: 'active', limit: 20);
        expect(first.reconciles + next.reconciles, 0);
        await first.close();
        await next.close();
      },
    );
  }
  for (final entry in <String?, String>{
    'ariff sofi': 'ariff sofi',
    'Nur Aisyah Ahmad': 'Nur Aisyah Ahmad',
    '  ariff sofi  ': 'ariff sofi',
    '': 'Welcome back',
    '   ': 'Welcome back',
    null: 'Welcome back',
  }.entries) {
    testWidgets(
      'Dashboard greeting preserves full name or fallback: ${entry.key}',
      (tester) async {
        await tester.pumpWidget(app(DashboardGreeting(firstName: entry.key)));
        if (entry.value == 'Welcome back') {
          expect(find.text(entry.value), findsOneWidget);
        } else {
          expect(find.text('Welcome back, ${entry.value}.'), findsOneWidget);
        }
        if (entry.value == 'ariff sofi') {
          expect(find.text('ariff'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Loading and failed inventory stay readable at compact size and 2x text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final stream = StreamController<List<WorkspaceInventoryDocument>>();
      final db = dashboardFirestore();
      await tester.pumpWidget(
        app(
          DashboardPage(
            workspaceSession: dashboardSession,
            inventoryRepository: dashboardInventoryRepository(
              stream: stream.stream,
            ),
            firestore: db,
            onCheckNotifications: () {},
          ),
          scale: 2,
        ),
      );
      expect(find.byKey(const ValueKey('dashboard-loading')), findsOneWidget);
      stream.addError(StateError('offline'));
      await tester.pump();
      expect(find.text('Inventory unavailable'), findsOneWidget);
      expect(find.byKey(const ValueKey('total-count')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      unawaited(stream.close());
    },
  );
  testWidgets('Scoped inventory uses the shared low-stock threshold', (
    tester,
  ) async {
    final db = dashboardFirestore();
    await tester.pumpWidget(
      app(
        DashboardPage(
          workspaceSession: dashboardSession,
          inventoryRepository: dashboardInventoryRepository(),
          firestore: db,
          onCheckNotifications: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('total-count'))).data,
      '6',
    );
    expect(find.byKey(const ValueKey('near-expiry-count')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('low-stock-count'))).data,
      '4',
    );
    expect(find.byKey(const ValueKey('out-of-stock-count')), findsNothing);
    expect(find.textContaining(RegExp(r'\b1 expired\b')), findsNothing);
    await tester.scrollUntilVisible(find.text('Recent Activity'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Recent activity cannot load right now.'), findsOneWidget);
    final query = db.collections['inventory_records']!;
    expect(query.calls, isEmpty);
  });

  testWidgets(
    'dashboard uses server snapshots for stock changes and clears on denial',
    (tester) async {
      final updates = StreamController<List<WorkspaceInventoryDocument>>();
      final source = DashboardInventorySource(updates.stream);
      addTearDown(updates.close);
      final selected = <StockAttention>[];

      WorkspaceInventoryDocument item(
        String id,
        int quantity, {
        bool archived = false,
      }) => WorkspaceInventoryDocument(
        id: id,
        data: {
          'name': id,
          'category': 'General',
          'quantity': quantity,
          'unit': 'pcs',
          'expiryDate': DateTime.utc(2030),
          'createdAt': DateTime.utc(2026),
          if (archived) ...{
            'lifecycleState': 'archived',
            'archivedAt': DateTime.utc(2026),
            'archivedBy': dashboardSession.uid,
          },
        },
      );
      Future<void> check(
        List<WorkspaceInventoryDocument> documents,
        List<int> expected,
      ) async {
        updates.add(documents);
        await tester.pump();
        expect([
          for (final key in ['total-count', 'low-stock-count'])
            int.parse(tester.widget<Text>(find.byKey(ValueKey(key))).data!),
        ], expected.take(2).toList());
      }

      await tester.pumpWidget(
        app(
          DashboardPage(
            workspaceSession: dashboardSession,
            inventoryRepository: WorkspaceInventoryRepository(
              session: dashboardSession,
              dataSource: source,
            ),
            firestore: dashboardFirestore(),
            onStockAlertTap: selected.add,
          ),
        ),
      );
      final normal = item('normal', 6);
      await check([normal], [1, 0, 0]);
      await check([normal, item('tracked', 5)], [2, 1, 0]);
      await check([normal, item('tracked', 0)], [2, 0, 1]);
      expect(find.byKey(const ValueKey('out-of-stock-count')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('low-stock-count')));
      expect(selected, [StockAttention.lowStock]);
      await check([normal, item('tracked', 0, archived: true)], [1, 0, 0]);
      await check([normal, item('tracked', 0)], [2, 0, 1]);
      await check([normal, item('tracked', 6)], [2, 0, 0]);
      expect(source.watchedPath, 'cafes/dashboard-cafe/inventory');
      updates.addError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      await tester.pump();
      expect(find.text('Inventory unavailable'), findsOneWidget);
      expect(find.byKey(const ValueKey('low-stock-count')), findsNothing);
      expect(find.byKey(const ValueKey('total-count')), findsNothing);
    },
  );

  testWidgets(
    'Staff Dashboard shows verified identity and uses its business ID',
    (tester) async {
      final session = WorkspaceSession.fromVerified(
        const CafeWorkspace(
          cafeId: 'dashboard-cafe',
          uid: 'staff-a',
          ownerUid: 'owner-a',
          role: CafeRole.staff,
          businessName: 'Bakery Faris',
          businessType: 'Bakery',
        ),
      );
      final source = DashboardInventorySource(
        Stream.value([
          WorkspaceInventoryDocument(
            id: 'milk-a',
            data: {
              'name': 'Milk',
              'category': 'Dairy',
              'quantity': 2,
              'unit': 'L',
              'expiryDate': DateTime.now().add(const Duration(days: 2)),
              'imageUrl': '',
              'createdAt': DateTime.now(),
            },
          ),
        ]),
      );
      final repository = WorkspaceInventoryRepository(
        session: session,
        dataSource: source,
      );

      await tester.pumpWidget(
        app(
          DashboardPage(
            workspaceSession: session,
            inventoryRepository: repository,
            firestore: dashboardFirestore(),
            onCheckNotifications: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(source.watchedPath, 'cafes/dashboard-cafe/inventory');
      expect(find.text('Bakery Faris'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('total-count'))).data,
        '1',
      );
    },
  );

  testWidgets('AI shortcut opens Insights with the original verified context', (
    tester,
  ) async {
    final source = _DiscoverInventorySource();
    final repository = WorkspaceInventoryRepository(
      session: dashboardSession,
      dataSource: source,
    );
    final observer = _RouteObserver();
    await tester.pumpWidget(
      app(
        DashboardPage(
          workspaceSession: dashboardSession,
          businessInsightsService: _shortcutInsights(dashboardSession),
          inventoryRepository: repository,
          firestore: dashboardFirestore(),
          onCheckNotifications: () {},
        ),
        observer: observer,
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(TextButton, 'View All'),
      150,
    );
    await tester.ensureVisible(find.widgetWithText(TextButton, 'View All'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'View All'));
    await tester.pumpAndSettle();
    final destination = tester.widget<BusinessInsightsPage>(
      find.byType(BusinessInsightsPage),
    );
    expect(destination.service.workspace, same(dashboardSession));
    expect(destination.mainDestination, isTrue);
    expect(find.byType(SuggestionsPage), findsNothing);
    expect(find.text('Generate Recipes'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final invalidated in [false, true]) {
    testWidgets(
      'AI shortcut rejects ${invalidated ? 'invalidated' : 'mismatched'} context',
      (tester) async {
        final session = WorkspaceSession.fromVerified(
          const CafeWorkspace(
            cafeId: 'dashboard-cafe',
            uid: 'owner-a',
            ownerUid: 'owner-a',
            role: CafeRole.owner,
          ),
        );
        final source = DashboardInventorySource(Stream.value(const []));
        final repository = WorkspaceInventoryRepository(
          session: invalidated ? session : dashboardSession,
          dataSource: source,
        );
        final observer = _RouteObserver();
        await tester.pumpWidget(
          app(
            DashboardPage(
              workspaceSession: session,
              inventoryRepository: repository,
              firestore: dashboardFirestore(),
            ),
            observer: observer,
          ),
        );
        await tester.pumpAndSettle();
        final initialRoute = observer.latest;
        if (!invalidated) {
          expect(source.watchedPath, isNull);
          expect(find.text('Inventory unavailable'), findsOneWidget);
          expect(find.byKey(const ValueKey('total-count')), findsNothing);
          expect(find.byType(SuggestionsPage), findsNothing);
          return;
        }
        await tester.scrollUntilVisible(
          find.widgetWithText(TextButton, 'View All'),
          150,
        );
        await tester.ensureVisible(find.widgetWithText(TextButton, 'View All'));
        await tester.pumpAndSettle();
        session.invalidate();
        await tester.tap(find.widgetWithText(TextButton, 'View All'));
        await tester.pumpAndSettle();
        expect(observer.latest, same(initialRoute));
        expect(find.byType(SuggestionsPage), findsNothing);
        expect(
          find.text('Workspace access could not be verified.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('inventory, add and alerts use the trusted Home callbacks', (
    tester,
  ) async {
    var menuTaps = 0;
    var inventoryTaps = 0;
    var alertTaps = 0;
    var activityTaps = 0;
    await tester.pumpWidget(
      app(
        DashboardPage(
          workspaceSession: dashboardSession,
          inventoryRepository: dashboardInventoryRepository(),
          firestore: dashboardFirestore(),
          onCheckNotifications: () {},
          onMenuTap: () => menuTaps++,
          onInventoryTap: () => inventoryTaps++,
          onAlertTap: () => alertTaps++,
          onActivityTap: () => activityTaps++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inventory'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('total-count')));
    await tester.tap(find.byKey(const ValueKey('active-menu-count')));
    await tester.tap(find.byKey(const ValueKey('low-stock-count')));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('open-activity')),
      250,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('open-activity')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-activity')));

    expect(menuTaps, 1);
    expect(inventoryTaps, 1);
    expect(alertTaps, 1);
    expect(activityTaps, 1);
  });

  for (final width in [320.0, 393.0, 768.0, 1280.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'Dashboard and navigation fit width $width at text scale $scale',
        (tester) async {
          tester.view.physicalSize = Size(width, width == 320 ? 568 : 852);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final taps = <int>[];
          await tester.pumpWidget(
            app(
              Scaffold(
                body: DashboardPage(
                  workspaceSession: dashboardSession,
                  inventoryRepository: dashboardInventoryRepository(),
                  firestore: dashboardFirestore(),
                  onCheckNotifications: () {},
                ),
                bottomNavigationBar: VeloraBottomBar(
                  currentIndex: 0,
                  onTap: taps.add,
                ),
              ),
              scale: scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.scrollUntilVisible(find.text('Recent Activity'), 250);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          for (final label in ['Home', 'Inventory', 'Insights', 'Account']) {
            await tester.tap(
              find.descendant(
                of: find.byType(VeloraBottomBar),
                matching: find.text(label),
              ),
            );
          }
          expect(find.bySemanticsLabel('Add Item'), findsNothing);
          expect(taps, [0, 1, 2, 3]);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'Recent Activity loads an empty scoped first page and retries errors',
    (tester) async {
      final source = _ActivitySource();
      final session = _activitySession();
      final repository = WorkspaceActivityRepository(
        session: session,
        dataSource: source,
      );
      await tester.pumpWidget(
        app(
          Scaffold(
            body: RecentActivityCard(
              workspaceSession: session,
              activityRepository: repository,
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('recent-activity-loading')),
        findsOneWidget,
      );
      expect(source.paths, ['cafes/dashboard-cafe/activities']);
      source.pending.removeAt(0).completeError(StateError('private error'));
      await tester.pumpAndSettle();
      expect(
        find.text('Recent activity cannot load right now.'),
        findsOneWidget,
      );
      expect(find.textContaining('private error'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      source.pending.removeAt(0).complete([]);
      await tester.pumpAndSettle();
      expect(find.text('No activity yet'), findsOneWidget);
      expect(source.paths.length, 2);
    },
  );

  testWidgets('Recent Activity recovers once from a temporary server failure', (tester) async {
    final source = _ActivitySource();
    final session = _activitySession();
    final repository = WorkspaceActivityRepository(session: session, dataSource: source);
    await tester.pumpWidget(app(Scaffold(body: RecentActivityCard(
      workspaceSession: session, activityRepository: repository,
    ))));
    expect(source.paths, hasLength(1));
    source.pending.removeAt(0).completeError(
      FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(source.paths, hasLength(2));
    source.pending.removeAt(0).complete([_activityDocument('recovered', 1)]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-recovered')), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(source.paths, hasLength(2));
  });

  testWidgets('Recent Activity waits for verification and uses no reads while offline',
      (tester) async {
    final source = _ActivitySource();
    final session = _activitySession()..suspendAuthority(verifying: true);
    final repository = WorkspaceActivityRepository(session: session, dataSource: source);
    Widget card() => app(Scaffold(body: RecentActivityCard(
      workspaceSession: session, activityRepository: repository,
    )));
    await tester.pumpWidget(card());
    expect(source.paths, isEmpty);
    expect(find.text('Recent activity cannot load right now.'), findsNothing);
    session.markAuthorityUnavailable();
    await tester.pumpWidget(card());
    await tester.pumpAndSettle();
    expect(source.paths, isEmpty);
    session.resumeAuthority();
    await tester.pumpWidget(card());
    expect(source.paths, hasLength(1));
    source.pending.removeAt(0).complete([_activityDocument('verified', 1)]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-verified')), findsOneWidget);
  });

  testWidgets('Recent Activity coalesces overlapping silent refreshes', (tester) async {
    final source = _ActivitySource();
    final session = _activitySession();
    final repository = WorkspaceActivityRepository(session: session, dataSource: source);
    Widget card(int revision) => app(Scaffold(body: RecentActivityCard(
      workspaceSession: session, activityRepository: repository,
      refreshRevision: revision,
    )));
    await tester.pumpWidget(card(0));
    source.pending.removeAt(0).complete([_activityDocument('retained', 1)]);
    await tester.pumpAndSettle();
    await tester.pumpWidget(card(1));
    await tester.pumpWidget(card(2));
    await tester.pumpWidget(card(3));
    expect(source.paths, hasLength(2));
    expect(find.byKey(const ValueKey('recent-retained')), findsOneWidget);
    source.pending.removeAt(0).complete([_activityDocument('interim', 2)]);
    await tester.pumpAndSettle();
    expect(source.paths, hasLength(3));
    source.pending.removeAt(0).complete([_activityDocument('latest', 3)]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-latest')), findsOneWidget);
    expect(source.paths, hasLength(3));
  });

  testWidgets('Recent Activity leaves manual Retry after one failed recovery', (tester) async {
    final source = _ActivitySource();
    final session = _activitySession();
    await tester.pumpWidget(app(Scaffold(body: RecentActivityCard(
      workspaceSession: session,
      activityRepository: WorkspaceActivityRepository(session: session, dataSource: source),
    ))));
    for (var attempt = 0; attempt < 2; attempt++) {
      source.pending.removeAt(0).completeError(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(source.paths, hasLength(2));
    await tester.tap(find.text('Retry'));
    await tester.pump();
    source.pending.removeAt(0).complete([]);
    await tester.pumpAndSettle();
    expect(find.text('No activity yet'), findsOneWidget);
    expect(source.paths, hasLength(3));
  });

  testWidgets('Dashboard injects canonical activity without global reads', (
    tester,
  ) async {
    final source = _ActivitySource();
    await tester.pumpWidget(
      app(
        DashboardPage(
          workspaceSession: dashboardSession,
          inventoryRepository: dashboardInventoryRepository(),
          firestore: dashboardFirestore(),
          activityRepository: WorkspaceActivityRepository(
            session: dashboardSession,
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(find.text('Recent Activity'), 250);
    source.pending.removeAt(0).complete([_activityDocument('created', 1)]);
    await tester.pumpAndSettle();
    final createdRow = find.byKey(const ValueKey('recent-created'));

    await tester.ensureVisible(createdRow);
    await tester.pumpAndSettle();

    expect(createdRow, findsOneWidget);

    expect(
      find.descendant(of: createdRow, matching: find.text('Milk created')),
      findsOneWidget,
    );
    expect(source.paths, ['cafes/dashboard-cafe/activities']);
    expect(source.limits, [20]);
    expect(source.descending, [true]);
    expect(source.cursors, [null]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('canonical events sort newest first and display at most five', (
    tester,
  ) async {
    final source = _ActivitySource()
      ..inventoryItem = {
        'cafeId': 'dashboard-cafe',
        'name': 'Archived Oat Milk',
        'category': 'Dairy',
        'quantity': 0,
        'unit': 'L',
        'createdAt': DateTime.utc(2025),
        'expiryDate': DateTime.utc(2026, 2),
        'lifecycleState': 'archived',
        'archivedAt': DateTime.utc(2026),
        'archivedBy': 'owner-a',
      };
    final session = _activitySession();
    await tester.pumpWidget(
      app(
        Scaffold(
          body: SingleChildScrollView(
            child: RecentActivityCard(
              workspaceSession: session,
              activityRepository: WorkspaceActivityRepository(
                session: session,
                dataSource: source,
              ),
            ),
          ),
        ),
      ),
    );
    final types = [
      'inventory_created',
      'inventory_updated',
      'inventory_update_noop',
      'inventory_stock_adjusted',
      'inventory_archived',
      'inventory_restored',
    ];
    source.pending
        .removeAt(0)
        .complete(
          List.generate(
            25,
            (i) => _activityDocument(
              '$i',
              i,
              type: types[i % types.length],
              hasItemName: i != 21 && i != 22,
            ),
          ),
        );
    await tester.pumpAndSettle();
    final rows = tester
        .widgetList<Container>(
          find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith('recent-'),
          ),
        )
        .toList();
    expect(rows.length, 5);
    expect(rows.first.key, const ValueKey('recent-24'));
    expect(rows.last.key, const ValueKey('recent-20'));
    for (final title in [
      'Item Added',
      'Update Checked',
      'Stock Out',
      'Item Removed',
      'Item Restored',
    ]) {
      expect(find.text(title), findsWidgets);
    }
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    expect(find.text('Archived Oat Milk'), findsNWidgets(2));
    expect(source.inventoryPaths, ['cafes/dashboard-cafe/inventory/item-a']);
    expect(source.paths.length, 1);
    expect(find.text('Load More'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final replacement in ['account', 'workspace', 'generation']) {
    testWidgets(
      '$replacement replacement suppresses late results and clears rendered activity',
      (tester) async {
        final source = _ActivitySource();
        final first = _activitySession();
        Widget card(WorkspaceSession session) => app(
          Scaffold(
            body: RecentActivityCard(
              workspaceSession: session,
              activityRepository: WorkspaceActivityRepository(
                session: session,
                dataSource: source,
              ),
            ),
          ),
        );
        await tester.pumpWidget(card(first));
        final late = source.pending.removeAt(0);
        final second = _activitySession(
          cafe: replacement == 'workspace' ? 'other-cafe' : 'dashboard-cafe',
          uid: replacement == 'account' ? 'other-user' : 'owner-a',
          generation: replacement == 'generation' ? 2 : 1,
        );
        await tester.pumpWidget(card(second));
        source.pending.removeAt(0).complete([
          _activityDocument('fresh', 2, cafe: second.cafeId),
        ]);
        await tester.pumpAndSettle();
        late.complete([_activityDocument('stale', 1)]);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('recent-fresh')), findsOneWidget);
        expect(find.byKey(const ValueKey('recent-stale')), findsNothing);
        await tester.pumpWidget(card(_activitySession()));
        expect(find.byKey(const ValueKey('recent-fresh')), findsNothing);
        source.pending.removeAt(0).complete([]);
        await tester.pumpAndSettle();
      },
    );
  }

  for (final populated in [false, true]) {
    testWidgets(
      'invalidated session rejects ${populated ? 'rendered' : 'pending'} activity',
      (tester) async {
        final source = _ActivitySource();
        final session = _activitySession();
        final repository = WorkspaceActivityRepository(
          session: session,
          dataSource: source,
        );
        Widget card() => app(
          Scaffold(
            body: RecentActivityCard(
              workspaceSession: session,
              activityRepository: repository,
            ),
          ),
        );
        await tester.pumpWidget(card());
        final pending = source.pending.removeAt(0);
        if (populated) {
          pending.complete([_activityDocument('old', 1)]);
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('recent-old')), findsOneWidget);
        }
        session.invalidate();
        if (!populated) pending.complete([_activityDocument('old', 1)]);
        await tester.pumpWidget(card());
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('recent-old')), findsNothing);
        expect(
          find.text('Recent activity cannot load right now.'),
          findsOneWidget,
        );
        expect(find.text('Retry'), findsNothing);
      },
    );
  }

  testWidgets(
    'Dashboard session replacement rebinds repositories and discards its old card',
    (tester) async {
      final source = _ActivitySource();
      Widget dashboard(WorkspaceSession session) => app(
        DashboardPage(
          workspaceSession: session,
          inventoryRepository: WorkspaceInventoryRepository(
            session: session,
            dataSource: DashboardInventorySource(Stream.value(const [])),
          ),
          activityRepository: WorkspaceActivityRepository(
            session: session,
            dataSource: source,
          ),
          firestore: dashboardFirestore(),
        ),
      );
      await tester.pumpWidget(dashboard(_activitySession()));
      await tester.pump();
      await tester.pump();
      await tester.scrollUntilVisible(find.text('Recent Activity'), 250);
      final late = source.pending.removeAt(0);
      await tester.pumpWidget(
        dashboard(_activitySession(cafe: 'other-cafe', uid: 'other-user')),
      );
      await tester.pump();
      await tester.pump();
      await tester.scrollUntilVisible(find.text('Recent Activity'), 250);
      source.pending.removeAt(0).complete([
        _activityDocument('new', 2, cafe: 'other-cafe'),
      ]);
      await tester.pumpAndSettle();
      late.complete([_activityDocument('old', 1)]);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('recent-new')), findsOneWidget);
      expect(find.byKey(const ValueKey('recent-old')), findsNothing);
      expect(source.paths, [
        'cafes/dashboard-cafe/activities',
        'cafes/other-cafe/activities',
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mismatched repository and cross-cafe records fail closed', (
    tester,
  ) async {
    final source = _ActivitySource();
    final session = _activitySession();
    final repository = WorkspaceActivityRepository(
      session: session,
      dataSource: source,
    );
    await tester.pumpWidget(
      app(
        Scaffold(
          body: RecentActivityCard(
            workspaceSession: _activitySession(),
            activityRepository: repository,
          ),
        ),
      ),
    );
    expect(source.paths, isEmpty);
    expect(find.text('Recent activity cannot load right now.'), findsOneWidget);
    await tester.pumpWidget(
      app(
        Scaffold(
          body: RecentActivityCard(
            workspaceSession: session,
            activityRepository: repository,
          ),
        ),
      ),
    );
    source.pending.removeAt(0).complete([
      _activityDocument('wrong', 1, cafe: 'other'),
    ]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-wrong')), findsNothing);
    expect(find.text('Recent activity cannot load right now.'), findsOneWidget);
  });
}

WorkspaceSession _activitySession({
  String cafe = 'dashboard-cafe',
  String uid = 'owner-a',
  int generation = 1,
}) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: cafe,
    uid: uid,
    ownerUid: 'owner-a',
    role: CafeRole.staff,
    membershipGeneration: generation,
  ),
);

class _ActivitySource implements WorkspaceActivityInventorySource {
  final paths = <String>[];
  final limits = <int>[];
  final descending = <bool>[];
  final cursors = <Object?>[];
  final pending = <Completer<List<WorkspaceActivityDocument>>>[];
  final inventoryPaths = <String>[];
  Map<String, dynamic>? inventoryItem;

  @override
  Future<Map<String, dynamic>?> fetchInventoryItem(String path) async {
    inventoryPaths.add(path);
    return inventoryItem;
  }

  @override
  Future<List<WorkspaceActivityDocument>> fetchPage({
    required String path,
    required int limit,
    required bool descending,
    Object? startAfter,
  }) {
    paths.add(path);
    limits.add(limit);
    this.descending.add(descending);
    cursors.add(startAfter);
    final result = Completer<List<WorkspaceActivityDocument>>();
    pending.add(result);
    return result.future;
  }
}

WorkspaceActivityDocument _activityDocument(
  String id,
  int minute, {
  String cafe = 'dashboard-cafe',
  String type = 'inventory_created',
  bool hasItemName = true,
}) => WorkspaceActivityDocument(
  id: id,
  cursorToken: id,
  data: {
    'schemaVersion': 1,
    'cafeId': cafe,
    'itemId': 'item-a',
    'actorUid': 'owner-a',
    'type': type,
    'createdAt': DateTime.utc(2026, 1, 1, 0, minute),
    'requestHash': 'hash-$id',
    if (hasItemName) 'itemName': 'Milk $id',
    'quantity': 2,
    'unit': 'L',
    'direction': 'out',
    'previousQuantity': 5,
    'resultingQuantity': 3,
    'fromVersion': 1,
    'resultVersion': type == 'inventory_update_noop' ? 1 : 2,
    'changedFields': ['name'],
    'updated': type != 'inventory_update_noop',
    'fromState': type == 'inventory_archived' ? 'active' : 'archived',
    'resultState': type == 'inventory_archived' ? 'archived' : 'active',
    'preservedQuantity': 3,
  },
);
