import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:velora/widgets/dashboard/dashboard_header.dart';
import 'package:velora/screens/settings/widgets_settings/profile_header_card.dart';

void main() {
  testWidgets('dashboard supports the shared avatar slot', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              DashboardHeader(
                notificationBell: SizedBox.shrink(),
                photoUrl: 'https://example.invalid/legacy.jpg',
                avatar: Text('Shared avatar'),
              ),
              DashboardGreeting(firstName: 'Business Owner'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Shared avatar'), findsOneWidget);
    expect(find.byType(CircleAvatar), findsNothing);
    expect(
      find.textContaining(
        RegExp(r'^Good (morning|afternoon|evening), Business Owner\.$'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('profile supports the shared avatar slot', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProfileHeaderCard(
            user: null,
            onEdit: null,
            avatar: Text('Shared avatar'),
          ),
        ),
      ),
    );

    expect(find.text('Shared avatar'), findsOneWidget);
    expect(find.byType(CircleAvatar), findsNothing);
  });

  testWidgets('legacy dashboard remains supported', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              DashboardHeader(notificationBell: SizedBox.shrink()),
              DashboardGreeting(),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(CircleAvatar), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
