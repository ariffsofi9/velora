import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:velora/screens/auth/signup_page.dart';

void main() {
  const sizes = [
    Size(320, 568),
    Size(360, 800),
    Size(398, 852),
    Size(393, 852),
    Size(430, 932),
    Size(768, 1024),
    Size(1024, 768),
    Size(1440, 900),
  ];

  for (final staff in [false, true]) {
    for (final size in sizes) {
      testWidgets('Registration staff=$staff viewport=$size', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);

        for (final scale in [1.0, 2.0]) {
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: SignUpPage(joiningWithInvitation: staff),
            ),
          );

          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          final submit = find.widgetWithText(FilledButton, 'Create Account');

          await tester.scrollUntilVisible(
            submit,
            100,
            scrollable: find
                .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();

          expect(submit.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);

          final login = find.widgetWithText(TextButton, 'Log In');

          await tester.scrollUntilVisible(
            login,
            100,
            scrollable: find
                .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();

          expect(login.hitTestable(), findsOneWidget);

          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          await tester.scrollUntilVisible(
            submit,
            100,
            scrollable: find
                .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();

          expect(submit.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);

          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
        }
      });
    }
  }
}
