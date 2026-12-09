import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/animation/app_motion.dart';
import 'package:velora/core/animation/app_page_transition.dart';
import 'package:velora/core/animation/app_step_transition.dart';

Widget stepApp(int step, {bool reduced = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Scaffold(
      body: AppStepTransition(step: step, child: Text('Step $step')),
    ),
  ),
);

void main() {
  test('Shared motion durations remain bounded', () {
    expect(AppMotion.selection.inMilliseconds, 150);
    expect(AppMotion.progress.inMilliseconds, 250);
    expect(AppMotion.step.inMilliseconds, 260);
    expect(AppMotion.page.inMilliseconds, 280);
  });

  testWidgets('Forward and backward motion use opposite directions', (
    tester,
  ) async {
    await tester.pumpWidget(stepApp(0));
    await tester.pumpWidget(stepApp(1));

    final transition = find.descendant(
      of: find.byType(AppStepTransition),
      matching: find.byType(SlideTransition),
    );

    expect(
      tester.widget<SlideTransition>(transition).position.value.dx,
      greaterThan(0),
    );
    expect(find.text('Step 0'), findsNothing);
    expect(find.text('Step 1'), findsOneWidget);

    await tester.pumpAndSettle();

    expect(
      tester.widget<SlideTransition>(transition).position.value,
      Offset.zero,
    );

    await tester.pumpWidget(stepApp(0));

    expect(
      tester.widget<SlideTransition>(transition).position.value.dx,
      lessThan(0),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reduced motion skips step movement', (tester) async {
    await tester.pumpWidget(stepApp(0, reduced: true));
    await tester.pumpWidget(stepApp(1, reduced: true));

    final transition = find.descendant(
      of: find.byType(AppStepTransition),
      matching: find.byType(SlideTransition),
    );

    expect(
      tester.widget<SlideTransition>(transition).position.value,
      Offset.zero,
    );

    expect(find.text('Step 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Rapid step changes retain only the active child', (
    tester,
  ) async {
    await tester.pumpWidget(stepApp(0));
    await tester.pumpWidget(stepApp(1));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpWidget(stepApp(2));
    await tester.pumpWidget(stepApp(0));
    await tester.pumpAndSettle();

    expect(find.text('Step 0'), findsOneWidget);
    expect(find.text('Step 1'), findsNothing);
    expect(find.text('Step 2'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Changing motion preference completes active transition', (
    tester,
  ) async {
    await tester.pumpWidget(stepApp(0));
    await tester.pumpWidget(stepApp(1));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpWidget(stepApp(1, reduced: true));

    final transition = find.descendant(
      of: find.byType(AppStepTransition),
      matching: find.byType(SlideTransition),
    );

    expect(
      tester.widget<SlideTransition>(transition).position.value,
      Offset.zero,
    );
    expect(tester.takeException(), isNull);
  });

  for (final reduced in [false, true]) {
    testWidgets('Page route supports reduced motion: $reduced', (tester) async {
      late Route<void> route;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    route = AppPageTransition.build<void>(
                      context: context,
                      settings: const RouteSettings(name: '/preview'),
                      builder: (_) =>
                          const Scaffold(body: Text('Preview destination')),
                    );
                    Navigator.of(context).push(route);
                  },
                  child: const Text('Open preview'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open preview'));
      await tester.pumpAndSettle();

      expect(find.text('Preview destination'), findsOneWidget);
      expect(route.settings.name, '/preview');
      expect(
        (route as TransitionRoute<void>).transitionDuration,
        reduced ? Duration.zero : AppMotion.page,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
