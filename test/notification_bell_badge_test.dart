import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/screens/home/widgets_home/notification_bell.dart';

Widget app(int count, {VoidCallback? onTap}) => MaterialApp(
  home: Scaffold(
    body: NotificationBell(unreadCount: count, onTap: onTap),
  ),
);

void main() {
  testWidgets('zero unread hides badge', (tester) async {
    await tester.pumpWidget(app(0));
    final badge = tester.widget<Badge>(find.byType(Badge));
    expect(badge.isLabelVisible, isFalse);
    expect(find.byIcon(Icons.notifications_rounded), findsOneWidget);
  });

  testWidgets('positive unread count displays badge', (tester) async {
    await tester.pumpWidget(app(5));
    expect(find.text('5'), findsOneWidget);
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
  });

  testWidgets('large unread count is capped visually', (tester) async {
    await tester.pumpWidget(app(120));
    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('badge updates when unread count changes', (tester) async {
    await tester.pumpWidget(app(5));
    expect(find.text('5'), findsOneWidget);

    await tester.pumpWidget(app(2));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('5'), findsNothing);

    await tester.pumpWidget(app(0));
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
  });

  testWidgets('notification bell retains tap action', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(3, onTap: () => taps++));
    await tester.tap(find.byIcon(Icons.notifications_rounded));
    expect(taps, 1);
  });
}
