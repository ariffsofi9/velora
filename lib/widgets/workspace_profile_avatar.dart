import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../repositories/profile_avatar_repository.dart';
import '../services/workspace_session.dart';

/// Displays only the current account's server-confirmed avatar.
/// No external URL fallback when the new avatar system is enabled.
class WorkspaceProfileAvatar extends StatefulWidget {
  final FirebaseAuth auth;
  final FirebaseFirestore? firestore;
  final WorkspaceSession session;
  final String displayName;
  final double radius;
  final bool usePersonFallback;
  final bool Function()? isCurrent;
  final Stream<ProfileAvatarRecord?> Function(bool Function() isCurrent)?
  watchAvatar;

  const WorkspaceProfileAvatar({
    super.key,
    required this.auth,
    this.firestore,
    required this.session,
    required this.displayName,
    required this.radius,
    this.usePersonFallback = false,
    this.isCurrent,
    this.watchAvatar,
  });

  @override
  State<WorkspaceProfileAvatar> createState() => _WorkspaceProfileAvatarState();
}

class _WorkspaceProfileAvatarState extends State<WorkspaceProfileAvatar> {
  StreamSubscription<User?>? _authChanges;
  StreamSubscription<ProfileAvatarRecord?>? _photos;

  Uint8List? _bytes;
  String? _verifiedUid;
  int _epoch = 0;

  bool get _allowed =>
      mounted &&
      widget.session.isActive &&
      (widget.isCurrent?.call() ?? true) &&
      _verifiedUid == widget.session.uid &&
      widget.auth.currentUser?.uid == widget.session.uid &&
      (widget.auth.currentUser?.emailVerified == true ||
          widget.session.isOwner);

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    final auth = widget.auth;
    final session = widget.session;

    bool bindingCurrent() =>
        mounted &&
        identical(auth, widget.auth) &&
        identical(session, widget.session);

    session.addListener(_refresh);

    _authChanges = auth.idTokenChanges().listen(
      (user) {
        if (!bindingCurrent()) return;

        _verifiedUid = user != null && (user.emailVerified || session.isOwner)
            ? user.uid
            : null;

        _refresh();
      },
      onError: (Object _) {
        if (!bindingCurrent()) return;
        _verifiedUid = null;
        _refresh();
      },
      onDone: () {
        if (!bindingCurrent()) return;
        _verifiedUid = null;
        _refresh();
      },
    );
  }

  void _refresh() {
    if (!mounted) return;

    final epoch = ++_epoch;

    unawaited(_photos?.cancel());
    _photos = null;

    setState(() => _bytes = null);

    if (!_allowed) return;

    final auth = widget.auth;
    final session = widget.session;
    final revision = session.authorityRevision;

    bool current() =>
        _allowed &&
        epoch == _epoch &&
        identical(auth, widget.auth) &&
        identical(session, widget.session) &&
        session.authorityRevision == revision;

    void clear() {
      if (mounted && epoch == _epoch) {
        setState(() => _bytes = null);
      }
    }

    try {
      final stream =
          widget.watchAvatar?.call(current) ??
          ProfileAvatarRepository(
            auth: auth,
            firestore:
                widget.firestore ??
                FirebaseFirestore.instanceFor(app: auth.app),
            session: session,
            isCurrent: current,
          ).watch();

      _photos = stream.listen(
        (record) {
          if (!current()) {
            clear();
            return;
          }

          setState(() => _bytes = record?.imageBytes);
        },
        onError: (Object _) => clear(),
        onDone: clear,
      );
    } catch (_) {
      clear();
    }
  }

  @override
  void didUpdateWidget(covariant WorkspaceProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!identical(oldWidget.auth, widget.auth) ||
        !identical(oldWidget.session, widget.session) ||
        !identical(oldWidget.firestore, widget.firestore)) {
      oldWidget.session.removeListener(_refresh);

      _epoch++;
      unawaited(_authChanges?.cancel());
      unawaited(_photos?.cancel());

      _authChanges = null;
      _photos = null;
      _verifiedUid = null;
      _bytes = null;

      _bind();
    }
  }

  @override
  void dispose() {
    _epoch++;

    widget.session.removeListener(_refresh);

    unawaited(_authChanges?.cancel());
    unawaited(_photos?.cancel());

    _bytes = null;

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final initials = widget.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => String.fromCharCode(part.runes.first).toUpperCase())
        .join();

    final bytes = _allowed ? _bytes : null;

    return CircleAvatar(
      key: ObjectKey(bytes),
      radius: widget.radius,
      backgroundColor: widget.usePersonFallback
          ? (colors.brightness == Brightness.dark
                ? const Color(0xFF303032)
                : const Color(0xFFEBEBED))
          : colors.primaryContainer,
      foregroundImage: bytes == null ? null : MemoryImage(bytes),
      onForegroundImageError: bytes == null ? null : (_, _) {},
      child: widget.usePersonFallback
          ? Icon(
              Icons.person_outline,
              size: 17,
              color: colors.brightness == Brightness.dark
                  ? const Color(0xFFC9C9CC)
                  : const Color(0xFF55555A),
            )
          : Text(
              initials.isEmpty ? 'V' : initials,
              style: TextStyle(
                color: colors.onPrimaryContainer,
                fontSize: widget.radius * .65,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}
