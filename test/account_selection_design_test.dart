import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/screens/auth/account_selection_page.dart';

void main() {
  const proceed = ValueKey('account-continue');

  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(852, 393),
    const Size(768, 1024),
    const Size(1280, 800),
  ]) {
    for (final scale in [1.0, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('Account selection fits $size scale $scale dark $dark', (
          tester,
        ) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? ThemeData.dark() : ThemeData.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: const AccountSelectionPage(
                ownerEnabled: true,
                staffEnabled: true,
                showLogin: false,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byKey(proceed));
          await tester.pumpAndSettle();
          expect(find.byKey(proceed).hitTestable(), findsOneWidget);
          expect(
            tester.getSize(find.byKey(proceed)).height,
            greaterThanOrEqualTo(48),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  for (final role in ['owner', 'staff']) {
    testWidgets('$role requires Continue before callback', (tester) async {
      final events = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAccountSelectionPage(
                  context,
                  onOwner: () => events.add('owner'),
                  onStaff: () => events.add('staff'),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('account-$role')));
      await tester.pumpAndSettle();
      expect(events, isEmpty);

      await tester.ensureVisible(find.byKey(proceed));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(proceed));
      await tester.pumpAndSettle();
      expect(events, [role]);
    });
  }

  testWidgets('Unavailable roles cannot continue', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AccountSelectionPage(
          ownerEnabled: false,
          staffEnabled: false,
          showLogin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byKey(proceed)).onPressed, isNull);
  });

  testWidgets('Disabled Staff cannot override Owner', (tester) async {
    final events = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAccountSelectionPage(
                context,
                onOwner: () => events.add('owner'),
                onStaff: null,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-staff')));
    await tester.pumpAndSettle();
    expect(events, isEmpty);
    await tester.ensureVisible(find.byKey(proceed));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(proceed));
    await tester.pumpAndSettle();
    expect(events, ['owner']);
  });
}
