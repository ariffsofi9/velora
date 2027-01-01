import 'dart:async';
import '../models/cafe_workspace.dart';
import 'workspace_session.dart';

/// One-shot episode lifetime. Invalidated monitors never adopt a new episode.
class WorkspaceSessionMonitor {
  final WorkspaceSession session;
  final Future<CafeWorkspace> Function() resolve;
  final void Function(bool ready) onState;
  final bool Function(Object error)? retryVerification;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _closed = false;
  int _revision = 0;
  Completer<void>? _verification;
  bool _verifyAgain = false;
  int _checkingRevision = 0;
  int _checkingAuthority = 0;

  WorkspaceSessionMonitor({
    required this.session,
    required this.resolve,
    required this.onState,
    this.retryVerification,
  });

  void start(Stream<String?> identities, Stream<bool> authority) {
    _subscriptions.add(
      identities.listen((uid) {
        if (uid != session.uid) invalidate();
      }, onError: (Object _) => invalidate()),
    );
    _subscriptions.add(
      authority.listen((available) {
        if (!available) {
          invalidate();
          return;
        }
        verify();
      }, onError: (Object _) => invalidate()),
    );
  }

  Future<void> verify({bool afterCurrent = false}) async {
    if (_closed) return;
    if (_verification case final pending?) {
      if (afterCurrent ||
          _checkingRevision != _revision ||
          _checkingAuthority != session.authorityRevision) {
        _verifyAgain = true;
      }
      if (afterCurrent) return pending.future;
      return;
    }
    final completion = _verification = Completer<void>();
    final revision = ++_revision;
    final authorityRevision = session.authorityRevision;
    _checkingRevision = revision;
    _checkingAuthority = authorityRevision;
    try {
      final current = await resolve();
      if (_closed ||
          revision != _revision ||
          authorityRevision != session.authorityRevision) {
        return;
      }
      if (current.uid != session.uid ||
          current.cafeId != session.cafeId ||
          current.ownerUid != session.ownerUid ||
          current.role != session.role ||
          current.membershipGeneration != session.membershipGeneration) {
        invalidate();
        return;
      }
      session.resumeAuthority();
      onState(true);
    } catch (error) {
      if (_closed ||
          revision != _revision ||
          authorityRevision != session.authorityRevision) {
        return;
      }
      if (retryVerification?.call(error) == true) return;
      invalidate();
    } finally {
      _verification = null;
      try {
        if (_verifyAgain && !_closed) {
          _verifyAgain = false;
          await verify();
        }
      } finally {
        completion.complete();
      }
    }
  }

  void suspendAuthority({
    AuthoritySuspensionOrigin? origin,
    bool verifying = false,
  }) {
    if (_closed) return;
    _revision++;
    session.suspendAuthority(origin: origin, verifying: verifying);
  }

  void invalidate() {
    if (_closed) return;
    session.invalidate();
    onState(false);
    dispose();
  }

  void dispose() {
    session.invalidate();
    _closed = true;
    _revision++;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }
}
