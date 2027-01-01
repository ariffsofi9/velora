import 'package:flutter/foundation.dart';
import '../models/cafe_workspace.dart';

enum AuthoritySuspensionOrigin {
  cachedAuthoritySnapshot,
  staffAuthorityPermissionDenied,
  inventoryServerTimeout,
  inventoryServerNetworkFailure,
}

final _requestEpisodes = Expando<WorkspaceSession>(
  'workspace mutation episode',
);

/// Capture once per request object. A retry cannot adopt another adapter's
/// current session, even when the authenticated UID and cafe remain the same.
WorkspaceSession captureMutationSession(
  Object request,
  WorkspaceSession? current,
) {
  if (current == null) throw StateError('Verified workspace required.');
  current.requireActive();
  final captured = _requestEpisodes[request] ?? current;
  captured.requireActive();
  if (captured.uid != current.uid ||
      captured.cafeId != current.cafeId ||
      captured.ownerUid != current.ownerUid ||
      captured.role != current.role ||
      captured.membershipGeneration != current.membershipGeneration) {
    throw StateError('Mutation belongs to an earlier workspace episode.');
  }
  _requestEpisodes[request] = captured;
  return captured;
}

/// Immutable context created only from a successfully resolved workspace.
///
/// This is routing context, not an authorization token. Firestore Rules must
/// still validate the authenticated member on every request.
class WorkspaceSession extends ChangeNotifier {
  final String cafeId;
  final String uid;
  final String ownerUid;
  final CafeRole role;
  final int membershipGeneration;
  final String? businessName;
  final String? businessType;
  final String? businessAddress;
  bool _active = true;
  bool _awaitingAuthority = false;
  bool _verifyingAuthority = false;
  bool get isVerifyingAuthority => limitedOffline && _verifyingAuthority;
  bool get isActive => _active && !_awaitingAuthority;
  bool get canReadCached => _active;
  bool get limitedOffline => _active && _awaitingAuthority;
  int _authorityRevision = 0;
  int get authorityRevision => _authorityRevision;
  AuthoritySuspensionOrigin? _lastAuthoritySuspensionOrigin;
  AuthoritySuspensionOrigin? get lastAuthoritySuspensionOrigin =>
      _lastAuthoritySuspensionOrigin;
  // A matching cache event is inconclusive. Inventory must await this server
  // check before dispatch, while the last verified episode stays intact.
  Future<void>? matchingCacheVerification;
  DateTime? lastDataSync;
  final _readCache = <Object, Object>{};

  T? cached<T>(Object key) => _active ? _readCache[key] as T? : null;

  T remember<T extends Object>(Object key, T value) {
    if (!isActive) throw StateError('Current server authority required.');
    if (_readCache.length >= 100 && !_readCache.containsKey(key)) {
      _readCache.remove(_readCache.keys.first);
    }
    _readCache[key] = value;
    lastDataSync = DateTime.now();
    return value;
  }

  void suspendAuthority({
    AuthoritySuspensionOrigin? origin,
    bool verifying = false,
  }) {
    if (!_active || _awaitingAuthority) return;
    _awaitingAuthority = true;
    _verifyingAuthority = verifying;
    _lastAuthoritySuspensionOrigin = origin;
    _authorityRevision++;
    reportingMonth.value = null;
    notifyListeners();
  }

  void markAuthorityUnavailable() {
    if (!isVerifyingAuthority) return;
    _verifyingAuthority = false;
    notifyListeners();
  }

  void resumeAuthority() {
    if (!_active || !_awaitingAuthority) return;
    _awaitingAuthority = false;
    _verifyingAuthority = false;
    notifyListeners();
  }

  final reportingMonth = ValueNotifier<DateTime?>(null);
  final _invalidated = ValueNotifier<bool>(false);
  ValueListenable<bool> get invalidated => _invalidated;

  @override
  void dispose() {
    reportingMonth.dispose();
    _invalidated.dispose();
    super.dispose();
  }

  void invalidate() {
    if (!_active) return;
    _active = false;
    _readCache.clear();
    reportingMonth.value = null;
    lastDataSync = null;
    _invalidated.value = true;
  }

  void requireActive() {
    if (!_active) throw StateError('Workspace session invalidated.');
  }

  Map<String, Object> get mutationData {
    requireActive();
    return {
      'expectedCafeId': cafeId,
      'expectedMembershipGeneration': membershipGeneration,
    };
  }

  WorkspaceSession._({
    required this.cafeId,
    required this.uid,
    required this.ownerUid,
    required this.role,
    required this.membershipGeneration,
    required this.businessName,
    required this.businessType,
    required this.businessAddress,
  });

  factory WorkspaceSession.fromVerified(CafeWorkspace workspace) =>
      WorkspaceSession._(
        cafeId: workspace.cafeId,
        uid: workspace.uid,
        ownerUid: workspace.ownerUid,
        role: workspace.role,
        membershipGeneration: workspace.membershipGeneration,
        businessName: workspace.businessName,
        businessType: workspace.businessType,
        businessAddress: workspace.businessAddress,
      );

  bool get isOwner => role == CafeRole.owner;

  String? get workspaceCategory => CafeWorkspace.categoryLabelFor(businessType);

  String? get businessIdentityLabel {
    if (!canReadCached) return null;
    final name = businessName;
    final category = workspaceCategory;
    return name != null && category != null
        ? '$name · $category'
        : name ?? category;
  }
}
