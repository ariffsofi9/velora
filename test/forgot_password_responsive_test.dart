import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/screens/auth/forgot_password_page.dart';

void main() {
  const sizes = [
    Size(320, 568),
    Size(360, 800),
    Size(393, 852),
    Size(398, 852),
    Size(430, 932),
    Size(768, 1024),
    Size(1024, 768),
    Size(1440, 900),
  ];

  for (final size in sizes) {
    testWidgets('Forgot password responsive viewport=$size', (tester) async {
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
            home: const ForgotPasswordPage(),
          ),
        );

        await tester.pumpAndSettle();

        final field = find.byType(TextFormField);
        final submit = find.byType(FilledButton);
        final footer = find.widgetWithText(TextButton, 'Back to Login');

        expect(field, findsOneWidget);
        expect(submit, findsOneWidget);
        expect(footer, findsOneWidget);
        expect(tester.getSize(field).width, lessThanOrEqualTo(400));
        expect(tester.getSize(field).height, greaterThanOrEqualTo(48));

        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        expect(submit.hitTestable(), findsOneWidget);

        await tester.ensureVisible(footer);
        await tester.pumpAndSettle();
        expect(footer.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);

        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();

        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        expect(field.hitTestable(), findsOneWidget);

        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        expect(submit.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);

        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
      }
    });
  }
}
