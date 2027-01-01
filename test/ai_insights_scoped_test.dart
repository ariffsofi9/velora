import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'platform_journal_store_test.dart'
    show FakeTransactionalJournalEngine, store;
import 'package:velora/screens/suggestions/business_insights_page.dart';
import 'dart:math' as evaluation03_math;
import 'package:velora/services/business_insights_service.dart' as forecast02b;
import 'package:velora/services/android_pilot_policy.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/repositories/workspace_saved_recipe_repository.dart'
    as saved;
import 'suggestions_page_fixture.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/services/secure_ai_service.dart'
    show SecureAiDailyQuota, SecureAiService;
import 'package:velora/screens/suggestions/widgets_suggestions/recipe_suggestions_content.dart';

class _InsightsQuota extends Fake implements SecureAiService {
  int reads = 0;
  int remaining = 17;
  @override
  Future<SecureAiDailyQuota?> readDailyQuota(WorkspaceSession session) async {
    expect(session.isActive, isTrue);
    reads++;
    return (dailyLimit: 20, remaining: remaining, resetAt: null);
  }
}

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

final _session = WorkspaceSession.fromVerified(
  const CafeWorkspace(
    cafeId: 'ai-cafe',
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);

WorkspaceInventoryDocument _item() => WorkspaceInventoryDocument(
  id: 'milk-a',
  data: {
    'name': 'Fresh Milk',
    'category': 'Dairy',
    'quantity': 1,
    'unit': 'L',
    'expiryDate': DateTime.now().add(const Duration(days: 1)),
    'imageUrl': '',
    'createdAt': DateTime.now(),
  },
);

Widget _app(_InventorySource source) => MaterialApp(
  theme: AppTheme.light,
  home: SuggestionsPage(
    workspaceSession: _session,
    repository: WorkspaceInventoryRepository(
      session: _session,
      dataSource: source,
    ),
  ),
);

final _normalPolicy = AndroidPilotPolicy.parse(
  const {},
  isWeb: false,
  platform: TargetPlatform.android,
);

void main() {
  test(
    'concurrent initial monthly reads use one intercepted request',
    () async {
      final workspace = WorkspaceSession.fromVerified(
        const CafeWorkspace(
          cafeId: 'fixture',
          uid: 'owner',
          ownerUid: 'owner',
          role: CafeRole.owner,
        ),
      );
      addTearDown(workspace.dispose);
      final gate = Completer<void>();
      var requests = 0;
      final client = MockClient((request) async {
        expect(request.url.path, '/business-insights/read');
        requests++;
        await gate.future;
        return http.Response(
          jsonEncode({
            'schemaVersion': 1,
            'cafeId': 'fixture',
            'month': '2026-12',
            'coverage': {
              'salesComplete': false,
              'movementsComplete': true,
              'receiptsComplete': true,
              'unmatchedRecipeMovements': 0,
            },
            'inventory': {'items': []},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(client.close);
      final service = forecast02b.BusinessInsightsService(
        workspace: workspace,
        currentWorkspace: () => workspace,
        transport: forecast02b.BusinessInsightsTransport(
          origin: Uri.https('fixture.invalid'),
          freshToken: () async => 'fixture',
          client: client,
          requireCurrent: () {},
        ),
      );
      final first = service.readMonth('2026-12', shareInitial: true);
      final second = service.readMonth('2026-12', shareInitial: true);
      gate.complete();
      await Future.wait([first, second]);
      expect(requests, 1);
      await service.readMonth('2026-12');
      expect(requests, 2);
    },
  );

  testWidgets('Monthly Sales shows exact large and negative bar values', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 350,
              child: BusinessRevenueChart(
                weekly: true,
                framed: false,
                salesAxis: true,
                ms: false,
                rows: weeklySalesRows(DateTime(2026, 3), [
                  {'date': '2026-03-01', 'revenueSen': 5500025},
                  {'date': '2026-03-02', 'revenueSen': 0},
                  {'date': '2026-03-31', 'revenueSen': -150},
                ]),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('RM0'), findsOneWidget);
    expect(find.text('RM60,000'), findsOneWidget);
    expect(find.text('-RM20,000'), findsOneWidget);
    final chart = find.byKey(const ValueKey('revenue-chart'));
    final tooltip = find.byKey(const ValueKey('selected-revenue'));
    final rect = tester.getRect(chart);
    Offset bar(int i) =>
        Offset(rect.left + rect.width * (i + .5) / 6, rect.center.dy);
    await tester.tapAt(bar(0));
    await tester.pump();
    expect(
      tester.widget<Text>(tooltip).data,
      contains(forecast02b.businessMoneyLabel(5500025)),
    );
    expect(tester.getRect(tooltip).left, greaterThanOrEqualTo(rect.left));
    expect(tester.getRect(tooltip).right, lessThanOrEqualTo(rect.right));
    await tester.tapAt(bar(2));
    await tester.pump();
    expect(tooltip, findsNothing);
    await tester.tapAt(bar(1));
    await tester.pump();
    expect(
      tester.widget<Text>(tooltip).data,
      contains(forecast02b.businessMoneyLabel(0)),
    );
    await tester.longPressAt(bar(5));
    await tester.pump();
    expect(
      tester.widget<Text>(tooltip).data,
      contains(forecast02b.businessMoneyLabel(-150)),
    );
  });

  testWidgets('Monthly Sales uses full currency labels on a zero-based axis', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: BusinessRevenueChart(
              ms: false,
              weekly: true,
              framed: false,
              salesAxis: true,
              rows: const [
                {'date': '2026-12-01', 'revenueSen': 150000},
                {'date': '2026-12-08', 'revenueSen': 50000},
              ],
            ),
          ),
        ),
      ),
    );
    final ticks = ['RM1,500', 'RM1,000', 'RM500', 'RM0'];
    for (var i = 1; i < ticks.length; i++) {
      final above = tester.getRect(find.text(ticks[i - 1]));
      final below = tester.getRect(find.text(ticks[i]));
      expect(above.bottom, lessThan(below.top));
    }
    expect(tester.takeException(), isNull);
  });

  test('Phase 4C.3 weekly sales clip six weeks and preserve gaps and zero', () {
    final weeks = weeklySalesRows(DateTime(2026, 3), [
      {'date': '2026-02-28', 'revenueSen': 9000},
      {'date': '2026-03-01', 'revenueSen': 15},
      {'date': '2026-03-02', 'revenueSen': 0},
      {'date': '2026-03-15', 'revenueSen': 4000000},
      {'date': '2026-03-16', 'revenueSen': 100, 'status': 'unobserved'},
      {'date': '2026-03-31', 'revenueSen': -5},
      {'date': '2026-04-01', 'revenueSen': 1200},
    ]);
    expect(weeks.map((week) => week['revenueSen']), [
      15,
      0,
      4000000,
      null,
      null,
      -5,
    ]);
    expect(weeks.first['date'], '2026-03-01 – 2026-03-01');
    expect(weeks.last['date'], '2026-03-30 – 2026-03-31');
    expect(
      weeks
          .map((week) => week['revenueSen'])
          .whereType<int>()
          .reduce((a, b) => a + b),
      4000010,
    );
  });

  for (final (tablet, scenario, title) in [
    (true, 'staffSales', 'Staff Sales hides protected metrics'),
    (false, 'weekly', 'Forecast periods on English phone'),
    (true, 'weekly', 'Forecast periods on Malay tablet'),
    (false, 'normal', 'manual advice and receipt recovery on English phone (legacy Monthly)'),
    (false, 'staffAi', 'Staff advice excludes protected financial total'),
    (true, 'normal', 'manual advice and receipt recovery on Malay tablet (legacy Monthly)'),
    (
      false,
      'malformed',
      'rejects malformed advisory and observes original receipt',
    ),
    (false, 'quota', 'shows quota rejection without automatic retry'),
    (false, 'exhausted', 'disables generation with exhausted daily quota'),
    (
      false,
      'incomplete',
      'withholds Sales and Forecast with incomplete coverage',
    ),
    (
      false,
      'replacement',
      'discards stale Owner response after workspace and role replacement',
    ),
    (false, 'insufficient', 'shows insufficient evidence without generating'),
  ]) {
    testWidgets('V47 $title', (tester) async {
      var forecastReads = 0;
      final analyticsRevision = ValueNotifier(0);
      addTearDown(analyticsRevision.dispose);
      Completer<void>? refreshGate;
      if (scenario == 'weekly') {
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
      }
      final longSituation = tablet
          ? List.filled(
              4,
              'Jualan direkodkan untuk tempoh ini. Bandingkan hasil jualan '
              'dengan stok yang boleh digunakan sebelum memilih promosi.',
            ).join(' ')
          : List.filled(
              4,
              'Sales were recorded for this period. Compare recorded demand '
              'with usable stock before selecting an offer for the next week.',
            ).join(' ');
      final longAction = tablet
          ? List.filled(
              3,
              'Cadangkan diskaun 5% selama 7 hari dan semak hasilnya sebelum '
              'meneruskan tawaran.',
            ).join(' ')
          : List.filled(
              3,
              'Consider a 10% offer for 7 days and review recorded sales '
              'before continuing the promotion.',
            ).join(' ');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = tablet
          ? const Size(1024, 900)
          : const Size(393, 852);
      addTearDown(tester.view.reset);
      final workspace = WorkspaceSession.fromVerified(
        CafeWorkspace(
          cafeId: 'fixture-cafe',
          uid: (scenario == 'staffSales' || scenario == 'staffAi') ? 'staff' : 'owner',
          ownerUid: 'owner',
          role: (scenario == 'staffSales' || scenario == 'staffAi') ? CafeRole.staff : CafeRole.owner,
        ),
      );
      var active = workspace;
      var malformed = scenario == 'malformed';
      final quota = _InsightsQuota();
      if (scenario == 'exhausted') quota.remaining = 0;
      final engine = FakeTransactionalJournalEngine();
      final calls = <String>[];
      final ticket = List.filled(64, 'a').join();
      final load = Completer<void>();
      var cacheMatches = true;
      var cacheUnavailable = false;
      final generate = Completer<void>();
      final settle = Completer<void>();
      final staleResponseCancelled = Completer<void>();
      forecast02b.BusinessInsightsService makeService(
        WorkspaceSession workspace,
      ) => forecast02b.BusinessInsightsService(
        workspace: workspace,
        currentWorkspace: () => active,
        transport: forecast02b.BusinessInsightsTransport(
          origin: Uri.https('fixture.invalid'),
          freshToken: () async => 'synthetic',
          requireCurrent: () {},
          client: MockClient.streaming((request, body) async {
            final data =
                jsonDecode(await body.bytesToString()) as Map<String, dynamic>;
            final month = data['month'];
            final response = <String, Object?>{
              'schemaVersion': 1,
              'cafeId': workspace.cafeId,
              'month': month,
            };
            if (request.url.path == '/ai/promotion') {
              final action = data['action'] as String;
              expect(data.containsKey('period'), isFalse);
              calls.add(action);
              expect(data['resultVersion'], 2);
              expect(data['adviceLocale'], tablet ? 'ms' : 'en');
              expect(data['continuation'], true);
              expect(
                data['expectedMembershipGeneration'],
                workspace.membershipGeneration,
              );
              if (action == 'issue') {
                if (scenario == 'quota') {
                  return http.StreamedResponse(
                    Stream.value(utf8.encode('{"error":"resource-exhausted"}')),
                    429,
                    headers: {'content-type': 'application/json'},
                  );
                }
                if (data['cachedContext'] == ticket) {
                  if (cacheUnavailable) {
                    return http.StreamedResponse(
                      Stream.value(utf8.encode('{"error":"unavailable"}')),
                      503,
                      headers: {'content-type': 'application/json'},
                    );
                  }
                  response['status'] = cacheMatches
                      ? 'cache-match'
                      : 'cache-miss';
                } else if (scenario == 'insufficient') {
                  response['status'] = 'insufficient-data';
                } else {
                  response.addAll({'status': 'issued', 'ticketId': ticket});
                }
              } else {
                expect(data['ticketId'], ticket);
                if (action == 'generate') {
                  await generate.future;
                  response['status'] = 'pending';
                }
                if (scenario == 'replacement' && action == 'settle') {
                  await settle.future;
                }
                if (action == 'status' && scenario == 'malformed') {
                  response['status'] = 'pending';
                } else if (action == 'status' || action == 'settle') {
                  if (scenario == 'quota') {
                    response['status'] = 'unavailable';
                  } else {
                    response.addAll({
                      'status': 'completed',
                      'result': {
                        'schemaVersion': 2,
                        'cafeId': workspace.cafeId,
                        'month': month,
                        'provider': 'groq',
                        'recordedDays': 3,
                        'businessDay': '$month-03',
                        'locale': tablet ? 'ms' : 'en',
                        'contextDigest': ticket,
                        'advice': {
                          'situation': (scenario == 'normal' || scenario == 'staffAi')
                              ? longSituation
                              : 'Stew has recorded demand.',
                          'outlook': tablet
                              ? '• Semak stok. • Pantau jualan.'
                              : '• Review stock. • Track sales.',
                          'strategy': 'Feature stew when stock permits.',
                          'actions': [
                            (scenario == 'normal' || scenario == 'staffAi')
                                ? longAction
                                : 'Check linked ingredients before opening.',
                            if ((scenario == 'normal' || scenario == 'staffAi'))
                              tablet
                                  ? 'Semak stok dahulu.'
                                  : 'Check stock first.',
                          ],
                          if (!tablet) 'reason': 'Readiness supports service.',
                        },
                        'recommendations': [
                          if (!tablet)
                            {
                              'menuId': 'menu-1',
                              'menuName': 'Fixture stew',
                              'recordedQuantity': malformed ? -1 : 10,
                              'ready': true,
                            },
                        ],
                      },
                    });
                  }
                }
              }
            } else {
              expectSync(request.url.path, '/business-insights/read');
              await load.future;
              forecastReads++;
              if (refreshGate case final gate?) await gate.future;
              final readMonth = data['month'] as String;
              final today = DateTime.parse(
                forecast02b.malaysiaBusinessDate(DateTime.now()),
              );
              final dates = [
                for (var i = 1; i <= 25; i++)
                  today
                      .subtract(Duration(days: i))
                      .toIso8601String()
                      .substring(0, 10),
              ].where((date) => date.startsWith(readMonth)).toList();
              response.addAll({
                'coverage': {
                  'salesComplete': scenario != 'incomplete',
                  'movementsComplete': true,
                  'receiptsComplete': true,
                  'unmatchedRecipeMovements': 0,
                },
                if (scenario != 'incomplete')
                  'sales': {
                    'totals': scenario == 'weekly'
                        ? {
                            'revenueSen': dates.length * 1500,
                            'quantity': dates.length * 8,
                          }
                        : {'revenueSen': 0, 'quantity': 0},
                    'daily': [
                      if (scenario == 'weekly')
                        for (final date in dates)
                          {
                            'date': date,
                            'revenueSen': 1500,
                            'status': 'recorded',
                          },
                    ],
                    'bestSelling': [
                      if (scenario == 'weekly')
                        {'menuName': 'Ranking leader', 'quantity': 8, 'revenueSen': 1500},
                    ],
                    'menus': [
                      if (scenario == 'weekly') ...[
                        {'menuName': 'Ranking leader', 'quantity': 8, 'revenueSen': 1500},
                        {'menuName': 'Ranking tail', 'quantity': 2, 'revenueSen': 300},
                      ],
                    ],
                    'slowMoving': [],
                  },
                if (scenario != 'incomplete')
                  'salesHistory': [
                    if (scenario == 'weekly')
                      for (final date in dates)
                        {
                          'eventId': date.replaceAll('-', '').padLeft(64, '0'),
                          'menuId': 'menu-1',
                          'menuName': 'Fixture stew',
                          'type': 'sale',
                          'businessDate': date,
                          'quantity': 8,
                          'revenueSen': 1500,
                        },
                    if (scenario == 'weekly' && tablet)
                      for (final date in dates)
                        for (var i = 1; i <= 6; i++)
                          {
                            'eventId': '${date.replaceAll('-', '')}$i'.padLeft(
                              64,
                              '0',
                            ),
                            'menuId': 'extra-$i',
                            'menuName': 'Extra $i',
                            'type': 'sale',
                            'businessDate': date,
                            'quantity': (i + 1) ~/ 2,
                            'revenueSen': 100,
                          },
                  ],
                'inventory': {'items': []},
              });
            }
            final bytes = utf8.encode(jsonEncode(response));
            Stream<List<int>> responseBody = Stream.value(bytes);
            if (scenario == 'replacement' && data['action'] == 'settle') {
              // Keep await-for cancellation on the widget test's fake clock.
              final stream = StreamController<List<int>>(
                onCancel: () async {
                  staleResponseCancelled.complete();
                },
              );
              stream.add(bytes);
              unawaited(stream.close());
              responseBody = stream.stream;
            }
            return http.StreamedResponse(
              responseBody,
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      );
      final service = makeService(workspace);
      final coordinator = forecast02b.BusinessSalesCoordinator(
        service: service,
        journal: forecast02b.BusinessSalesJournal(
          store: store(engine),
          projectId: 'fixture',
          workspace: workspace,
        ),
      );
      Widget page({forecast02b.BusinessSalesCoordinator? replacement}) =>
          MaterialApp(
            locale: Locale(tablet ? 'ms' : 'en'),
            supportedLocales: const [Locale('en'), Locale('ms')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: tablet ? AppTheme.dark : AppTheme.light,
            home: BusinessInsightsPage(
              service: replacement?.service ?? service,
              coordinator: replacement ?? coordinator,
              mainDestination: true,
              quotaService: quota,
              analyticsRevision: analyticsRevision,
            ),
          );
      await tester.pumpWidget(page());
      if ((scenario == 'normal' || scenario == 'staffAi')) {
        await tester.tap(
          find.widgetWithText(
            ChoiceChip,
            tablet ? 'AI Perniagaan' : 'Business AI',
          ),
        );
        await tester.pump();
        expect(calls, isEmpty);
        load.complete();
        await tester.pumpAndSettle();
        expect(calls, isEmpty);
        await tester.tap(
          find.widgetWithText(ChoiceChip, tablet ? 'Jualan' : 'Sales'),
        );
      } else {
        load.complete();
      }
      await tester.pumpAndSettle();
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.text(tablet ? 'Analisis' : 'Insights'), findsOneWidget);
      expect(
        find.widgetWithText(
          ChoiceChip,
          tablet ? 'AI Perniagaan' : 'Business AI',
        ),
        findsOneWidget,
      );
      expect(find.text('Generate Recipes'), findsNothing);
      if (scenario == 'incomplete') {
        expect(
          find.textContaining('Sales coverage is incomplete'),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(ChoiceChip, 'Forecast'));
        await tester.pumpAndSettle();
        expect(
          find.text('Sales coverage is incomplete. Forecasts are unavailable.'),
          findsOneWidget,
        );
        expect(calls, isEmpty);
        expect(quota.reads, 0);
        return;
      }
      expect(
        find.text(tablet ? 'Ringkasan kewangan' : 'Financial overview'),
        findsOneWidget,
      );
      if (scenario == 'staffSales') {
        expect(find.text('Jumlah jualan'), findsOneWidget);
        expect(find.text('Kuantiti dijual'), findsOneWidget);
        expect(find.text('Kos'), findsNothing);
        expect(find.text('Untung kasar'), findsNothing);
        expect(find.text('Rekod jualan'), findsOneWidget);
        expect(calls, isEmpty);
        return;
      }
      if ((scenario == 'normal' || scenario == 'staffAi')) {
        expect(find.text('RM 0.00'), findsOneWidget);
        expect(find.text('-'), scenario == 'staffAi' ? findsNothing : findsNWidgets(2));
      }
      if (scenario == 'weekly') {
        final overview = find.byKey(const ValueKey('sales-financial-overview'));
        expect(overview, findsOneWidget);
        final card = tester.widget<Card>(overview);
        final border = card.shape! as RoundedRectangleBorder;
        expect(border.side.width, 1);
        expect(
          border.side.color,
          tablet ? AppTheme.dark.colorScheme.outline : const Color(0xFFAEB7B7),
        );
        expect(
          find.descendant(of: overview, matching: find.byType(Card)),
          findsNothing,
        );
        expect(
          find.descendant(
            of: overview,
            matching: find.text(tablet ? 'Jualan bulanan' : 'Monthly Sales'),
          ),
          findsOneWidget,
        );
        final total = find.text(tablet ? 'Jumlah jualan' : 'Total sales');
        expect(
          tester.getCenter(total).dx,
          closeTo(tester.getCenter(overview).dx, 1),
        );
        final metrics = [
          tablet ? 'Kos' : 'Cost',
          tablet ? 'Untung kasar' : 'Gross profit',
          tablet ? 'Kuantiti dijual' : 'Quantity sold',
        ];
        final columns = [
          for (final metric in metrics)
            tester
                .getSize(
                  find
                      .ancestor(
                        of: find.text(metric),
                        matching: find.byType(Column),
                      )
                      .first,
                )
                .width,
        ];
        expect(
          columns.every((width) => (width - columns.first).abs() < 1),
          isTrue,
        );
        expect(
          find.text(tablet ? 'Rekod jualan' : 'Record sale'),
          findsOneWidget,
        );
        expect(find.text('Ranking leader'), findsOneWidget);
        final businessDate = DateTime.parse(
          forecast02b.malaysiaBusinessDate(DateTime.now()),
        );
        if (businessDate.day > 2) {
          String day(int offset) => businessDate
              .subtract(Duration(days: offset))
              .toIso8601String()
              .substring(0, 10);
          expect(
            find.text('${day(2)} ${tablet ? 'hingga' : 'to'} ${day(1)}'),
            findsOneWidget,
          );
          expect(find.byIcon(Icons.trending_flat), findsOneWidget);
        }
        final slow = find.text(tablet ? 'Kurang laris' : 'Slow-moving');
        await tester.ensureVisible(slow);
        await tester.tap(slow);
        await tester.pumpAndSettle();
        expect(find.text('Ranking leader'), findsNothing);
        expect(find.text('Ranking tail'), findsOneWidget);
        final history = find.text(tablet ? 'Sejarah jualan' : 'Sales history');
        if (history.evaluate().isEmpty) {
          await tester.scrollUntilVisible(history, 120);
        }
        expect(history, findsOneWidget);
        tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
        await tester.pumpAndSettle();
        final chart = find.byKey(const ValueKey('revenue-chart'));
        if (chart.evaluate().isNotEmpty) {
          await tester.ensureVisible(chart);
          await tester.tapAt(tester.getTopLeft(chart) + const Offset(5, 15));
        }
        await tester.tap(
          find.byTooltip(tablet ? 'Bulan sebelumnya' : 'Previous month'),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(ChoiceChip, tablet ? 'Ramalan' : 'Forecast'),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('forecast-serving-estimate')),
          findsOneWidget,
          reason: 'Historical Sales selection must not hide the current forecast',
        );

        final quantity = find.byKey(
          const ValueKey('forecast-serving-estimate'),
        );
        final range = find.byKey(const ValueKey('forecast-period'));
        final date = DateTime.parse(
          forecast02b.malaysiaBusinessDate(DateTime.now()),
        );
        final tomorrow = DateTime(date.year, date.month, date.day + 1);
        final nextWeekEnd = DateTime(date.year, date.month, date.day + 7);
        final dates = MaterialLocalizations.of(tester.element(range));
        expect(tester.widget<Text>(range).data, dates.formatFullDate(tomorrow));
        expect(tester.widget<Text>(quantity).data, '≈ 8');
        expect(
          find.text(
            tablet
                ? 'Anggaran permintaan: 8 hidangan'
                : 'Estimated demand: 8 servings',
          ),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(ChoiceChip, tablet ? 'Bulanan' : 'Monthly'),
          findsNothing,
        );
        await tester.tap(
          find.widgetWithText(ChoiceChip, tablet ? 'Mingguan' : 'Weekly'),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(range).data,
          '${dates.formatCompactDate(tomorrow)} – ${dates.formatCompactDate(nextWeekEnd)}',
        );
        expect(tester.widget<Text>(quantity).data, '≈ 56');
        expect(
          find.text(
            tablet
                ? 'Anggaran permintaan: 56 hidangan'
                : 'Estimated demand: 56 servings',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            tablet ? 'hari operasi diperhatikan' : 'observed operating days',
          ),
          findsOneWidget,
        );
        final about = find.byTooltip(
          tablet ? 'Tentang ramalan ini' : 'About this forecast',
        );
        await tester.ensureVisible(about);
        await tester.tap(about);
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            tablet ? 'mengecualikan hari lengkap' : 'excludes completed days',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text(dates.closeButtonLabel).last);
        await tester.pumpAndSettle();
        final readsAfterMonth = forecastReads;
        final tile = find.widgetWithText(ListTile, 'Fixture stew');
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pumpAndSettle();
        final sheet = find.byType(BottomSheet);
        expect(sheet, findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNWidgets(7));
        await tester.tap(find.widgetWithText(ChoiceChip, tablet ? 'Data Jualan' : 'Sales Data'));
        await tester.pumpAndSettle();
        expect(
          find.text(tablet ? 'Kuantiti harian direkodkan' : 'Recorded daily quantities'),
          findsOneWidget,
        );
        final nextObservation = find.widgetWithText(TextButton, tablet ? 'Seterusnya' : 'Next');
        await tester.ensureVisible(nextObservation);
        await tester.tap(nextObservation);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(ChoiceChip, '2'), findsOneWidget);
        final perfTab = find.widgetWithText(ChoiceChip, tablet ? 'Prestasi' : 'Performance');
        await tester.ensureVisible(perfTab);
        await tester.tap(perfTab);
        await tester.pumpAndSettle();
        expect(find.text('MAE'), findsOneWidget);
        expect(find.text('RMSE'), findsOneWidget);
        expect(find.text('MAPE'), findsNothing);
        await tester.tap(find.descendant(of: sheet, matching: find.byType(CloseButton)));
        await tester.pumpAndSettle();
        expect(forecastReads, readsAfterMonth);
        if (tablet) {
          final next = find.byTooltip('Halaman ramalan seterusnya');
          await tester.ensureVisible(next);
          await tester.pumpAndSettle();
          await tester.tap(next.hitTestable());
          await tester.pumpAndSettle();
          expect(find.textContaining('6–7 daripada 7'), findsOneWidget);
          expect(find.widgetWithText(ListTile, 'Extra 1'), findsOneWidget);
          expect(find.widgetWithText(ListTile, 'Extra 2'), findsOneWidget);
          expect(find.text('Prestasi Ramalan'), findsNothing);
          final sort = find.byTooltip('Isih ramalan');
          await tester.ensureVisible(sort);
          await tester.pumpAndSettle();
          await tester.tap(sort.hitTestable());
          await tester.pumpAndSettle();
          await tester.tap(find.text('Permintaan terendah').last);
          await tester.pumpAndSettle();
          expect(find.textContaining('1–5 daripada 7'), findsOneWidget);
          final first = find.widgetWithText(ListTile, 'Extra 1');
          final second = find.widgetWithText(ListTile, 'Extra 2');
          expect(
            tester.getTopLeft(first).dy,
            lessThan(tester.getTopLeft(second).dy),
          );
        }
        expect(forecastReads, readsAfterMonth);
        final selectedMonth = workspace.reportingMonth.value;
        final beforeRevision = forecastReads;
        final visibleList = find.byType(ListView).last;
        final oldPosition = tester.state<ScrollableState>(
          find.descendant(of: visibleList, matching: find.byType(Scrollable)).first,
        ).position;
        final oldOffset = oldPosition.pixels;
        refreshGate = Completer<void>();
        analyticsRevision.value++;
        await tester.pump();
        final readsInFlight = forecastReads;
        expect(readsInFlight, beforeRevision + 1);
        analyticsRevision.value++;
        analyticsRevision.value++;
        await tester.pump();
        expect(forecastReads, readsInFlight);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(workspace.reportingMonth.value, selectedMonth);
        expect(oldPosition.pixels, oldOffset);
        refreshGate.complete();
        await tester.pumpAndSettle();
        final readsPerRefresh = forecast02b.businessForecastPriorMonth(DateTime.now()) == null ? 1 : 2;
        expect(forecastReads - beforeRevision, 2 * readsPerRefresh);
        expect(workspace.reportingMonth.value, selectedMonth);
        expect(calls, isEmpty);

        expect(tester.takeException(), isNull);
        return;
      }
      await tester.tap(
        find.widgetWithText(ChoiceChip, tablet ? 'Ramalan' : 'Forecast'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(tablet ? 'Ramalan permintaan' : 'Demand forecast'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          tablet
              ? 'Data jualan terkini tidak mencukupi'
              : 'Insufficient recent sales data',
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.widgetWithText(
          ChoiceChip,
          tablet ? 'AI Perniagaan' : 'Business AI',
        ),
      );
      await tester.pump();
      await tester.pump();
      final button = find.widgetWithText(
        FilledButton,
        tablet ? 'Jana cadangan' : 'Generate recommendation',
      );
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(button, findsOneWidget);
      expect(find.byType(DropdownButton<String>), findsNothing);
      final paintedButton = find.descendant(
        of: button,
        matching: find.byType(Material),
      );
      expect(tester.getSize(paintedButton).height, 38);
      expect(tester.takeException(), isNull);
      if (scenario == 'exhausted') {
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        expect(calls, isEmpty);
        return;
      }
      await tester.tap(button);
      await tester.tap(button);
      await tester.pump();
      await tester.pump();
      if (scenario == 'quota') {
        await tester.pumpAndSettle();
        expect(calls, ['issue']);
        expect(
          find.text('AI quota or provider capacity unavailable.'),
          findsOneWidget,
        );
        return;
      }
      if (scenario == 'insufficient') {
        await tester.pumpAndSettle();
        expect(calls, ['issue']);
        expect(find.text('Insufficient qualified evidence.'), findsOneWidget);
        expect(find.text('Fixture stew'), findsNothing);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(calls, ['issue', 'issue']);
        return;
      }
      expect(calls, ['issue', 'generate']);
      if (scenario == 'replacement') {
        generate.complete();
        await tester.pump();
        await tester.pump();
        expect(calls, ['issue', 'generate', 'settle']);
        final replacement = WorkspaceSession.fromVerified(
          const CafeWorkspace(
            cafeId: 'replacement-cafe',
            uid: 'staff',
            ownerUid: 'other-owner',
            role: CafeRole.staff,
          ),
        );
        active = replacement;
        final replacementService = makeService(replacement);
        final replacementCoordinator = forecast02b.BusinessSalesCoordinator(
          service: replacementService,
          journal: forecast02b.BusinessSalesJournal(
            store: store(engine),
            projectId: 'fixture',
            workspace: replacement,
          ),
        );
        await tester.pumpWidget(page(replacement: replacementCoordinator));
        settle.complete();
        await tester.pump();
        expect(staleResponseCancelled.isCompleted, isTrue);
        expect(find.text('Fixture stew'), findsNothing);
        expect(button, findsOneWidget);
        expect(calls, ['issue', 'generate', 'settle']);
        final ownerReplacement = WorkspaceSession.fromVerified(
          const CafeWorkspace(
            cafeId: 'replacement-cafe',
            uid: 'other-owner',
            ownerUid: 'other-owner',
            role: CafeRole.owner,
          ),
        );
        active = ownerReplacement;
        final ownerService = makeService(ownerReplacement);
        await tester.pumpWidget(
          page(
            replacement: forecast02b.BusinessSalesCoordinator(
              service: ownerService,
              journal: forecast02b.BusinessSalesJournal(
                store: store(engine),
                projectId: 'fixture',
                workspace: ownerReplacement,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Check original result'), findsNothing);
        expect(button, findsOneWidget);
        expect(find.text('Fixture stew'), findsNothing);
        expect(calls, ['issue', 'generate', 'settle']);
        return;
      }
      await tester.tap(
        find.widgetWithText(ChoiceChip, tablet ? 'Jualan' : 'Sales'),
      );
      await tester.pump();
      await tester.tap(
        find.widgetWithText(
          ChoiceChip,
          tablet ? 'AI Perniagaan' : 'Business AI',
        ),
      );
      await tester.pump();
      expect(calls, ['issue', 'generate']);
      generate.complete();
      await tester.pumpAndSettle();

      expect(
        find.text(tablet ? 'Semak keputusan asal' : 'Check original result'),
        findsNothing,
      );

      expect(calls, ['issue', 'generate', 'settle']);
      if (malformed) {
        expect(find.textContaining('Fixture stew'), findsNothing);
        expect(find.text('Check recommendation status'), findsOneWidget);
        malformed = false;
        await tester.pumpWidget(const SizedBox.shrink());
        final restarted = forecast02b.BusinessSalesCoordinator(
          service: service,
          journal: forecast02b.BusinessSalesJournal(
            store: store(engine),
            projectId: 'fixture',
            workspace: workspace,
          ),
        );
        await tester.pumpWidget(page(replacement: restarted));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Business AI'));
        await tester.pumpAndSettle();
        expect(calls, ['issue', 'generate', 'settle', 'status', 'settle']);
        expect(find.textContaining('Fixture stew'), findsOneWidget);
        return;
      }
      expect(
        find.textContaining('Fixture stew'),
        tablet ? findsNothing : findsOneWidget,
      );
      expect(
        find.text(tablet ? 'Tinjauan Bulan Hadapan' : 'Next Month Outlook'),
        findsOneWidget,
      );
      expect(
        find.text(tablet ? 'Semak stok.' : 'Review stock.'),
        findsOneWidget,
      );
      expect(
        find.text(tablet ? 'Pantau jualan.' : 'Track sales.'),
        findsOneWidget,
      );
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('2.'), findsOneWidget);
      expect(longSituation.length, greaterThan(220));
      expect(longAction.length, greaterThan(160));
      expect(find.text(longSituation), findsOneWidget);
      final actionText = find.textContaining(longAction);
      expect(actionText, findsOneWidget);
      expect(find.text(longAction), findsOneWidget);
      final report = find.byKey(const ValueKey('business-ai-unified-report'));
      expect(report, findsOneWidget);
      expect(tester.widget(report), isA<Column>());
      if (scenario == 'staffAi') {
        expect(find.descendant(of: report, matching: find.text('Total sales')), findsNothing);
      }

      if (!tablet) {
        final menuName = find.descendant(
          of: report,
          matching: find.text('Fixture stew'),
        );
        final quantity = find.descendant(
          of: report,
          matching: find.text('10 units sold'),
        );

        expect(menuName, findsOneWidget);
        expect(quantity, findsOneWidget);

        await tester.ensureVisible(menuName);
        await tester.pumpAndSettle();

        expect(
          tester.getTopLeft(menuName).dx,
          lessThan(tester.getTopLeft(quantity).dx),
        );
        expect(
          tester.getTopLeft(menuName).dy,
          closeTo(tester.getTopLeft(quantity).dy, 1),
        );
        expect(tester.widget<Text>(quantity).textAlign, TextAlign.end);
        expect(find.text('Fixture stew: 10 units sold'), findsNothing);
        expect(find.text('Fixture stew ? 10 units sold'), findsNothing);
      }
      await tester.ensureVisible(actionText);
      await tester.pumpAndSettle();
      expect(actionText.hitTestable(), findsOneWidget);
      expect(
        find.textContaining(
          tablet ? 'Semak stok dahulu.' : 'Check stock first.',
        ),
        findsOneWidget,
      );
      if (tablet) expect(find.text('Sebab'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(
        find.widgetWithText(ChoiceChip, tablet ? 'Jualan' : 'Sales'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          ChoiceChip,
          tablet ? 'AI Perniagaan' : 'Business AI',
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, ['issue', 'generate', 'settle', 'issue']);
      expect(find.text(longSituation), findsOneWidget);
      final again = find.widgetWithText(
        FilledButton,
        tablet ? 'Jana cadangan' : 'Generate recommendation',
      );
      if (again.hitTestable().evaluate().isEmpty) {
        await tester.drag(find.byType(ListView), const Offset(0, -650));
        await tester.pumpAndSettle();
      }
      await tester.tap(again.hitTestable());
      await tester.pumpAndSettle();
      expect(calls, ['issue', 'generate', 'settle', 'issue', 'issue']);
      expect(find.text(longSituation), findsOneWidget);
      cacheMatches = false;
      await tester.tap(
        find.widgetWithText(ChoiceChip, tablet ? 'Jualan' : 'Sales'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          ChoiceChip,
          tablet ? 'AI Perniagaan' : 'Business AI',
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, ['issue', 'generate', 'settle', 'issue', 'issue', 'issue']);
      expect(find.text(longSituation), findsNothing);
      expect(button, findsOneWidget);
      cacheUnavailable = true;
      await tester.tap(
        find.widgetWithText(ChoiceChip, tablet ? 'Jualan' : 'Sales'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          ChoiceChip,
          tablet ? 'AI Perniagaan' : 'Business AI',
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          tablet ? 'Cadangan tidak tersedia.' : 'Recommendation unavailable.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          tablet ? 'Semak status cadangan' : 'Check recommendation status',
        ),
        findsNothing,
      );
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      expect(calls.where((action) => action == 'generate'), hasLength(1));
      workspace.suspendAuthority();
      await tester.pumpAndSettle();
      expect(find.text('Fixture stew'), findsNothing);
      expect(button, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  group('V46-R1 completed calendar revenue comparison', () {
    for (final (prior, latest, today) in [
      ('2026-03-08', '2026-03-09', '2026-03-10'),
      ('2026-04-30', '2026-05-01', '2026-05-02'),
      ('2026-12-31', '2027-01-01', '2027-01-02'),
      ('2028-02-28', '2028-02-29', '2028-03-01'),
      ('2028-02-29', '2028-03-01', '2028-03-02'),
    ]) {
      test('exact consecutive calendar dates $prior and $latest', () {
        expect(
          completedDayRevenueChange([
            {'date': today, 'revenueSen': 9999},
            {'date': latest, 'revenueSen': 0},
            {'date': prior, 'revenueSen': 120},
          ], today: today),
          (prior: prior, latest: latest, deltaSen: -120),
        );
      });
    }

    test('a missing observation, gap or invalid date withholds comparison', () {
      for (final rows in <List<forecast02b.BusinessJson>>[
        [
          {'date': '2026-03-09', 'revenueSen': null},
          {'date': '2026-03-08', 'revenueSen': 10},
        ],
        [
          {'date': '2026-03-09', 'revenueSen': 10},
          {'date': '2026-03-07', 'revenueSen': 10},
        ],
        [
          {'date': '2026-02-29', 'revenueSen': 10},
          {'date': '2026-02-28', 'revenueSen': 10},
        ],
      ]) {
        expect(completedDayRevenueChange(rows, today: '2026-03-10'), isNull);
      }
    });

    test('Malaysia midnight excludes the current business day', () {
      final today = forecast02b.malaysiaBusinessDate(
        DateTime.utc(2026, 3, 8, 16),
      );
      expect(today, '2026-03-09');
      expect(
        completedDayRevenueChange([
          {'date': '2026-03-09', 'revenueSen': 999},
          {'date': '2026-03-08', 'revenueSen': 10},
          {'date': '2026-03-07', 'revenueSen': 20},
        ], today: today)?.deltaSen,
        -10,
      );
    });
  });

  _registerForecast02BTests();
  _registerForecast03Tests();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Discover shows only eligible scoped ingredients and no demos', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 852);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final current = _item();
    final source = _InventorySource(
      Stream.value([
        current,
        WorkspaceInventoryDocument(
          id: 'empty',
          data: {...current.data, 'name': 'Empty milk', 'quantity': 0},
        ),
        WorkspaceInventoryDocument(
          id: 'expired',
          data: {
            ...current.data,
            'name': 'Expired milk',
            'expiryDate': DateTime.utc(2020),
          },
        ),
        WorkspaceInventoryDocument(
          id: 'archived',
          data: {
            ...current.data,
            'name': 'Archived milk',
            'lifecycleState': 'archived',
            'archivedAt': DateTime.utc(2020),
            'archivedBy': 'owner-a',
          },
        ),
      ]),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SuggestionsPage.discover(
          workspaceSession: _session,
          repository: WorkspaceInventoryRepository(
            session: _session,
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(source.watchedPath, 'cafes/ai-cafe/inventory');
    expect(find.text('Find something to make today.'), findsNothing);
    expect(find.text('What can you make?'), findsOneWidget);
    expect(find.text('Saved'), findsNothing);
    expect(find.byKey(const ValueKey('discover-neutral-hero')), findsNothing);
    final restock = find.byType(LocalRestockReminder);
    expect(restock, findsNothing);
    expect(find.text('Available Ingredients'), findsNothing);
    expect(
      find.descendant(of: find.byType(ExpansionTile), matching: find.text('3')),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Restock Suggestions'));
    await tester.tap(find.text('Restock Suggestions'));
    await tester.pumpAndSettle();
    expect(restock, findsNWidgets(3));
    expect(find.text('Fresh Milk'), findsOneWidget);
    for (final excluded in ['Empty milk', 'Expired milk']) {
      expect(find.text(excluded), findsOneWidget);
      expect(
        find.descendant(of: restock, matching: find.text(excluded)),
        findsOneWidget,
      );
    }
    expect(find.text('Archived milk'), findsNothing);
    expect(find.byType(RecipeSuggestionsContent), findsNothing);
    expect(find.byTooltip('Saved Recipes'), findsNothing);
    expect(find.byKey(const ValueKey('discover-saved-recipes')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Discover fits a narrow Dark Mode screen in Malay', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 852);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final source = _InventorySource(Stream.value([_item()]));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        locale: const Locale('ms'),
        supportedLocales: const [Locale('en'), Locale('ms')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: SuggestionsPage.discover(
          workspaceSession: _session,
          repository: WorkspaceInventoryRepository(
            session: _session,
            dataSource: source,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cari hidangan untuk hari ini.'), findsNothing);
    expect(find.text('Lihat semua (1)'), findsNothing);
    expect(find.text('Bahan Tersedia'), findsNothing);
    await tester.tap(find.text('Cadangan Tambah Stok'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Discover drops old ingredients before a new workspace loads', (
    tester,
  ) async {
    final next = WorkspaceSession.fromVerified(
      const CafeWorkspace(
        cafeId: 'replacement',
        uid: 'staff-a',
        ownerUid: 'owner-b',
        role: CafeRole.staff,
      ),
    );
    final firstSource = _InventorySource(Stream.value([_item()]));
    final changes = StreamController<List<WorkspaceInventoryDocument>>();
    addTearDown(changes.close);
    final nextSource = _InventorySource(changes.stream);
    final firstRepository = WorkspaceInventoryRepository(
      session: _session,
      dataSource: firstSource,
    );
    final nextRepository = WorkspaceInventoryRepository(
      session: next,
      dataSource: nextSource,
    );
    Widget discover(
      WorkspaceSession session,
      WorkspaceInventoryRepository repository,
    ) => MaterialApp(
      theme: AppTheme.light,
      home: SuggestionsPage.discover(
        workspaceSession: session,
        repository: repository,
      ),
    );
    await tester.pumpWidget(discover(_session, firstRepository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restock Suggestions'));
    await tester.pumpAndSettle();
    expect(find.text('Fresh Milk'), findsOneWidget);
    expect(find.byType(LocalRestockReminder), findsOneWidget);

    await tester.pumpWidget(discover(next, nextRepository));
    expect(nextSource.watchedPath, 'cafes/replacement/inventory');
    expect(find.text('Fresh Milk'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LocalRestockReminder), findsNothing);
    changes.add(const []);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(ExpansionTile), matching: find.text('0')),
      findsOneWidget,
    );
    expect(find.text('No restock suggestions right now.'), findsNothing);
    await tester.tap(find.text('Restock Suggestions'));
    await tester.pumpAndSettle();
    expect(find.text('No restock suggestions right now.'), findsOneWidget);

    changes.addError(StateError('synthetic inventory failure'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Inventory is unavailable'), findsOneWidget);
    expect(find.text('Fresh Milk'), findsNothing);
    expect(find.byType(LocalRestockReminder), findsNothing);
    await tester.pumpWidget(discover(next, firstRepository));
    expect(
      find.textContaining('workspace access was not verified'),
      findsOneWidget,
    );
    expect(firstSource.watches, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reads only the verified cafe and renders scoped insights', (
    tester,
  ) async {
    final source = _InventorySource(Stream.value([_item()]));

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();

    expect(source.watchedPath, 'cafes/ai-cafe/inventory');
    expect(find.text('Fresh Milk'), findsWidgets);
    expect(find.text('Smart Restock Suggestions'), findsOneWidget);
  });

  testWidgets('empty cafe shows normal inventory guidance', (tester) async {
    final source = _InventorySource(Stream.value(const []));

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();

    expect(
      find.text('Add inventory items first to get AI insights.'),
      findsOneWidget,
    );
    expect(find.textContaining('Inventory is unavailable'), findsNothing);
  });

  testWidgets('loading and repository errors remain distinguishable', (
    tester,
  ) async {
    final controller = StreamController<List<WorkspaceInventoryDocument>>();
    addTearDown(controller.close);

    await tester.pumpWidget(_app(_InventorySource(controller.stream)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    controller.addError(StateError('permission denied'));
    await tester.pump();
    expect(
      find.text(
        'Inventory is unavailable. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('unsafe AI actions are visibly disabled and do not run', (
    tester,
  ) async {
    final source = _InventorySource(Stream.value([_item()]));

    await tester.pumpWidget(_app(source));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Generate Recipes'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Restock Advice'),
          )
          .onPressed,
      isNull,
    );
    expect(
      find.textContaining('Recipe generation is not available yet'),
      findsOneWidget,
    );
  });

  testWidgets('missing verified context fails closed without inventory access', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SuggestionsPage()),
    );

    expect(
      find.text(
        'AI Insights is unavailable because workspace access was not verified.',
      ),
      findsOneWidget,
    );
  });
  for (final role in CafeRole.values) {
    testWidgets('${role.name} verified context is accepted', (tester) async {
      final session = _context(role: role);
      final source = _InventorySource(Stream.value([_item()]));
      final repo = WorkspaceInventoryRepository(
        session: session,
        dataSource: source,
      );
      await tester.pumpWidget(_page(session, repo));
      await tester.pumpAndSettle();
      expect(source.watchedPath, 'cafes/ai-cafe/inventory');
      expect(find.text('Fresh Milk'), findsWidgets);
    });
  }

  testWidgets('mismatched and missing page sessions never subscribe', (
    tester,
  ) async {
    final source = _InventorySource(Stream.value([_item()]));
    final repo = WorkspaceInventoryRepository(
      session: _context(),
      dataSource: source,
    );
    for (final session in [_context(), null]) {
      await tester.pumpWidget(_page(session, repo));
      await tester.pumpAndSettle();
      expect(source.watches, 0);
      expect(find.text('Fresh Milk'), findsNothing);
      expect(find.text('Retry'), findsNothing);
    }
  });

  for (final change in ['identity', 'account', 'cafe', 'generation']) {
    for (final populated in [false, true]) {
      testWidgets(
        '$change replacement clears ${populated ? 'published' : 'pending'} inventory and child state',
        (tester) async {
          final oldEvents =
              StreamController<List<WorkspaceInventoryDocument>>();
          final newEvents =
              StreamController<List<WorkspaceInventoryDocument>>();
          final oldSession = _context();
          final nextSession = _context(
            uid: change == 'account' ? 'other-user' : 'staff-a',
            cafe: change == 'cafe' ? 'other-cafe' : 'ai-cafe',
            generation: change == 'generation' ? 2 : 1,
          );
          final oldRepo = WorkspaceInventoryRepository(
            session: oldSession,
            dataSource: _InventorySource(oldEvents.stream),
          );
          final nextSource = _InventorySource(newEvents.stream);
          final nextRepo = WorkspaceInventoryRepository(
            session: nextSession,
            dataSource: nextSource,
          );
          await tester.pumpWidget(_page(oldSession, oldRepo));
          if (populated) {
            oldEvents.add([_item()]);
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey('preview-sample-recipes')),
            );
            await tester.pumpAndSettle();
            expect(find.byType(RecipeDemoResult), findsOneWidget);
          }
          await tester.pumpWidget(_page(nextSession, nextRepo));
          expect(find.text('Fresh Milk'), findsNothing);
          expect(find.byType(RecipeDemoResult), findsNothing);
          oldEvents.add([_item()]);
          await tester.pump();
          expect(find.text('Fresh Milk'), findsNothing);
          newEvents.add(const []);
          await tester.pumpAndSettle();
          expect(
            find.text('Add inventory items first to get AI insights.'),
            findsOneWidget,
          );
          expect(find.byType(RecipeDemoResult), findsNothing);
          expect(nextSource.watches, 1);
          expect(
            nextSource.watchedPath,
            'cafes/${nextSession.cafeId}/inventory',
          );
          await tester.pumpWidget(const SizedBox());
          unawaited(oldEvents.close());
          unawaited(newEvents.close());
        },
      );
    }
  }

  testWidgets('replacement with old repository fails closed', (tester) async {
    final session = _context();
    final source = _InventorySource(Stream.value([_item()]));
    final repo = WorkspaceInventoryRepository(
      session: session,
      dataSource: source,
    );
    await tester.pumpWidget(_page(session, repo));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_page(_context(), repo));
    await tester.pumpAndSettle();
    expect(find.text('Fresh Milk'), findsNothing);
    expect(source.watches, 1);
  });

  for (final populated in [false, true]) {
    testWidgets(
      'invalidated context hides ${populated ? 'published' : 'pending'} insights and cannot retry',
      (tester) async {
        final events = StreamController<List<WorkspaceInventoryDocument>>();
        final session = _context();
        final source = _InventorySource(events.stream);
        final repo = WorkspaceInventoryRepository(
          session: session,
          dataSource: source,
        );
        await tester.pumpWidget(_page(session, repo));
        if (populated) {
          events.add([_item()]);
          await tester.pumpAndSettle();
        }
        session.invalidate();
        events.add([_item()]);
        await tester.pumpWidget(_page(session, repo));
        await tester.pumpAndSettle();
        expect(find.text('Fresh Milk'), findsNothing);
        expect(find.text('Retry'), findsNothing);
        expect(source.watches, 1);
        await tester.pumpWidget(const SizedBox());
        unawaited(events.close());
      },
    );
  }

  testWidgets(
    'retry uses replacement context and never accumulates listeners',
    (tester) async {
      final first = _context();
      final next = _context(cafe: 'other-cafe');
      final oldSource = _RetrySource();
      final newSource = _RetrySource();
      final oldRepo = WorkspaceInventoryRepository(
        session: first,
        dataSource: oldSource,
      );
      final newRepo = WorkspaceInventoryRepository(
        session: next,
        dataSource: newSource,
      );
      await tester.pumpWidget(_page(first, oldRepo));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      await tester.pumpWidget(_page(next, newRepo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Fresh Milk'), findsWidgets);
      expect(oldSource.paths, ['cafes/ai-cafe/inventory']);
      expect(newSource.paths, [
        'cafes/other-cafe/inventory',
        'cafes/other-cafe/inventory',
      ]);
      expect(oldSource.active, 0);
      expect(newSource.active, 1);
      expect(newSource.maximum, 1);
      await tester.pumpWidget(_page(next, newRepo));
      await tester.pumpAndSettle();
      expect(newSource.paths.length, 2);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(newSource.active, 0);
    },
  );

  testWidgets('captured Retry refuses invalidated sessions', (tester) async {
    final session = _context();
    final source = _RetrySource();
    final repo = WorkspaceInventoryRepository(
      session: session,
      dataSource: source,
    );
    await tester.pumpWidget(_page(session, repo));
    await tester.pumpAndSettle();
    final retry = tester
        .widget<OutlinedButton>(
          find.byKey(const ValueKey('discover-inventory-retry')),
        )
        .onPressed!;
    session.invalidate();
    retry();
    await tester.pump();
    expect(source.paths.length, 1);
    expect(find.text('Fresh Milk'), findsNothing);
  });

  testWidgets('logout removes pending workspace content', (tester) async {
    final events = StreamController<List<WorkspaceInventoryDocument>>();
    final session = _context();
    await tester.pumpWidget(
      _page(
        session,
        WorkspaceInventoryRepository(
          session: session,
          dataSource: _InventorySource(events.stream),
        ),
      ),
    );
    session.invalidate();
    await tester.pumpWidget(const MaterialApp(home: Text('Signed out')));
    events.add([_item()]);
    await tester.pumpAndSettle();
    expect(find.text('Signed out'), findsOneWidget);
    expect(find.text('Fresh Milk'), findsNothing);
    expect(tester.takeException(), isNull);
    unawaited(events.close());
  });

  for (final role in CafeRole.values) {
    for (final sameWorkspace in [true, false]) {
      testWidgets(
        'Discover exposes no Saved Recipes route for $role ($sameWorkspace)',
        (tester) async {
          final session = _context(role: role);
          final fixture = _SavedRecipeFixture(
            sameWorkspace ? session : _context(),
          );
          final source = _InventorySource(Stream.value([_item()]));
          await tester.pumpWidget(
            _savedPage(session, source, fixture.repository),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('discover-saved-recipes')),
            findsNothing,
          );
          expect(find.text('Fresh Milk'), findsWidgets);
          expect(fixture.reads, 0);
          expect(fixture.reconciles, 0);
          await tester.pumpWidget(const SizedBox.shrink());
          await fixture.dispose();
        },
      );
    }
  }
}

WorkspaceSession _context({
  String cafe = 'ai-cafe',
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

Widget _page(WorkspaceSession? session, WorkspaceInventoryRepository repo) =>
    MaterialApp(
      theme: AppTheme.light,
      home: SuggestionsPage(workspaceSession: session, repository: repo),
    );

class _RetrySource implements WorkspaceInventoryDataSource {
  final paths = <String>[];
  int active = 0, maximum = 0;
  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) =>
      throw StateError('Unexpected read');
  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) {
    paths.add(path);
    final fail = paths.length == 1;
    late StreamController<List<WorkspaceInventoryDocument>> controller;
    controller = StreamController(
      onListen: () {
        active++;
        if (active > maximum) maximum = active;
        if (fail) {
          controller.addError(StateError('private backend detail'));
        } else {
          controller.add([_item()]);
        }
      },
      onCancel: () {
        active--;
      },
    );
    return controller.stream;
  }
}

Widget _savedPage(
  WorkspaceSession session,
  _InventorySource source,
  saved.WorkspaceSavedRecipeRepository repository,
) => MaterialApp(
  theme: AppTheme.light,
  home: SuggestionsPage(
    workspaceSession: session,
    repository: WorkspaceInventoryRepository(
      session: session,
      dataSource: source,
    ),
    savedRecipesRepository: repository,
  ),
);

class _SavedRecipeFixture
    implements saved.SavedRecipeReadPort, saved.SavedRecipeObservationPort {
  final WorkspaceSession workspace;
  final StreamController<saved.SavedRecipeSession?> _changes =
      StreamController<saved.SavedRecipeSession?>.broadcast(sync: true);
  late final saved.SavedRecipeSession session;
  late final saved.WorkspaceSavedRecipeRepository repository;
  int reads = 0, reconciles = 0;

  _SavedRecipeFixture(this.workspace) {
    session = saved.SavedRecipeSession(
      projectId: 'velora-spark-test',
      uid: workspace.uid,
      revision: 1,
      emailVerified: true,
      workspace: workspace,
    );
    repository = saved.WorkspaceSavedRecipeRepository(
      pilotPolicy: _normalPolicy,
      readPort: this,
      observationPort: this,
      currentSession: () => session,
      sessionChanges: _changes.stream,
    );
  }

  @override
  Future<Object?> read(
    saved.SavedRecipeSession requestSession,
    String operation,
    Map<String, Object?> request,
  ) async {
    reads++;
    if (operation == 'list') return _savedList([_savedSummary()]);
    return _savedGet();
  }

  @override
  Future<Object?> reconcile(
    saved.SavedRecipeSession requestSession,
    Map<String, Object?> request,
  ) async {
    reconciles++;
    throw StateError('Reconciliation must not be dispatched by this bridge.');
  }

  void invalidate() => _changes.add(null);
  Future<void> dispose() =>
      _changes.isClosed ? Future.value() : _changes.close();
}

Map<String, Object?> _savedList(List<Object?> items) => {
  'schemaVersion': 1,
  'cafeId': 'ai-cafe',
  'items': items,
  'nextCursor': null,
};

Map<String, Object?> _savedSummary() => {
  'recipeId': 'recipe_${'a' * 64}',
  'title': 'Iced Latte',
  'source': 'workspace-submitted',
  'provenanceEvidence': 'unverified-attribution',
  'submittedAttribution': {
    'kind': 'sample',
    'provider': null,
    'ticketId': null,
  },
  'version': 1,
  'isArchived': false,
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-01-01T00:00:00.000Z',
};

Map<String, Object?> _savedRecipe() => {
  'schemaVersion': 1,
  'projectId': 'velora-spark-test',
  'cafeId': 'ai-cafe',
  'recipeId': 'recipe_${'a' * 64}',
  'contentDigest': 'b' * 64,
  'recipe': {
    'title': 'Iced Latte',
    'ingredients': [
      {'itemId': 'milk-a', 'quantity': 1, 'unit': 'L'},
    ],
    'steps': ['Mix and serve.'],
    'whyRecommended': 'Uses the current cafe inventory.',
  },
  'source': 'workspace-submitted',
  'provenanceEvidence': 'unverified-attribution',
  'submittedAttribution': {
    'kind': 'sample',
    'provider': null,
    'ticketId': null,
  },
  'createdBy': 'staff-a',
  'updatedBy': 'staff-a',
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-01-01T00:00:00.000Z',
  'version': 1,
  'isArchived': false,
  'archivedBy': null,
  'archivedAt': null,
};

Map<String, Object?> _savedGet() => {
  'schemaVersion': 1,
  'cafeId': 'ai-cafe',
  'item': _savedRecipe(),
};

// VELORA AI Batch 02B: deterministic forecast qualification.
void _registerForecast02BTests() {
  final now = DateTime.utc(2026, 12, 25, 4);

  String date(int day) => '2026-12-${day.toString().padLeft(2, '0')}';

  String eventId(int id) => id.toRadixString(16).padLeft(64, '0');

  Map<String, dynamic> sale(int day, int quantity, {int? id}) => {
    'eventId': eventId(id ?? day),
    'menuId': 'menu-latte',
    'menuName': 'Cafe Latte',
    'businessDate': date(day),
    'quantity': quantity,
    'revenueSen': quantity * 1000,
    'type': 'sale',
    'originalEventId': null,
  };

  Map<String, dynamic> reversal(
    Map<String, dynamic> original, {
    int id = 900,
  }) => {
    ...original,
    'eventId': eventId(id),
    'type': 'reversal',
    'originalEventId': original['eventId'],
    'quantity': -(original['quantity'] as int),
    'revenueSen': -(original['revenueSen'] as int),
  };

  List<Map<String, dynamic>> series(
    int Function(int day) quantity, {
    int start = 5,
    int end = 24,
  }) => [for (var day = start; day <= end; day++) sale(day, quantity(day))];

  List<forecast02b.BusinessDemandForecast> run(
    List<Map<String, dynamic>> events, {
    bool complete = true,
    String month = '2026-12',
    bool operatingDays = false,
  }) => forecast02b.businessDemandForecasts(
    {
      'month': month,
      'coverage': {'salesComplete': complete},
      'salesHistory': events,
    },
    now: now,
    useObservedOperatingDays: operatingDays,
  );

  test(
    'Insights operating days retain per-menu zeroes and exclude unobserved days',
    () {
      final cancelled = sale(21, 4);
      final otherMenu = {
        ...sale(20, 2, id: 901),
        'menuId': 'menu-tea',
        'menuName': 'Tea',
      };
      final events = [
        ...series((_) => 4, end: 19),
        otherMenu,
        cancelled,
        reversal(cancelled),
        sale(24, 4),
        sale(now.day, 500, id: 902),
      ];
      final latte = run(
        events,
        operatingDays: true,
      ).singleWhere((forecast) => forecast.menuId == 'menu-latte');
      expect(latte.historical[date(20)], 0);
      expect(latte.historical.containsKey(date(21)), isFalse);
      expect(latte.historical.containsKey(date(22)), isFalse);
      expect(latte.historical.containsKey(date(now.day)), isFalse);
      expect(run(events, operatingDays: true, complete: false), isEmpty);
      expect(run(events.take(5).toList(), operatingDays: true), isEmpty);
    },
  );

  test('MAPE unavailable when a validation actual is zero', () {
    final result = run(
      [
        ...series((_) => 4, end: 20),
        {...sale(21, 2, id: 901), 'menuId': 'another-menu'},
      ],
      operatingDays: true,
    ).singleWhere((forecast) => forecast.menuId == 'menu-latte');
    expect(result.historical[date(21)], 0);
    expect(result.mape, isNull);
    expect(result.mae, greaterThan(0));
  });

  group('V45 month boundary', () {
    final instant = DateTime.utc(2027, 1, 1, 16);
    final current = <String, Object?>{
      'cafeId': 'cafe-a',
      'month': '2027-01',
      'coverage': {'salesComplete': true},
      'salesHistory': [
        {...sale(1, 10, id: 101), 'businessDate': '2027-01-01'},
        {...sale(2, 900, id: 102), 'businessDate': '2027-01-02'},
      ],
    };
    final prior = <String, Object?>{
      'cafeId': 'cafe-a',
      'month': '2026-12',
      'coverage': {'salesComplete': true},
      'salesHistory': series(
        (_) => 10,
        start: 17,
        end: 31,
      ).where((event) => event['businessDate'] != '2026-12-23').toList(),
    };

    test('December reporting produces January targets at year end', () {
      final forecast = forecast02b
          .businessDemandForecasts(
            {...prior, 'salesHistory': series((_) => 10, start: 16, end: 30)},
            now: DateTime.utc(2026, 12, 31, 4),
            useObservedOperatingDays: true,
          )
          .single;
      expect(forecast.daily.keys.first, '2027-01-01');
      expect(forecast.daily.keys.last, '2027-01-07');
      expect(forecast.daily, hasLength(7));
      expect(forecast.total, 70);
    });

    test('empty January retains eligible December forecast evidence', () {
      final forecast = forecast02b.businessDemandForecasts(
        {...current, 'salesHistory': <Object>[]},
        now: instant,
        previousMonth: prior,
        useObservedOperatingDays: true,
      ).single;
      expect(forecast.daily.keys.first, '2027-01-03');
      expect(forecast.historical, isNotEmpty);
      expect(forecast.historical.keys, everyElement(startsWith('2026-12-')));
      expect(forecast.observations, forecast.historical.length);
    });
    test(
      'joins December and January without filling a missing day or using today',
      () {
        expect(forecast02b.businessForecastPriorMonth(instant), '2026-12');
        final result = forecast02b
            .businessDemandForecasts(
              current,
              now: instant,
              previousMonth: prior,
            )
            .single;
        expect(result.observations, 15);
        expect(result.daily.keys.first, '2027-01-03');
        expect(result.daily.keys.last, '2027-01-09');
        expect(result.daily.values, everyElement(10));
      },
    );

    test(
      'withholds forecast for mismatched workspace, month, coverage or duplicate IDs',
      () {
        for (final invalid in [
          {...prior, 'cafeId': 'cafe-b'},
          {...prior, 'month': '2026-11'},
          {
            ...prior,
            'coverage': {'salesComplete': false},
          },
          {
            ...prior,
            'salesHistory': [
              ...(prior['salesHistory'] as List),
              sale(31, 10, id: 101),
            ],
          },
        ]) {
          expect(
            forecast02b.businessDemandForecasts(
              current,
              now: instant,
              previousMonth: invalid,
            ),
            isEmpty,
          );
        }
      },
    );

    test(
      'same-day name snapshots resolve consistently across input ordering',
      () {
        final events = [
          ...series((_) => 10),
          {...sale(24, 1, id: 110), 'menuName': 'Renamed'},
        ];
        expect(run(events).single.menuName, 'Renamed');
        expect(run(events.reversed.toList()).single.menuName, 'Renamed');
      },
    );
  });

  group('AI Batch 02B forecast regression', () {
    test('constant demand selects moving average', () {
      final result = run(series((_) => 10)).single;

      expect(result.model, 'moving-average');
      expect(result.observations, 20);
      expect(result.validationObservations, 4);
      expect(result.mae, closeTo(0, 0.000001));
      expect(result.rmse, closeTo(0, 0.000001));
      expect(result.mape, closeTo(0, 0.000001));

      expect(result.daily.values, everyElement(10.0));
      expect(result.total, closeTo(70, 0.000001));
    });

    test('linear demand selects linear regression', () {
      final result = run(series((day) => day * 2)).single;

      expect(result.model, 'linear-regression');
      expect(result.mae, closeTo(0, 0.000001));
      expect(result.rmse, closeTo(0, 0.000001));
      expect(result.daily['2026-12-26'], closeTo(52, 0.000001));
    });

    test('decreasing demand never predicts negative quantities', () {
      final result = run(series((day) => 25 - day)).single;

      expect(result.model, 'linear-regression');
      expect(result.daily.length, 7);
      expect(result.daily.values, everyElement(0.0));
    });

    test('thirteen observed days are insufficient', () {
      final result = run(series((_) => 10, start: 12));

      expect(result, isEmpty);
    });

    test('fourteen recent observed days qualify', () {
      final result = run(series((_) => 10, start: 11)).single;

      expect(result.observations, 14);
      expect(result.validationObservations, 3);
      expect(result.daily.length, 7);
    });

    test('stale sales history is rejected', () {
      final result = run(series((_) => 10, start: 1, end: 16));

      expect(result, isEmpty);
    });

    test('fully reversed sale is excluded', () {
      final events = series((_) => 10);
      final original = sale(24, 999, id: 800);

      final result = run([...events, original, reversal(original)]).single;

      expect(result.observations, 20);
      expect(result.daily.values, everyElement(10.0));
      expect(result.total, closeTo(70, 0.000001));
    });

    test('fully reversed observation is not a zero demand day', () {
      final events = series((_) => 10, start: 11);

      final result = run([...events, reversal(events.first)]);

      expect(result, isEmpty);
    });

    test('missing days are not zero demand', () {
      final events = series(
        (_) => 10,
      ).where((event) => event['businessDate'] != '2026-12-10').toList();

      final result = run(events).single;

      expect(result.observations, 19);
      expect(result.daily.values, everyElement(10.0));
    });

    test('zero quantity is rejected by the current contract', () {
      final result = run([...series((_) => 10), sale(24, 0, id: 801)]);

      expect(result, isEmpty);
    });

    test('today sales are excluded from forecast training', () {
      final result = run([...series((_) => 10), sale(25, 999)]).single;

      expect(result.observations, 20);
      expect(result.daily.values, everyElement(10.0));
    });

    test('incomplete sales coverage returns no forecast', () {
      expect(run(series((_) => 10), complete: false), isEmpty);
    });

    test('forecast begins tomorrow and crosses month boundary', () {
      final result = run(series((_) => 10)).single;

      expect(result.daily.keys.toList(), [
        '2026-12-26',
        '2026-12-27',
        '2026-12-28',
        '2026-12-29',
        '2026-12-30',
        '2026-12-31',
        '2027-01-01',
      ]);
    });

    test('invalid reversal fails closed', () {
      final events = series((_) => 10);
      final invalid = reversal(events.first)..['quantity'] = -1;

      expect(run([...events, invalid]), isEmpty);
    });

    test('duplicate event identity fails closed', () {
      final events = series((_) => 10);

      expect(run([...events, events.first]), isEmpty);
    });

    test('unsorted events produce identical forecast results', () {
      final events = series((day) => day * 2);

      final sorted = run(events).single;
      final reversed = run(events.reversed.toList()).single;

      expect(reversed.model, sorted.model);
      expect(reversed.daily, sorted.daily);
      expect(reversed.mae, sorted.mae);
      expect(reversed.rmse, sorted.rmse);
      expect(reversed.mape, sorted.mape);
    });

    test('wrong monthly snapshot is rejected', () {
      expect(run(series((_) => 10), month: '2026-11'), isEmpty);
    });

    test('chronological holdout does not use future observations', () {
      final result = run(series((day) => day <= 20 ? 10 : 20)).single;

      expect(result.validationObservations, 4);
      expect(result.mae, greaterThan(0));
      expect(result.rmse, greaterThan(0));
      expect(result.mape, isNotNull);
      expect(result.mape!, greaterThan(0));
      expect(result.mape, closeTo(result.mae / 20 * 100, 0.000001));
    });
  });
}

// VELORA AI Batch 03: synthetic rolling-origin model evaluation.
// Test-only reference predictors. Production algorithms remain unchanged.

void _registerForecast03Tests() {
  final now = DateTime.utc(2026, 12, 25, 4);

  double naive(List<double> history) => history.last;

  double average(List<double> history) {
    final recent = history.length > 7
        ? history.sublist(history.length - 7)
        : history;

    return recent.reduce((a, b) => a + b) / recent.length;
  }

  double regression(List<double> history, {int stepsAfterHistory = 0}) {
    final n = history.length;
    final meanX = (n - 1) / 2;
    final meanY = history.reduce((a, b) => a + b) / n;

    var numerator = 0.0;
    var denominator = 0.0;

    for (var i = 0; i < n; i++) {
      final dx = i - meanX;
      numerator += dx * (history[i] - meanY);
      denominator += dx * dx;
    }

    final slope = numerator / denominator;
    final prediction = meanY + slope * (n + stepsAfterHistory - meanX);

    return evaluation03_math.max(0.0, prediction);
  }

  ({double mae, double rmse, double mape, int count}) evaluate(
    List<double> values,
    double Function(List<double>) predictor,
  ) {
    final split = (values.length * 0.8).floor();

    var absolute = 0.0;
    var squared = 0.0;
    var percentage = 0.0;
    var count = 0;

    for (var i = split; i < values.length; i++) {
      // Only observations strictly before the target are available.
      final history = values.sublist(0, i);
      final prediction = predictor(history);
      final actual = values[i];

      expect(prediction.isFinite, isTrue);
      expect(prediction, greaterThanOrEqualTo(0));
      expect(actual, greaterThan(0));

      final error = actual - prediction;

      absolute += error.abs();
      squared += error * error;
      percentage += (error / actual).abs();
      count++;
    }

    return (
      mae: absolute / count,
      rmse: evaluation03_math.sqrt(squared / count),
      mape: percentage / count * 100,
      count: count,
    );
  }

  final patterns = <String, List<double>>{
    'constant': List<double>.filled(20, 10),
    'increasing': List<double>.generate(20, (i) => (10 + i * 2).toDouble()),
    'decreasing': List<double>.generate(20, (i) => (45 - i * 2).toDouble()),
    'fluctuating': [
      for (var i = 0; i < 20; i++) [8.0, 14.0, 10.0, 20.0, 12.0][i % 5],
    ],
    'sudden-change': [for (var i = 0; i < 20; i++) i < 16 ? 10.0 : 25.0],
  };

  final predictors = <String, double Function(List<double>)>{
    'naive': naive,
    'moving-average': average,
    'linear-regression': regression,
  };

  group('V45 seven-day rolling-origin evaluation', () {
    for (final entry in patterns.entries) {
      test('seven-day holdout for ${entry.key}', () {
        final values = [
          // Keep recorded sales positive through the third origin and holdout.
          if (entry.key == 'decreasing')
            for (var i = 0; i < 34; i++) (67 - i * 2).toDouble()
          else ...[
            ...entry.value,
            for (var i = 20; i < 34; i++)
              switch (entry.key) {
                'increasing' => (10 + i * 2).toDouble(),
                'fluctuating' => entry.value[i % 5],
                _ => entry.value.last,
              },
          ],
        ];
        final errors = <String, List<double>>{
          for (final name in predictors.keys) name: [],
        };
        final actuals = <double>[];

        for (final origin in [14, 20, 26]) {
          final training = values.take(origin).toList();
          final moving = [...training];
          final expected = <String, List<double>>{
            for (final name in predictors.keys) name: [],
          };
          // Production bridges the current day, then publishes tomorrow to +7.
          for (var offset = 0; offset <= 7; offset++) {
            final mean = average(moving);
            moving.add(mean);
            if (offset == 0) continue;
            final actual = values[origin + offset];
            actuals.add(actual);
            for (final prediction in {
              'naive': naive(training),
              'moving-average': mean,
              'linear-regression': regression(
                training,
                stepsAfterHistory: offset,
              ),
            }.entries) {
              expected[prediction.key]!.add(prediction.value);
              errors[prediction.key]!.add((actual - prediction.value).abs());
            }
          }
          final production = forecast02b.businessDemandForecasts({
            'month': '2026-12',
            'coverage': {'salesComplete': true},
            'salesHistory': [
              for (var i = 0; i < training.length; i++)
                <String, Object?>{
                  'eventId': (i + 1).toRadixString(16).padLeft(64, '0'),
                  'menuId': 'evaluation-menu',
                  'menuName': 'Synthetic Menu',
                  'businessDate':
                      '2026-12-${(i + 1).toString().padLeft(2, '0')}',
                  'quantity': training[i].toInt(),
                  'revenueSen': training[i].toInt() * 100,
                  'type': 'sale',
                  'originalEventId': null,
                },
            ],
          }, now: DateTime.utc(2026, 12, origin + 1)).single;
          expect(production.observations, origin);
          final selected = expected[production.model]!;
          for (var i = 0; i < selected.length; i++) {
            expect(
              production.daily.values.elementAt(i),
              closeTo(selected[i], .000001),
            );
          }
        }

        expect(actuals, hasLength(21));
        for (final record in errors.entries) {
          final values = record.value;
          expect(values, hasLength(actuals.length));
          final mae = values.reduce((a, b) => a + b) / values.length;
          final rmse = evaluation03_math.sqrt(
            values.map((e) => e * e).reduce((a, b) => a + b) / values.length,
          );
          final mape = actuals.any((value) => value == 0)
              ? null
              : 100 *
                    List.generate(
                      values.length,
                      (i) => values[i] / actuals[i],
                    ).reduce((a, b) => a + b) /
                    values.length;
          debugPrint(
            'V45_METRIC|${entry.key}|${record.key}|21|'
            '${mae.toStringAsFixed(6)}|${rmse.toStringAsFixed(6)}|'
            '${mape?.toStringAsFixed(6) ?? "unavailable"}',
          );
        }
      });
    }
  });

  group('AI Batch 03 baseline evaluation', () {
    for (final entry in patterns.entries) {
      test('evaluate ${entry.key} demand', () {
        final values = entry.value;

        final scores = {
          for (final model in predictors.entries)
            model.key: evaluate(values, model.value),
        };

        final sales = [
          for (var i = 0; i < values.length; i++)
            <String, dynamic>{
              'eventId': (i + 1).toRadixString(16).padLeft(64, '0'),
              'menuId': 'evaluation-menu',
              'menuName': 'Synthetic Menu',
              'businessDate': '2026-12-${(i + 5).toString().padLeft(2, '0')}',
              'quantity': values[i].toInt(),
              'revenueSen': values[i].toInt() * 1000,
              'type': 'sale',
              'originalEventId': null,
            },
        ];

        final actual = forecast02b.businessDemandForecasts({
          'month': '2026-12',
          'coverage': {'salesComplete': true},
          'salesHistory': sales,
        }, now: now).single;

        final ma = scores['moving-average']!;
        final lr = scores['linear-regression']!;

        final useAverage =
            ma.mae < lr.mae || (ma.mae == lr.mae && ma.rmse <= lr.rmse);

        final expectedModel = useAverage
            ? 'moving-average'
            : 'linear-regression';

        final selected = scores[actual.model]!;

        expect(actual.model, expectedModel);
        expect(actual.observations, 20);
        expect(actual.validationObservations, 4);
        expect(actual.mae, closeTo(selected.mae, 0.000001));
        expect(actual.rmse, closeTo(selected.rmse, 0.000001));
        expect(actual.mape, closeTo(selected.mape, 0.000001));

        if (entry.key == 'constant') {
          for (final score in scores.values) {
            expect(score.mae, closeTo(0, 0.000001));
            expect(score.rmse, closeTo(0, 0.000001));
          }
        }

        if (entry.key == 'increasing' || entry.key == 'decreasing') {
          expect(lr.mae, closeTo(0, 0.000001));
          expect(lr.rmse, closeTo(0, 0.000001));
        }

        for (final score in scores.entries) {
          final s = score.value;

          expect(s.count, 4);

          debugPrint(
            'AI03_METRIC|${entry.key}|${score.key}|'
            '${s.count}|${s.mae.toStringAsFixed(8)}|'
            '${s.rmse.toStringAsFixed(8)}|'
            '${s.mape.toStringAsFixed(8)}',
          );
        }

        debugPrint(
          'AI03_SELECTED|${entry.key}|${actual.model}|'
          '${actual.mae.toStringAsFixed(8)}|'
          '${actual.rmse.toStringAsFixed(8)}',
        );
      });
    }
  });
}
