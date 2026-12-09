import 'package:flutter/material.dart';
import 'package:velora/screens/notifications/notification_history_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/screens/notifications/notification_service.dart';
import 'package:velora/services/staff_invitation_service.dart';
import 'package:velora/services/workspace_session.dart';

WorkspaceSession workspace({
  String uid = 'fixture-owner',
  String cafeId = 'fixture-cafe',
  int generation = 0,
}) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: cafeId,
    uid: uid,
    ownerUid: 'fixture-owner',
    role: CafeRole.owner,
    membershipGeneration: generation,
  ),
);

final clock = DateTime(2026, 12, 5, 12);

InventoryItem item({
  int quantity = 2,
  int expiryDays = 2,
  bool archived = false,
}) => InventoryItem(
  id: 'fixture-item',
  name: 'Fixture Ingredient',
  category: 'Other',
  quantity: quantity,
  expiryDate: clock.add(Duration(days: expiryDays)),
  imageUrl: '',
  createdAt: clock,
  lifecycleState: archived
      ? InventoryLifecycleState.archived
      : InventoryLifecycleState.active,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('individual checkbox updates read state and unread count', (
    tester,
  ) async {
    final service = NotificationService(
      session: workspace(),
      isCurrent: () => true,
      now: () => clock,
      deliver: () async {},
    );

    await tester.runAsync(() async {
      await service.observe([item()]);
    });

    expect(service.unreadCount, 2);

    await tester.pumpWidget(
      MaterialApp(home: NotificationHistoryPage(service: service)),
    );
    await tester.pumpAndSettle();

    final checkbox = find.byType(Checkbox).first;
    await tester.scrollUntilVisible(
      checkbox,
      180,
      scrollable: find.byType(Scrollable).first,
    );

    expect(tester.widget<Checkbox>(checkbox).value, isFalse);

    await tester.runAsync(() async {
      await tester.tap(checkbox);
      for (var i = 0; i < 100 && service.unreadCount != 1; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();

    expect(service.unreadCount, 1);
    expect(tester.widget<Checkbox>(checkbox).value, isTrue);

    await tester.scrollUntilVisible(
      find.text('Read all'),
      -180,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.runAsync(() async {
      await tester.tap(find.text('Read all'));
      for (var i = 0; i < 100 && service.unreadCount != 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();

    expect(service.unreadCount, 0);
    expect(find.text('0 unread'), findsOneWidget);
    expect(service.history.length, 2);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });

  testWidgets('View Active Alerts invokes the supplied navigation', (
    tester,
  ) async {
    var opened = 0;

    final service = NotificationService(
      session: workspace(),
      isCurrent: () => true,
      now: () => clock,
      deliver: () async {},
    );

    await tester.runAsync(() async {
      await service.load();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationHistoryPage(
          service: service,
          onViewAlerts: () => opened++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.text('View Active Alerts');

    await tester.scrollUntilVisible(
      button,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(opened, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });

  test('real policies create one batch and suppress repeated alerts', () async {
    var delivered = 0;

    final service = NotificationService(
      session: workspace(),
      isCurrent: () => true,
      now: () => clock,
      deliver: () async {
        delivered++;
      },
    );

    await service.observe([item()]);
    expect(service.history.length, 2);
    expect(service.unreadCount, 2);
    expect(delivered, 1);

    await service.observe([item()]);
    expect(service.history.length, 2);
    expect(delivered, 1);

    await service.markAllRead();
    expect(service.unreadCount, 0);

    await service.clearHistory();
    await service.observe([item()]);
    expect(service.history, isEmpty);
    expect(delivered, 1);

    await service.observe([item(quantity: 20, expiryDays: 20)]);
    await service.observe([item()]);
    expect(service.history.length, 2);
    expect(delivered, 2);

    service.dispose();
  });

  test('history and preferences survive service restart', () async {
    final first = NotificationService(
      session: workspace(),
      isCurrent: () => true,
      now: () => clock,
      deliver: () async {},
    );

    await first.setStockEnabled(false);
    await first.setExpiryEnabled(false);
    await first.observe([item()]);
    expect(first.history.length, 2);
    first.dispose();

    var delivered = 0;

    final second = NotificationService(
      session: workspace(),
      isCurrent: () => true,
      now: () => clock,
      deliver: () async {
        delivered++;
      },
    );

    await second.load();
    expect(second.stockEnabled, isFalse);
    expect(second.expiryEnabled, isFalse);
    expect(second.history.length, 2);

    await second.observe([item()]);
    expect(second.history.length, 2);
    expect(delivered, 0);

    second.dispose();
  });

  test(
    'other account, workspace and membership episode cannot read history',
    () async {
      final original = NotificationService(
        session: workspace(),
        isCurrent: () => true,
        now: () => clock,
        deliver: () async {},
      );

      await original.observe([item()]);

      for (final session in [
        workspace(uid: 'other-account'),
        workspace(cafeId: 'other-workspace'),
        workspace(generation: 1),
      ]) {
        final other = NotificationService(
          session: session,
          isCurrent: () => true,
          now: () => clock,
        );

        await other.load();
        expect(other.storageKey, isNot(original.storageKey));
        expect(other.history, isEmpty);
        other.dispose();
      }

      original.dispose();
    },
  );

  test(
    'archived items and stale authority cannot create notifications',
    () async {
      var current = true;
      var delivered = 0;
      final session = workspace();

      final service = NotificationService(
        session: session,
        isCurrent: () => current,
        now: () => clock,
        deliver: () async {
          delivered++;
        },
      );

      await service.observe([item(archived: true)]);
      expect(service.history, isEmpty);

      await service.observe([item()], isFresh: () => false);
      expect(service.history, isEmpty);

      session.suspendAuthority();
      await service.observe([item()]);
      expect(service.history, isEmpty);

      session.resumeAuthority();
      current = false;
      await service.observe([item()]);
      expect(service.history, isEmpty);
      expect(delivered, 0);

      service.dispose();
    },
  );

  test(
    'expired and out-of-stock alerts use canonical inventory policies',
    () async {
      final service = NotificationService(
        session: workspace(),
        isCurrent: () => true,
        now: () => clock,
        deliver: () async {},
      );

      await service.observe([item(quantity: 0, expiryDays: -1)]);

      expect(
        service.history.map((entry) => entry.title),
        containsAll(['Expired Item', 'Out of Stock']),
      );

      service.dispose();
    },
  );

  test(
    'native invitation handoff is one-time and validates the code',
    () async {
      const channel = MethodChannel('velora/account_links');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final code =
          '${List.filled(32, 'a').join()}.'
          '${List.filled(64, 'b').join()}';
      String? pending = code;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'takeInvitation');
        final result = pending;
        pending = null;
        return result;
      });
      try {
        expect(await takePendingStaffInvitation(), code);
        expect(await takePendingStaffInvitation(), isNull);
        pending = 'invalid-code';
        expect(await takePendingStaffInvitation(), isNull);
      } finally {
        messenger.setMockMethodCallHandler(channel, null);
      }
      expect(await takePendingStaffInvitation(), isNull);
    },
  );

  test('invitation link parser extracts only exact canonical links', () {
    final code =
        '${List.filled(32, 'a').join()}.'
        '${List.filled(64, 'b').join()}';

    final link =
        'https://rest-api.velora-smart-inventory.workers.dev/staff/accept#invite=$code';

    expect(normalizeStaffInvitationInput(link), code);
    expect(normalizeStaffInvitationInput(' $code '), code);

    for (final invalid in [
      '$link?extra=1',
      link.replaceFirst('https:', 'http:'),
      link.replaceFirst('/staff/accept', '/other'),
      link.replaceFirst('workers.dev', 'workers.dev.invalid'),
    ]) {
      expect(normalizeStaffInvitationInput(invalid), invalid);
    }
  });
}
