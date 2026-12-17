import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/screens/auth/account_selection_page.dart';
import 'package:velora/screens/auth/login_page.dart';
import 'package:velora/screens/auth/signup_page.dart';
import 'package:velora/screens/auth/splash_page.dart';
import 'package:velora/screens/auth/welcome_page.dart';
import 'package:velora/widgets/auth/brand_intro.dart';
import 'package:velora/services/auth_service.dart';

class _PreviewSession extends Fake implements AuthService {
  @override
  Future<bool> canRestoreSession() => Completer<bool>().future;
}

Widget _app(Widget child, {double scale = 1, double keyboard = 0}) =>
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          viewInsets: EdgeInsets.only(bottom: keyboard),
        ),
        child: child!,
      ),
      home: child,
    );

void main() {
  testWidgets(
    'Login uses 600 titles/buttons, 500 labels and 400 body/input text',
    (tester) async {
      await tester.pumpWidget(_app(const LoginPage()));
      expect(
        tester.widget<Text>(find.text('Log In').first).style?.fontWeight,
        FontWeight.w600,
      );
      final subtitle = find.text('Welcome back to VELORA');
      final subtitleStyle = DefaultTextStyle.of(
        tester.element(subtitle),
      ).style.merge(tester.widget<Text>(subtitle).style);
      expect(subtitleStyle.fontWeight ?? FontWeight.normal, FontWeight.w400);
      final field = tester.widget<TextField>(find.byType(TextField).first);
      final inputContext = tester.element(find.byType(TextField).first);
      final inputTheme = Theme.of(inputContext);
      final inputStyle = inputTheme.textTheme.bodyLarge!.merge(field.style);

      expect(inputStyle.fontWeight ?? FontWeight.normal, FontWeight.w400);

      final label = find.text('Email address');
      expect(
        tester
            .widgetList<Text>(label)
            .any((text) => text.style?.fontWeight == FontWeight.w500),
        isTrue,
      );

      final hintStyle = inputStyle.merge(field.decoration?.hintStyle);
      expect(hintStyle.fontWeight ?? FontWeight.normal, FontWeight.w400);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.style?.textStyle?.resolve({})?.fontWeight, FontWeight.w600);
    },
  );
  final forms = <String, Widget Function()>{
    'Login': () => const LoginPage(),
    'Register': () => const SignUpPage(),
  };
  for (final entry in forms.entries) {
    for (final width in [320.0, 393.0, 768.0, 1280.0]) {
      testWidgets('${entry.key} fits $width with doubled text and keyboard', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, width == 320 ? 568 : 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(_app(entry.value(), scale: 2, keyboard: 240));
        await tester.pumpAndSettle();
        final submit = find.byType(FilledButton);
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        expect(tester.getSize(submit).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(submit).width, lessThanOrEqualTo(420));
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final width in [320.0, 393.0]) {
    testWidgets('Splash fits $width with doubled text', (tester) async {
      tester.view.physicalSize = Size(width, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          TickerMode(
            enabled: false,
            child: SplashPage(authService: _PreviewSession()),
          ),
          scale: 2,
        ),
      );
      expect(find.byType(VeloraWordmark), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('Login retains password visibility and empty-input validation', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const LoginPage()));
    expect(
      tester.widget<TextField>(find.byType(TextField).last).obscureText,
      isTrue,
    );
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).last).obscureText,
      isFalse,
    );
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.text('Please enter email and password.'), findsOneWidget);
  });

  testWidgets('Account links keep Login/Register navigation functional', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const LoginPage()));
    final signUp = find.widgetWithText(TextButton, 'Sign Up');
    await tester.ensureVisible(signUp);
    await tester.pumpAndSettle();
    expect(signUp.hitTestable(), findsOneWidget);
    await tester.tap(signUp);
    await tester.pumpAndSettle();

    final owner = find.text('Owner');
    await tester.ensureVisible(owner);
    await tester.pumpAndSettle();
    expect(owner.hitTestable(), findsOneWidget);
    await tester.tap(owner);
    await tester.pumpAndSettle();
    expect(find.byType(SignUpPage), findsNothing);
    final proceed = find.byKey(const ValueKey('account-continue'));
    await tester.ensureVisible(proceed);
    await tester.pumpAndSettle();
    await tester.tap(proceed);
    await tester.pumpAndSettle();

    expect(find.byType(SignUpPage), findsOneWidget);
    expect(
      tester.widget<SignUpPage>(find.byType(SignUpPage)).joiningWithInvitation,
      isFalse,
    );

    final login = find.widgetWithText(TextButton, 'Log In');

    await tester.scrollUntilVisible(
      login,
      150,
      scrollable: find
          .descendant(
            of: find.byType(SignUpPage),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 20,
    );

    await tester.pumpAndSettle();
    expect(login.hitTestable(), findsOneWidget);
    await tester.tap(login);
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(SignUpPage, skipOffstage: false), findsNothing);
    expect(find.byType(LoginPage, skipOffstage: false), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(LoginPage))).canPop(),
      isFalse,
    );
  });

  testWidgets('Register retains the Terms validation before account creation', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const SignUpPage()));
    final fields = find.byType(TextField);
    for (final (index, text) in [
      'Example User',
      'example@example.test',
      'test-password',
      'test-password',
    ].indexed) {
      await tester.enterText(fields.at(index), text);
    }
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile).hitTestable(), findsOneWidget);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(
      find.text('Please agree to the Terms & Conditions.'),
      findsOneWidget,
    );
  });

  testWidgets('Welcome scrolls at 2x text and account selection opens Login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(const WelcomePage(), scale: 2));
    final action = find.widgetWithText(FilledButton, 'Get Started');
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
    expect(action.hitTestable(), findsOneWidget);
    await tester.tap(action);
    await tester.pumpAndSettle();

    expect(find.byType(AccountSelectionPage), findsOneWidget);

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
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Capture branded Splash and Welcome at representative sizes',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      await tester.runAsync(() async {
        final fonts = '${Platform.environment['WINDIR']}/Fonts';
        const sdk = String.fromEnvironment('FLUTTER_SDK');
        for (final entry in {
          'Roboto': '$fonts/segoeui.ttf',
          'Georgia': '$fonts/georgia.ttf',
          'MaterialIcons':
              '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        }.entries) {
          final loader = FontLoader(entry.key)
            ..addFont(
              File(
                entry.value,
              ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
            );
          await loader.load();
        }
      });
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        for (final size in [
          const Size(393, 852),
          const Size(768, 1024),
          const Size(852, 393),
          const Size(1280, 800),
        ]) {
          for (final isSplash in [true, false]) {
            tester.view.physicalSize = size;
            tester.view.padding = size.height < 420
                ? const FakeViewPadding(left: 24, right: 24, bottom: 16)
                : const FakeViewPadding(top: 24, bottom: 16);
            final screen = isSplash ? 'splash' : 'welcome';
            final key = GlobalKey();
            await tester.pumpWidget(
              RepaintBoundary(
                key: key,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: theme.copyWith(
                    textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
                    primaryTextTheme: theme.primaryTextTheme.apply(
                      fontFamily: 'Roboto',
                    ),
                  ),
                  home: isSplash
                      ? TickerMode(
                          enabled: false,
                          child: SplashPage(authService: _PreviewSession()),
                        )
                      : const WelcomePage(),
                ),
              ),
            );
            await tester.runAsync(() async {
              final context = tester.element(find.byType(Scaffold).first);
              for (final asset in ['symbol', 'wordmark']) {
                await precacheImage(
                  AssetImage(
                    'assets/images/brand/$asset-${theme.brightness.name}.png',
                  ),
                  context,
                );
              }
            });
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            if (isSplash) {
              final safeBounds = Rect.fromLTRB(
                tester.view.padding.left,
                tester.view.padding.top,
                tester.view.physicalSize.width - tester.view.padding.right,
                tester.view.physicalSize.height - tester.view.padding.bottom,
              );
              for (final child in [
                find.byType(VeloraWordmark),
                find.byType(VeloraBrandSymbol),
              ]) {
                final bounds = tester.getRect(child);
                expect(bounds.left, greaterThanOrEqualTo(safeBounds.left));
                expect(bounds.top, greaterThanOrEqualTo(safeBounds.top));
                expect(bounds.right, lessThanOrEqualTo(safeBounds.right));
                expect(bounds.bottom, lessThanOrEqualTo(safeBounds.bottom));
              }
              expect(
                tester
                    .state<ScrollableState>(find.byType(Scrollable))
                    .position
                    .maxScrollExtent,
                0,
              );
            }
            if (!isSplash) {
              final button = tester.getSize(
                find.widgetWithText(FilledButton, 'Get Started'),
              );
              expect(button.width, lessThanOrEqualTo(400));
              expect(button.height, greaterThanOrEqualTo(48));
            }
            final render =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final image = await render.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final out = Directory(
                '.dart_tool/redesign-responsive/brand-intro-screenshots',
              );
              await out.create(recursive: true);
              await File(
                '${out.path}/$screen-${theme.brightness.name}-${size.width.toInt()}x${size.height.toInt()}.png',
              ).writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        }
      }
      await tester.pumpWidget(const SizedBox());
    },
    skip: !const bool.fromEnvironment('AUTH_SCREENSHOT'),
  );
}
