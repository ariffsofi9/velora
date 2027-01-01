import 'package:velora/core/layout/app_responsive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import '../../widgets/loading_skeleton.dart';
import '../../services/android_pilot_policy.dart';
import '../auth/workspace_gate.dart';
import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/theme/app_tokens.dart';
import '../../models/cafe_workspace.dart';
import '../../services/workspace_resolver.dart';
import '../../services/team_members_service.dart';
import '../../services/staff_https_service.dart';
import '../../services/staff_invitation_service.dart';
import '../../services/real_workspace_origin.dart';
import '../../services/workspace_session.dart';
import 'team_management_widgets.dart';
import 'staff_invitation_page.dart';

class TeamManagementPage extends StatefulWidget {
  final FirebaseAuth? auth;
  final WorkspaceResolver? resolver;
  final TeamMembers? members;
  final WorkspaceSession? workspaceSession;
  final String rosterOrigin;
  final http.Client Function()? createRosterClient;

  const TeamManagementPage({
    super.key,
    this.auth,
    this.resolver,
    this.members,
    this.workspaceSession,
    this.rosterOrigin = StaffHttpsService.configuredOrigin,
    this.createRosterClient,
  });

  @override
  State<TeamManagementPage> createState() => _TeamManagementPageState();
}

class _TeamManagementPageState extends State<TeamManagementPage> {
  late final _buildPolicy = AndroidPilotPolicy.fromBuildConfiguration(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
    androidFlavor: appFlavor,
  );
  AndroidPilotPolicy get _policy =>
      AndroidPilotAuthScope.read(context)?.policy ?? _buildPolicy;
  bool get _allowed =>
      _policy.state == AndroidPilotState.normal ||
      _policy.permits(AndroidPilotCapability.teamCallables);

  late Future<TeamRoster> _workspace;
  StreamSubscription<User?>? _authChanges;
  int _generation = 0;
  int _bindingRevision = 0;
  bool _rosterIdentityVerified = false;
  AndroidPilotPolicy? _boundPolicy;
  final List<String?> _previousCursors = [];
  String? _cursor;
  StaffHttpsService? _rest;
  Future<StaffInvitationPageResult>? _pendingInvitations;
  String _rosterSetupFailure = 'invalid-configuration';
  http.Client? _rosterClient;
  bool _removing = false;

  FirebaseAuth get _auth => widget.auth ?? FirebaseAuth.instance;
  WorkspaceResolver get _resolver =>
      widget.resolver ?? WorkspaceResolver(auth: _auth);

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _previousCursors.clear();
    _cursor = null;
    _boundPolicy = _policy;
    _generation++;
    final binding = ++_bindingRevision;
    _rosterIdentityVerified = false;
    _rosterSetupFailure = 'invalid-configuration';
    _removing = false;
    unawaited(_authChanges?.cancel());
    _authChanges = null;
    _closeRosterClient();
    if (!_allowed) return;
    final auth = _auth, workspace = widget.workspaceSession;
    final initialIdentity = Completer<void>();
    var active = true;
    bool currentBinding() => mounted && binding == _bindingRevision;
    final unsupportedOrigin =
        kIsWeb && !isApprovedWorkspaceFrontendOrigin(Uri.base.origin);
    if (unsupportedOrigin) _rosterSetupFailure = 'unsupported-origin';
    if (widget.members == null &&
        !unsupportedOrigin &&
        workspace?.isActive == true &&
        widget.rosterOrigin.isNotEmpty) {
      try {
        final client = (widget.createRosterClient ?? http.Client.new)();
        _rosterClient = client;
        _rest = StaffHttpsService.realRoster(
          pilotPolicy: _policy,
          auth: auth,
          workspace: workspace!,
          client: client,
          origin: widget.rosterOrigin,
          isCurrent: () =>
              currentBinding() && active && identical(_rosterClient, client),
        );
      } catch (_) {
        _closeRosterClient();
      }
    }
    _workspace = widget.members != null
        ? _load()
        : initialIdentity.future
              .timeout(
                const Duration(seconds: 10),
                onTimeout: () => throw const StaffHttpsException(
                  'unauthenticated',
                  outcomeUnknown: false,
                ),
              )
              .then((_) {
                if (!currentBinding() || !active) {
                  throw const StaffHttpsException(
                    'session-changed',
                    outcomeUnknown: false,
                  );
                }
                return _load();
              });
    _workspace.ignore();
    void invalidateBinding() {
      if (!currentBinding()) return;
      active = false;
      _rosterIdentityVerified = false;
      _removing = false;
      _closeRosterClient();
      if (!initialIdentity.isCompleted) {
        initialIdentity.complete();
      } else {
        _retry();
      }
    }

