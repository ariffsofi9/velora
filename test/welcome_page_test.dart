import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/core/theme/app_tokens.dart';
import 'package:velora/screens/auth/account_selection_page.dart';
import 'package:velora/screens/auth/login_page.dart';
import 'package:velora/screens/auth/splash_page.dart';
import 'package:velora/screens/auth/welcome_page.dart';
import 'package:velora/screens/auth/workspace_gate.dart';
import 'package:velora/services/auth_service.dart';
import 'package:velora/widgets/auth/brand_intro.dart';

class _Session extends Fake implements AuthService {
  Future<bool> result;
  _Session(this.result);
  @override
  Future<bool> canRestoreSession() => result;
}

class _Observer extends NavigatorObserver {
  Route<dynamic>? top;
  @override
  void didChangeTop(
    Route<dynamic> topRoute,
    Route<dynamic>? previousTopRoute,
  ) => top = topRoute;
}

Widget _app(
  Widget child, {
  NavigatorObserver? observer,
  double scale = 1,
  bool reducedMotion = false,
  ThemeMode mode = ThemeMode.light,
}) => MaterialApp(
  theme: AppTheme.light,
  darkTheme: AppTheme.dark,
  themeMode: mode,
  navigatorObservers: [?observer],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      disableAnimations: reducedMotion,
    ),
    child: child!,
  ),
  home: child,
);

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(1280, 800),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Welcome fits $size at text scale $scale', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(_app(const WelcomePage(), scale: scale));
        await tester.pumpAndSettle();
        expect(find.byType(VeloraWordmark), findsOneWidget);
        expect(
          find.text('Smarter Inventory for Your Business'),
          findsOneWidget,
        );
        final button = find.widgetWithText(FilledButton, 'Get Started');
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(button).width, lessThanOrEqualTo(400));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'Get Started opens account selection and Login replaces Welcome',
    (tester) async {
      await tester.pumpWidget(_app(const WelcomePage()));

      final getStarted = find.widgetWithText(FilledButton, 'Get Started');
      await tester.ensureVisible(getStarted);
      await tester.pumpAndSettle();
      expect(getStarted.hitTestable(), findsOneWidget);
      await tester.tap(getStarted);
      await tester.pumpAndSettle();

      expect(find.byType(AccountSelectionPage), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Staff'), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);

      final login = find.descendant(
        of: find.byType(AccountSelectionPage),
        matching: find.widgetWithText(TextButton, 'Log In'),
      );

      await tester.ensureVisible(login);
      await tester.pumpAndSettle();
      expect(login.hitTestable(), findsOneWidget);
      await tester.tap(login);
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);
      expect(
        Navigator.of(tester.element(find.byType(LoginPage))).canPop(),
        isFalse,
      );
    },
  );

  testWidgets(
    'Restorable session opens workspace gate after splash animation completes',
    (tester) async {
      final session = Completer<bool>();
      final observer = _Observer();
      await tester.pumpWidget(
        _app(
          SplashPage(authService: _Session(session.future)),
          observer: observer,
        ),
      );
      expect(find.byType(SplashPage), findsOneWidget);
      final splashRoute = observer.top;
      final splashContext = tester.element(find.byType(SplashPage));

      session.complete(true);
      await tester.idle();

      // Session restoration must not interrupt the intro.
      expect(observer.top, same(splashRoute));

      await tester.pump(const Duration(milliseconds: 1700));
      expect(observer.top, same(splashRoute));
      expect(find.byType(SplashPage), findsOneWidget);

      // Finish the intro without building a real Firebase workspace.
      await tester.pump(const Duration(milliseconds: 200));
      expect(observer.top, isNot(same(splashRoute)));

      final route = observer.top! as MaterialPageRoute<dynamic>;
      expect(route.builder(splashContext), isA<WorkspaceGate>());
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Splash waits for slow session restoration', (tester) async {
    final session = Completer<bool>();

    await tester.pumpWidget(
      _app(SplashPage(authService: _Session(session.future))),
    );

    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(SplashPage), findsOneWidget);
    expect(find.byType(WelcomePage), findsNothing);

    session.complete(false);
    await tester.pumpAndSettle();

    expect(find.byType(SplashPage), findsNothing);
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reduced motion skips the splash animation delay', (
    tester,
  ) async {
    final session = Completer<bool>();
    final observer = _Observer();

    await tester.pumpWidget(
      _app(
        SplashPage(authService: _Session(session.future)),
        observer: observer,
        reducedMotion: true,
      ),
    );

    final splashRoute = observer.top;
    session.complete(false);

    await tester.pump();
    await tester.pump();

    expect(observer.top, isNot(same(splashRoute)));

    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Splash uses dark teal and Welcome retains its light theme', (
    tester,
  ) async {
    final session = Completer<bool>();

    await tester.pumpWidget(
      _app(
        SplashPage(authService: _Session(session.future)),
        mode: ThemeMode.dark,
      ),
    );

    expect(
      Theme.of(tester.element(find.byType(VeloraBrandSymbol))).brightness,
      Brightness.dark,
    );
    final splashTheme = Theme.of(tester.element(find.byType(BrandIntro)));
    expect(splashTheme.scaffoldBackgroundColor, const Color(0xFF101C1D));
    Image brandingImage(Type widgetType) => tester.widget<Image>(
      find.descendant(
        of: find.byType(widgetType),
        matching: find.byType(Image),
      ),
    );

    final symbol = brandingImage(VeloraBrandSymbol);
    expect(symbol.color, isNull);
    expect(
      tester
          .widget<VeloraBrandSymbol>(find.byType(VeloraBrandSymbol))
          .useSplashPalette,
      isTrue,
    );
    expect(
      find.descendant(
        of: find.byType(VeloraBrandSymbol),
        matching: find.byType(ColorFiltered),
      ),
      findsOneWidget,
    );
    expect(symbol.colorBlendMode, BlendMode.srcIn);
    expect(symbol.width, 112);
    expect(symbol.height, 112);

    final wordmark = brandingImage(VeloraWordmark);
    expect(wordmark.color, AppDarkColors.text);
    expect(wordmark.colorBlendMode, BlendMode.srcIn);
    expect(wordmark.height, 30);
    expect(wordmark.fit, BoxFit.contain);

    final assetNames = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => image.image)
        .whereType<AssetImage>()
        .map((image) => image.assetName);
    expect(
      assetNames,
      containsAll([
        'assets/images/brand/symbol-dark.png',
        'assets/images/brand/wordmark-dark.png',
      ]),
    );

    session.complete(false);
    await tester.pumpAndSettle();

    expect(find.byType(WelcomePage), findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(VeloraBrandSymbol))).brightness,
      Brightness.light,
    );

    expect(brandingImage(VeloraBrandSymbol).color, isNull);
    expect(brandingImage(VeloraWordmark).color, isNull);

    // The surrounding MaterialApp still retains the dark theme.
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Restoration waits for a covering route to close', (
    tester,
  ) async {
    final session = Completer<bool>();
    await tester.pumpWidget(
      _app(SplashPage(authService: _Session(session.future))),
    );
    final navigator = Navigator.of(tester.element(find.byType(SplashPage)));
    navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('Covering route')),
      ),
    );
    session.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('Covering route'), findsOneWidget);
    expect(find.byType(WelcomePage), findsNothing);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);
  });

  testWidgets(
    'Session check failure stays on Splash until a successful explicit retry',
    (tester) async {
      final session = Completer<bool>();
      final auth = _Session(session.future);
      await tester.pumpWidget(_app(SplashPage(authService: auth)));
      session.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.byType(WorkspaceGate), findsNothing);
      auth.result = Future.value(false);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.byType(WorkspaceGate), findsNothing);
    },
  );
}
