import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image/image.dart' as img;

import '../services/profile_photo_processor.dart';
import '../services/workspace_session.dart';

class ProfileSaveUnconfirmed implements Exception {
  final String message;

  const ProfileSaveUnconfirmed(this.message);
}

class ProfileAvatarRecord {
  final Uint8List? imageBytes;
  final String cafeId;
  final int membershipGeneration;
  final Timestamp updatedAt;

  const ProfileAvatarRecord._({
    required this.imageBytes,
    required this.cafeId,
    required this.membershipGeneration,
    required this.updatedAt,
  });

  bool get isRemoved => imageBytes == null;

  static Uint8List validateThumbnail(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > ProfilePhotoProcessor.maxOutputBytes) {
      throw const FormatException('Invalid avatar size.');
    }

    final copy = Uint8List.fromList(bytes);
    final decoder = img.JpegDecoder();
    final info = decoder.startDecode(copy);

    if (info == null ||
        info.width != ProfilePhotoProcessor.outputSize ||
        info.height != ProfilePhotoProcessor.outputSize) {
      throw const FormatException('Invalid avatar dimensions.');
    }

    if (decoder.decodeFrame(0) == null) {
      throw const FormatException('Invalid avatar image.');
    }

    return copy;
  }

  factory ProfileAvatarRecord.fromData(Map<String, dynamic> data) {
    const fields = {
      'imageBytes',
      'cafeId',
      'membershipGeneration',
      'updatedAt',
    };

    final cafeId = data['cafeId'];
    final generation = data['membershipGeneration'];
    final updatedAt = data['updatedAt'];
    final image = data['imageBytes'];

    if (data.length != fields.length ||
        !data.keys.every(fields.contains) ||
        cafeId is! String ||
        cafeId.isEmpty ||
        generation is! int ||
        generation < 0 ||
        generation > 9007199254740991 ||
        updatedAt is! Timestamp ||
        (image != null && image is! Blob)) {
      throw const FormatException('Invalid avatar document.');
    }

    return ProfileAvatarRecord._(
      imageBytes: image == null
          ? null
          : validateThumbnail((image as Blob).bytes),
      cafeId: cafeId,
      membershipGeneration: generation,
      updatedAt: updatedAt,
    );
  }
}

/// Private, self-owned avatar storage.
///
/// Not activated until the matching Firestore rules
/// and application integration have been verified.
class ProfileAvatarRepository {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final WorkspaceSession session;

  /// Caller must preserve its existing route, policy
  /// and authenticated-session guards.
  final bool Function() isCurrent;

  static const projectId = 'velora-73222';

  ProfileAvatarRepository({
    required this.auth,
    required this.firestore,
    required this.session,
    required this.isCurrent,
  });

  DocumentReference<Map<String, dynamic>> get _document =>
      firestore.collection('profile_avatars').doc(session.uid);

  void _requireCurrent(int revision) {
    if (!isCurrent() ||
        !session.isActive ||
        session.authorityRevision != revision) {
      throw StateError('Current online workspace required.');
    }

    final user = auth.currentUser;

    if (session.uid.isEmpty ||
        session.cafeId.isEmpty ||
        user == null ||
        user.uid != session.uid ||
        (!user.emailVerified && !session.isOwner) ||
        auth.app.options.projectId != projectId ||
        firestore.app.options.projectId != projectId ||
        auth.app.name != firestore.app.name) {
      throw StateError('Verified profile identity required.');
    }
  }

  /// Null means no avatar document exists.
  /// An existing record with null bytes means explicitly removed.
  Future<ProfileAvatarRecord?> read() async {
    final revision = session.authorityRevision;
    _requireCurrent(revision);

    final snapshot = await _document.get(
      const GetOptions(source: Source.server),
    );

    _requireCurrent(revision);

    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw StateError('Avatar is not server-confirmed.');
    }

    if (!snapshot.exists) return null;

    final data = snapshot.data();

    if (data == null) {
      throw const FormatException('Missing avatar data.');
    }

