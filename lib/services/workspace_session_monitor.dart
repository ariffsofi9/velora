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
  bool _verifying = false;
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

  Future<void> verify() async {
    if (_closed) return;
    if (_verifying) {
      if (_checkingRevision != _revision ||
          _checkingAuthority != session.authorityRevision) {
        _verifyAgain = true;
      }
      return;
    }
    _verifying = true;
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
      _verifying = false;
      if (_verifyAgain && !_closed) {
        _verifyAgain = false;
        unawaited(verify());
      }
    }
  }

  void suspendAuthority() {
    if (_closed) return;
    _revision++;
    session.suspendAuthority();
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