    _authChanges = auth.authStateChanges().listen(
      (user) {
        if (!currentBinding()) return;
        if (widget.members != null) {
          _retry();
          return;
        }
        if (!initialIdentity.isCompleted &&
            workspace?.isActive == true &&
            user?.uid == workspace?.uid &&
            user?.emailVerified == true) {
          _rosterIdentityVerified = true;
          initialIdentity.complete();
          return;
        }
        invalidateBinding();
      },
      onError: (Object _) => invalidateBinding(),
      onDone: invalidateBinding,
    );
  }

  void _closeRosterClient() {
    _rest = null;
    _pendingInvitations = null;
    _rosterClient?.close();
    _rosterClient = null;
  }

  Future<void> _remove(TeamMember member) async {
    final service = _rest;
    final workspace = widget.workspaceSession;
    final generation = member.membershipGeneration;
    if (_removing ||
        service == null ||
        workspace == null ||
        !workspace.isActive ||
        !workspace.isOwner ||
        generation == null) {
      return;
    }
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    setState(() => _removing = true);
    try {
      final approved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(
            ms ? 'Alih keluar akses kakitangan?' : 'Remove Staff access?',
          ),
          content: Text(
            ms
                ? '${member.name} akan kehilangan akses kepada perniagaan ini.'
                : '${member.name} will lose access to this business.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(ms ? 'Batal' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              child: Text(ms ? 'Alih keluar' : 'Remove'),
            ),
          ],
        ),
      );
      if (!mounted ||
          approved != true ||
          !identical(service, _rest) ||
          !workspace.isActive) {
        return;
      }
      final random = Random.secure();
      final request = StaffRemovalRequest(
        targetUid: member.uid,
        expectedCafeId: workspace.cafeId,
        expectedGeneration: generation,
        expectedActorGeneration: workspace.membershipGeneration,
        idempotencyKey: List.generate(
          24,
          (_) => random.nextInt(16).toRadixString(16),
        ).join(),
      );
      try {
        await service.removeOrRecover(request);
        if (mounted && identical(service, _rest)) _retry();
      } on StaffHttpsException catch (error) {
        if (!mounted || !identical(service, _rest)) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.outcomeUnknown
                  ? 'Removal is unconfirmed. Refresh the roster or select this member again to check the original request.'
                  : error.code == 'resource-exhausted'
                  ? 'The team service is busy. Wait a moment, then retry.'
                  : 'Staff access could not be removed. Refresh the roster.',
            ),
          ),
        );
        if (error.code == 'permission-denied' ||
            error.code == 'unauthenticated') {
          setState(
            () => _workspace = Future<TeamRoster>.error(error)..ignore(),
          );
        } else if (error.code != 'resource-exhausted') {
          _retry();
        }
      }
    } finally {
      if (mounted && identical(service, _rest)) {
        setState(() => _removing = false);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.dependOnInheritedWidgetOfExactType<AndroidPilotAuthScope>();
    if (!identical(_boundPolicy, _policy)) _bind();
  }

  @override
  void didUpdateWidget(covariant TeamManagementPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth ||
        oldWidget.resolver != widget.resolver ||
        oldWidget.members != widget.members ||
        oldWidget.workspaceSession != widget.workspaceSession ||
        oldWidget.rosterOrigin != widget.rosterOrigin ||
        oldWidget.createRosterClient != widget.createRosterClient) {
      _bind();
    }
  }

  Future<TeamRoster> _load([String? cursor]) async {
    if (!mounted || !_allowed) throw const TeamPilotPolicyException();
    if (widget.members == null && !_rosterIdentityVerified) {
      throw const StaffHttpsException('session-changed', outcomeUnknown: false);
    }
    final generation = ++_generation;
    final service = widget.members ?? _rest;
    final session = widget.workspaceSession;
    if (service == null) {
      throw StaffHttpsException(
        session?.isActive == true && _auth.currentUser?.uid == session?.uid
            ? _rosterSetupFailure
            : 'session-changed',
        outcomeUnknown: false,
      );
    }
    final uid = _auth.currentUser?.uid;
    final CafeWorkspace workspace;
    if (widget.members != null) {
      workspace = await _resolver.resolve();
    } else {
      if (session == null || !session.isActive) {
        throw StateError('Session changed.');
      }
      workspace = CafeWorkspace(
        cafeId: session.cafeId,
        uid: session.uid,
        ownerUid: session.ownerUid,
        role: session.role,
        membershipGeneration: session.membershipGeneration,
      );
    }
    if (!mounted ||
        !_allowed ||
        uid == null ||
        workspace.uid != uid ||
        _auth.currentUser?.uid != uid ||
        generation != _generation) {
      throw StateError('Session changed.');
    }
    if (cursor != null && service is! PagedTeamMembers) {
      throw StateError('Team pagination is unavailable.');
    }
    final roster = cursor == null
        ? await service.load(workspace)
        : await (service as PagedTeamMembers).loadPage(workspace, cursor);
    if (!mounted ||
        !_allowed ||
        generation != _generation ||
        (session != null && !session.isActive) ||
        _auth.currentUser?.uid != uid) {
      throw StateError('Session changed.');
    }
    final returned = roster.workspace;
    if (returned.uid != workspace.uid ||
        returned.cafeId != workspace.cafeId ||
        returned.ownerUid != workspace.ownerUid ||
        returned.role != workspace.role ||
        returned.membershipGeneration != workspace.membershipGeneration) {
      throw const StaffHttpsException(
        'invalid-roster-response',
        outcomeUnknown: false,
      );
    }
    if (cursor == null &&
        workspace.role == CafeRole.owner &&
        _rest == service) {
      _pendingInvitations = _rest!.loadInvitationStatuses()..ignore();
    }
    return roster;
  }

  bool get _canInvite {
    final session = widget.workspaceSession;
    if (!_allowed ||
        !_rosterIdentityVerified ||
        _rest == null ||
        session == null ||
        !session.isActive ||
        !session.isOwner) {
      return false;
    }
    final user = _auth.currentUser;
    return user?.uid == session.uid && user?.emailVerified == true;
  }

  Future<void> _openInvitations(int binding, Future<TeamRoster> request) async {
    if (!mounted ||
        ModalRoute.of(context)?.isCurrent != true ||
        binding != _bindingRevision ||
        !identical(request, _workspace) ||
        !_canInvite) {
      return;
    }
    final auth = _auth;
    final session = widget.workspaceSession!;
    final workspace = CafeWorkspace(
      cafeId: session.cafeId,
      uid: session.uid,
      ownerUid: session.ownerUid,
      role: session.role,
      membershipGeneration: session.membershipGeneration,
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => StaffInvitationPage(
        ownerMode: true,
        auth: auth,
        workspace: workspace,
        workspaceSession: session,
      ),
    );
    if (mounted &&
        binding == _bindingRevision &&
        identical(_workspace, request)) {
      _refreshInvitations();
    }
  }

  void _refreshInvitations() {
    if (!_canInvite) return;
    setState(() {
      _pendingInvitations = _rest!.loadInvitationStatuses()..ignore();
    });
  }

  void _retry([Future<TeamRoster>? previous]) {
    if (!mounted ||
        !_allowed ||
        (previous != null && !identical(previous, _workspace))) {
      return;
    }
    setState(() {
      _previousCursors.clear();
      _cursor = null;
      _pendingInvitations = null;
      _workspace = _load();
      // Auth errors can complete before the next build attaches FutureBuilder.
      // Mark handled here; FutureBuilder still receives the original error.
      _workspace.ignore();
    });
  }

  void _goToPage(
    Future<TeamRoster> request,
    String? cursor, {
    required bool previous,
  }) {
    if (!mounted || !_allowed || !identical(_workspace, request)) return;
    setState(() {
      if (previous) {
        _previousCursors.removeLast();
      } else {
        _previousCursors.add(_cursor);
      }
      _cursor = cursor;
      _workspace = _load(cursor)..ignore();
    });
  }

  @override
  void dispose() {
    _generation++;
    _bindingRevision++;
    _authChanges?.cancel();
    _closeRosterClient();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed) return const PilotAccessBlockedPage();
    final request = _workspace;
    final binding = _bindingRevision;
    final hasPrevious = _previousCursors.isNotEmpty;
    final previousCursor = hasPrevious ? _previousCursors.last : null;
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        toolbarHeight: max(
          kToolbarHeight,
          MediaQuery.textScalerOf(context).scale(18) * 2.4 + 8,
        ),
        title: Text(
          Localizations.localeOf(context).languageCode == 'ms'
              ? 'Pengurusan Pasukan'
              : 'Team Management',
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: AdaptivePageWidth(
            portraitMaxWidth: 680,
            child: FutureBuilder<TeamRoster>(
              key: ObjectKey(request),
              future: request,
              builder: (context, snapshot) {
                if (widget.workspaceSession?.isActive == false) {
                  return _NoTrustedTeam(
                    onRetry: () => _retry(request),
                    error: const StaffHttpsException(
                      'session-changed',
                      outcomeUnknown: false,
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return LoadingRowsView(
                    key: const ValueKey('team-loading'),
                    label: Localizations.localeOf(context).languageCode == 'ms'
                        ? 'Memuatkan keahlian pasukan'
                        : 'Loading team membership',
                  );
                }

                final workspace = snapshot.data;
                if (snapshot.hasError || workspace == null) {
                  final error = snapshot.error;
                  final canOpenInvitations =
                      error is StaffHttpsException &&
                      [
                        'resource-exhausted',
                        'network-unavailable',
                        'backend-unavailable',
                      ].contains(error.code) &&
                      _canInvite;
                  return _NoTrustedTeam(
                    onRetry: () => _retry(request),
                    error: error,
                    onInvite: canOpenInvitations
                        ? () => _openInvitations(binding, request)
                        : null,
                  );
                }

                return _VerifiedTeamView(
                  roster: workspace,
                  pendingInvitations: _pendingInvitations,
                  onRefreshInvitations: _refreshInvitations,
                  businessName:
                      widget.workspaceSession?.businessName ??
                      workspace.workspace.businessName,
                  onRefresh: () => _retry(request),
                  onPrevious: hasPrevious
                      ? () => _goToPage(request, previousCursor, previous: true)
                      : null,
                  onNext: workspace.nextCursor == null
                      ? null
                      : () => _goToPage(
                          request,
                          workspace.nextCursor,
                          previous: false,
                        ),
                  onInvite:
                      _canInvite && workspace.workspace.role == CafeRole.owner
                      ? () => _openInvitations(binding, request)
                      : null,
                  onRemove: _rest == null || _removing
                      ? null
                      : (member) {
                          if (identical(_workspace, request) &&
                              binding == _bindingRevision) {
                            _remove(member);
                          }
                        },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _VerifiedTeamView extends StatelessWidget {
  final TeamRoster roster;
  final Future<StaffInvitationPageResult>? pendingInvitations;
  final VoidCallback onRefreshInvitations;
  final String? businessName;
  final VoidCallback onRefresh;
  final VoidCallback? onPrevious, onNext;
  final VoidCallback? onInvite;
  final ValueChanged<TeamMember>? onRemove;

  const _VerifiedTeamView({
    required this.roster,
    required this.pendingInvitations,
    required this.onRefreshInvitations,
    required this.businessName,
    required this.onRefresh,
    required this.onPrevious,
    required this.onNext,
    required this.onInvite,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final role = roster.workspace.role;
    final headingStyle = Theme.of(
      context,
    ).textTheme.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        WorkspaceSummary(
          role: role,
          businessName: businessName,
          memberCount: roster.members.length,
          paginated: onPrevious != null || onNext != null,
          action: onInvite == null ? null : _InviteButton(onPressed: onInvite!),
        ),
        const SizedBox(height: 18),
        const Divider(height: 1),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                ms
                    ? 'Ahli Disahkan (${roster.members.length})'
                    : 'Verified Members (${roster.members.length})',
                style: headingStyle,
              ),
            ),
            IconButton(
              tooltip: ms ? 'Muat semula ahli' : 'Refresh members',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ),
        if (roster.members.isEmpty)
          Text(
            ms
                ? 'Tiada ahli yang disahkan.'
                : 'No verified members are available.',
          )
        else
          for (final member in roster.members) ...[
            _MemberRow(
              member: member,
              isViewer: member.uid == roster.workspace.uid,
              action:
                  role == CafeRole.owner &&
                      member.role == CafeRole.staff &&
                      member.membershipGeneration != null
                  ? PopupMenuButton<bool>(
                      tooltip: ms ? 'Tindakan ahli' : 'Member actions',
                      enabled: onRemove != null,
                      icon: const Icon(Icons.more_vert, size: 20),
                      constraints: const BoxConstraints(minWidth: 144),
                      onSelected: (_) => onRemove?.call(member),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: true,
                          child: Text(
                            ms ? 'Alih keluar kakitangan' : 'Remove Staff',
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
            const Divider(height: 1),
          ],
        if (role == CafeRole.owner &&
            onPrevious == null &&
            onNext == null &&
            !roster.members.any((member) => member.role == CafeRole.staff))
          Text(ms ? 'Belum ada kakitangan.' : 'No staff members yet.'),
        if (pendingInvitations != null && onPrevious == null) ...[
          const SizedBox(height: 18),
          Text(
            ms ? 'Jemputan belum diterima' : 'Pending invitations',
            style: headingStyle,
          ),
          const SizedBox(height: 6),
          FutureBuilder<StaffInvitationPageResult>(
            future: pendingInvitations,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return Text(
                  ms ? 'Memuatkan jemputan…' : 'Loading invitations…',
                );
              }
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: onRefreshInvitations,
                  child: Text(
                    ms
                        ? 'Jemputan gagal dimuatkan. Cuba lagi'
                        : 'Could not load invitations. Retry',
                  ),
                );
              }
              final page = snapshot.requireData;
              final pending = page.invitations.where(
                (invitation) =>
                    invitation.status == 'pending' &&
                    invitation.expiresAt.isAfter(DateTime.now()),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (pending.isEmpty && page.nextCursor == null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.mail_outline,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ms
                                  ? 'Tiada jemputan belum diterima.'
                                  : 'No pending invitations.',
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final invitation in pending) ...[
                    PendingInvitationRow(email: invitation.email),
                    const Divider(height: 1),
                  ],
                  if (page.nextCursor != null && onInvite != null)
                    TextButton(
                      onPressed: onInvite,
                      child: Text(
                        ms ? 'Lihat semua jemputan' : 'See all invitations',
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        if (onPrevious != null || onNext != null)
          Wrap(
            spacing: 12,
            children: [
              if (onPrevious != null)
                OutlinedButton(
                  onPressed: onPrevious,
                  child: Text(ms ? 'Halaman sebelumnya' : 'Previous page'),
                ),
              if (onNext != null)
                OutlinedButton(
                  onPressed: onNext,
                  child: Text(ms ? 'Halaman seterusnya' : 'Next page'),
                ),
            ],
          ),
        if (roster.workspace.role == CafeRole.staff)
          TeamBackendNotice(
            message: ms
                ? 'Kakitangan boleh melihat keahlian sendiri dan pemilik perniagaan.'
                : 'Staff can view their own membership and the business owner.',
          ),
      ],
    );
  }
}

class _InviteButton extends StatelessWidget {
  const _InviteButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    return FilledButton.icon(
      key: const ValueKey('invite-staff-button'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 34),
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.person_add_alt_1_outlined, size: 14),
      label: Text(
        ms ? 'Jemput Kakitangan' : 'Invite Staff',
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.isViewer, this.action});

  final TeamMember member;
  final bool isViewer;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final initials = member.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: FittedBox(
                    child: Text(initials, style: theme.textTheme.labelMedium),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        member.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (isViewer)
                        Text(
                          ms ? '(Anda)' : '(You)',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  if (member.email.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      member.email,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: ms ? 72 : 56,
              child: Align(
                alignment: Alignment.center,
                child: DefaultTextStyle.merge(
                  textAlign: TextAlign.center,
                  child: TeamRoleBadge(role: member.role),
                ),
              ),
            ),
            const SizedBox(width: 4),
            SizedBox(
              width: AppSpacing.minTouchTarget,
              height: AppSpacing.minTouchTarget,
              child: action,
            ),
          ],
        ),
      ),
    );
  }
}

class _NoTrustedTeam extends StatelessWidget {
  final VoidCallback onRetry;
  final VoidCallback? onInvite;
  final Object? error;

  const _NoTrustedTeam({required this.onRetry, this.error, this.onInvite});

  String get message => switch (error) {
    StaffHttpsException(code: 'unauthenticated' || 'session-changed') =>
      'Your sign-in could not be verified for the team list. Return to Profile and reopen Team Management. Sign in again if the session has expired.',
    StaffHttpsException(code: 'permission-denied') =>
      'The service denied access to this workspace’s team list.',
    StaffHttpsException(code: 'invalid-configuration') =>
      'Team Management requires the configured REAL app and its approved service address.',
    StaffHttpsException(code: 'unsupported-origin') =>
      'Open Velora on its approved web address or use the REAL Android app to view the team.',
    StaffHttpsException(code: 'resource-exhausted') =>
      'The team service is busy. Wait a moment, then retry.',
    StaffHttpsException(code: 'network-unavailable') =>
      'Velora could not reach the team service from this app. Check your connection, then retry.',
    StaffHttpsException(code: 'backend-unavailable') =>
      'The team service is temporarily unavailable. Try again in a moment.',
    StaffHttpsException(code: 'invalid-roster-response') =>
      'The team service returned an invalid roster. Try again.',
    _ =>
      'The team list could not be verified. Check your connection and workspace access, then retry.',
  };

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Icon(
          Icons.group_off_outlined,
          size: 24,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 12),
        Text(
          ms ? 'Ahli pasukan tidak tersedia' : 'Team members unavailable',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        if (onInvite != null) ...[
          _InviteButton(onPressed: onInvite!),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(ms ? 'Semak Semula' : 'Check Again'),
        ),
      ],
    );
  }
}