    return ProfileAvatarRecord.fromData(data);
  }

  Stream<ProfileAvatarRecord?> watch() {
    final revision = session.authorityRevision;
    _requireCurrent(revision);

    return _document.snapshots(includeMetadataChanges: true).map((snapshot) {
      _requireCurrent(revision);

      if (snapshot.metadata.isFromCache ||
          snapshot.metadata.hasPendingWrites ||
          !snapshot.exists) {
        return null;
      }

      final data = snapshot.data();

      if (data == null) {
        throw const FormatException('Missing avatar data.');
      }

      return ProfileAvatarRecord.fromData(data);
    });
  }

  /// Confirm the desired profile values through read-back.
  /// Never repeat a mutation merely because its acknowledgement
  /// was lost.
  Future<void> saveProfileChanges({
    required String initialName,
    required String displayName,
    required bool photoChanged,
    required Uint8List? imageBytes,
  }) async {
    final revision = session.authorityRevision;
    _requireCurrent(revision);

    final name = displayName.trim();

    if (name.isEmpty || name.length > 80) {
      throw const FormatException('Invalid display name.');
    }

    if (photoChanged) {
      final bytes = imageBytes == null
          ? null
          : ProfileAvatarRecord.validateThumbnail(imageBytes);

      try {
        if (bytes == null) {
          await remove();
        } else {
          await save(bytes);
        }
      } catch (_) {
        // A failed acknowledgement does not prove
        // that the server rejected the mutation.
        _requireCurrent(revision);
      }

      _requireCurrent(revision);

      await _confirmPhoto(bytes, revision);
    }

    if (name == initialName.trim()) return;

    _requireCurrent(revision);

    try {
      await auth.currentUser!.updateDisplayName(name);
    } catch (_) {
      // Observe the account before reporting an outcome.
      _requireCurrent(revision);
    }

    _requireCurrent(revision);

    final message = photoChanged
        ? 'Photo saved. Display name change could not be confirmed.'
        : 'Display name change could not be confirmed.';

    try {
      await auth.currentUser!.reload();
    } catch (_) {
      _requireCurrent(revision);

      throw ProfileSaveUnconfirmed(
        '$message Close this page and check your saved profile.',
      );
    }

    _requireCurrent(revision);

    if (auth.currentUser?.displayName != name) {
      throw ProfileSaveUnconfirmed(
        '$message Close this page and check your saved profile.',
      );
    }
  }

  /// Repeat observation only. The original mutation is never replayed.
  Future<void> _confirmPhoto(Uint8List? expected, int revision) async {
    const delays = [
      Duration.zero,
      Duration(milliseconds: 250),
      Duration(milliseconds: 750),
    ];

    for (var attempt = 0; attempt < delays.length; attempt++) {
      _requireCurrent(revision);

      if (attempt > 0) {
        await Future<void>.delayed(delays[attempt]);
        _requireCurrent(revision);
      }

      ProfileAvatarRecord? observed;

      try {
        observed = await read().timeout(const Duration(seconds: 5));
      } catch (_) {
        // Security changes must terminate confirmation.
        _requireCurrent(revision);
        continue;
      }

      _requireCurrent(revision);

      if (observed == null) {
        continue;
      }

      if (observed.cafeId != session.cafeId ||
          observed.membershipGeneration != session.membershipGeneration) {
        break;
      }

      if (listEquals(observed.imageBytes, expected)) {
        return;
      }
    }

    _requireCurrent(revision);

    throw const ProfileSaveUnconfirmed(
      'Photo change could not be confirmed. '
      'No display name update was attempted. '
      'Close this page and check your saved profile.',
    );
  }

  Future<void> save(Uint8List imageBytes) async {
    await _write(ProfileAvatarRecord.validateThumbnail(imageBytes));
  }

  /// Keep a removal marker instead of deleting the document,
  /// so the previous legacy URL need not reappear.
  Future<void> remove() => _write(null);

  Future<void> _write(Uint8List? bytes) async {
    final revision = session.authorityRevision;
    _requireCurrent(revision);

    final document = _document;
    var entered = false;

    await firestore.runTransaction<void>((transaction) async {
      // Do not replay the application mutation automatically.
      if (entered) {
        throw StateError('Avatar transaction cannot be replayed.');
      }

      entered = true;
      _requireCurrent(revision);

      await transaction.get(document);

      _requireCurrent(revision);

      transaction.set(document, {
        'imageBytes': bytes == null ? null : Blob(bytes),
        'cafeId': session.cafeId,
        'membershipGeneration': session.membershipGeneration,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }, maxAttempts: 1);

    // A changed session must never receive stale success feedback.
    _requireCurrent(revision);
  }
}
