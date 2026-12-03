import 'package:flutter/foundation.dart';
import 'package:velora/services/android_pilot_policy.dart';
// Offline Auth and invitation transport doubles; never dispatches network requests.
// ignore_for_file: subtype_of_sealed_class
import 'dart:async';
import 'package:velora/models/cafe_workspace.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/services/staff_invitation_service.dart';
import 'helpers/invitation_firebase.dart';

const ownerContext = CafeWorkspace(
  cafeId: 'a',
  uid: 'actor',
  ownerUid: 'actor',
  role: CafeRole.owner,
);

class _User extends Fake implements User {
  @override
  final String uid;
  bool verified = true;
  void Function()? afterRefresh;
  _User(this.uid);
  @override
  bool get emailVerified => verified;
  @override
  Future<void> reload() async {}
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    afterRefresh?.call();
    return 'synthetic-token';
  }
}

class _Auth extends Fake implements FirebaseAuth {
  User? user = _User('actor');
  final changes = StreamController<User?>.broadcast(sync: true);
  @override
  User? get currentUser => user;
  @override
  Stream<User?> authStateChanges() => changes.stream;
  void change(String? uid) {
    user = uid == null ? null : _User(uid);
    changes.add(user);
  }
}

class _Functions implements StaffInvitationCallable {
  @override
  String get projectId => 'demo-velora-staff';
  final calls = <String>[];
  final payloads = <Map<String, Object>>[];
  Completer<void>? pending;

  @override
  Future<Map<String, dynamic>> call(
    String name,
    Map<String, Object> data,
  ) async {
    calls.add(name);
    payloads.add(data);
    await pending?.future;
    return name == 'createStaffInvitation'
        ? {
            'invitationId': 'a' * 32,
            'code': '${'a' * 32}.${'b' * 64}',
            'expiresAt': '2099-01-01T00:00:00.000Z',
          }
        : {name == 'revokeStaffInvitation' ? 'revoked' : 'joined': true};
  }
}

final _normalPolicy = AndroidPilotPolicy.parse(
  const {},
  isWeb: false,
  platform: TargetPlatform.android,
);

void main() {
  late InvitationFirebase core;
  late _Auth auth;
  late _Functions functions;
  late FirebaseStaffInvitations service;
  setUp(() {
    core = installInvitationFirebase();
    auth = _Auth();
    functions = _Functions();
    service = FirebaseStaffInvitations(
      pilotPolicy: _normalPolicy,
      auth: auth,
      transport: functions,
    );
  });
  tearDown(() async {
    await auth.changes.close();
  });
  test(
    'wrong runtime project always denies create/redeem before dispatch',
    () async {
      core.projectId = 'production';
      await expectLater(
        service.create('staff@example.test', workspace: ownerContext),
        throwsA(
          isA<StaffInvitationFailure>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            false,
          ),
        ),
      );
      await expectLater(
        service.redeem('fixture-code'),
        throwsA(isA<StaffInvitationFailure>()),
      );
      expect(functions.calls, isEmpty);
    },
  );
  group('injected invitation service', () {
    for (final action in ['create', 'revoke']) {
      test(
        '$action sends captured nonzero Owner generation exactly once',
        () async {
          const captured = CafeWorkspace(
            cafeId: 'original',
            uid: 'actor',
            ownerUid: 'actor',
            role: CafeRole.owner,
            membershipGeneration: 7,
          );
          if (action == 'create') {
            await service.create('staff@example.test', workspace: captured);
          } else {
            await service.revoke('fixture-id', workspace: captured);
          }
          expect(functions.calls, ['${action}StaffInvitation']);
          expect(functions.payloads.single['expectedCafeId'], 'original');
          expect(functions.payloads.single['expectedMembershipGeneration'], 7);
        },
      );
    }
    test(
      'create/revoke/redeem use the offline transport with expected request fields',
      () async {
        expect(
          (await service.create(
            'staff@example.test',
            workspace: ownerContext,
          )).code,
          '${'a' * 32}.${'b' * 64}',
        );
        await service.revoke('fixture-id', workspace: ownerContext);
        await service.redeem('fixture-code');
        expect(functions.calls, [
          'createStaffInvitation',
          'revokeStaffInvitation',
          'redeemStaffInvitation',
        ]);
        expect(functions.payloads.first.keys.toSet(), {
          'email',
          'requestId',
          'expectedCafeId',
          'expectedMembershipGeneration',
        });
        expect(functions.payloads.last, {'code': 'fixture-code'});
      },
    );
    test('unverified staff cannot redeem', () async {
      (auth.user! as _User).verified = false;
      await expectLater(
        service.redeem('fixture-code'),
        throwsA(isA<StaffInvitationFailure>()),
      );
      expect(functions.calls, isEmpty);
    });
    test('identity change during token refresh prevents dispatch', () async {
      (auth.user! as _User).afterRefresh = () => auth.change('other');
      await expectLater(
        service.redeem('fixture-code'),
        throwsA(isA<StaffInvitationFailure>()),
      );
      expect(functions.calls, isEmpty);
    });
    test('away-and-back during token refresh prevents dispatch', () async {
      (auth.user! as _User).afterRefresh = () {
        auth.change(null);
        auth.change('actor');
      };
      await expectLater(
        service.redeem('fixture-code'),
        throwsA(isA<StaffInvitationFailure>()),
      );
      expect(functions.calls, isEmpty);
    });
    for (final action in ['create', 'redeem']) {
      for (final transition in ['signout', 'identity', 'away-back']) {
        test('$action pending result invalidated: $transition', () async {
          functions.pending = Completer<void>();
          final request = action == 'create'
              ? service.create('staff@example.test', workspace: ownerContext)
              : service.redeem('fixture-code');
          final rejected = expectLater(
            request,
            throwsA(anyOf(isA<Exception>(), isA<Error>())),
          );
          await Future<void>.delayed(Duration.zero);
          auth.change(transition == 'identity' ? 'other' : null);
          if (transition == 'away-back') auth.change('actor');
          functions.pending!.complete();
          await rejected;
        });
      }
    }
  });
}
