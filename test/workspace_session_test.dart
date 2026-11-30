import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/services/workspace_session_monitor.dart';

void main() {
  test('duplicate verification signals share the current check', () async {
    const workspace = CafeWorkspace(
      cafeId: 'cafe',
      uid: 'owner',
      ownerUid: 'owner',
      role: CafeRole.owner,
    );
    final session = WorkspaceSession.fromVerified(workspace);
    final pending = Completer<CafeWorkspace>();
    var calls = 0;
    final monitor = WorkspaceSessionMonitor(
      session: session,
      resolve: () {
        calls++;
        return pending.future;
      },
      onState: (_) {},
    );
    final first = monitor.verify();
    await monitor.verify();
    expect(calls, 1);
    pending.complete(workspace);
    await first;
    expect(session.isActive, true);
    monitor.dispose();
  });
  for (final failure in [false, true]) {
    test(
      'an earlier verification cannot end a newer outage, failure=$failure',
      () async {
        const workspace = CafeWorkspace(
          cafeId: 'cafe-a',
          uid: 'staff-a',
          ownerUid: 'owner-a',
          role: CafeRole.staff,
        );
        final session = WorkspaceSession.fromVerified(workspace);
        final pending = Completer<CafeWorkspace>();
        var ready = 0;
        final monitor = WorkspaceSessionMonitor(
          session: session,
          resolve: () => pending.future,
          onState: (_) => ready++,
        );
        final verifying = monitor.verify();
        session.suspendAuthority();
        if (failure) {
          pending.completeError(StateError('Earlier connection failed'));
        } else {
          pending.complete(workspace);
        }
        await verifying;
        expect(session.limitedOffline, true);
        expect(ready, 0);
        monitor.dispose();
      },
    );
  }
  test('copies only resolver-verified workspace authority', () {
    const workspace = CafeWorkspace(
      cafeId: 'cafe-a',
      uid: 'staff-a',
      ownerUid: 'owner-a',
      role: CafeRole.staff,
    );

    final session = WorkspaceSession.fromVerified(workspace);

    expect(session.cafeId, 'cafe-a');
    expect(session.uid, 'staff-a');
    expect(session.ownerUid, 'owner-a');
    expect(session.role, CafeRole.staff);
    expect(session.isOwner, isFalse);
  });
}
