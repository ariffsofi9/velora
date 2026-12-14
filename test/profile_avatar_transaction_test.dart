// Synthetic SDK test doubles only.
// Mutable fixture state records calls and simulates authority changes.
// These exceptions do not apply to production code.
// ignore_for_file: subtype_of_sealed_class, must_be_immutable

import 'dart:typed_data';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/screens/settings/settings_page.dart';
import 'package:velora/screens/settings/edit_profile_page.dart';
import 'package:velora/screens/settings/widgets_settings/profile_header_card.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:velora/repositories/profile_avatar_repository.dart';
import 'package:velora/services/workspace_session.dart';

typedef AvatarData = Map<String, dynamic>;

class _App extends Fake implements FirebaseApp {
  @override
  final String name;

  @override
  final FirebaseOptions options;

  _App({String project = 'velora-73222', this.name = 'synthetic-app'})
    : options = FirebaseOptions(
        apiKey: 'synthetic-key',
        appId: 'synthetic-app-id',
        messagingSenderId: 'synthetic-sender',
        projectId: project,
      );
}

class _User extends Fake implements User {
  @override
  final String uid;

  @override
  final bool emailVerified;

  @override
  String? displayName = 'Original Owner';

  @override
  String? get email => '$uid@example.test';

  @override
  String? get photoURL => 'https://example.invalid/legacy-avatar.jpg';

  int nameWrites = 0;
  int reloads = 0;

  bool rejectNameWrite = false;
  bool loseNameAcknowledgement = false;

  @override
  Future<void> updateDisplayName(String? value) async {
    nameWrites++;

    if (rejectNameWrite) {
      throw StateError('Synthetic name update rejection');
    }

    displayName = value;

    if (loseNameAcknowledgement) {
      throw StateError('Synthetic missing name acknowledgement');
    }
  }

  @override
  Future<void> reload() async {
    reloads++;
  }

  _User({this.uid = 'synthetic-user', this.emailVerified = true});
}

class _Auth extends Fake implements FirebaseAuth {
  final changes = StreamController<User?>.broadcast();

  @override
  Stream<User?> idTokenChanges() => changes.stream;

  @override
  FirebaseApp app = _App();

  @override
  User? currentUser = _User();
}

class _Session extends Fake implements WorkspaceSession {
  @override
  bool isOwner = false;

  @override
  final String uid = 'synthetic-user';

  @override
  final String cafeId = 'synthetic-cafe';

  @override
  final int membershipGeneration = 2;

  @override
  bool isActive = true;

  @override
  int authorityRevision = 0;
}

class _Metadata extends Fake implements SnapshotMetadata {
  @override
  final bool isFromCache;

  @override
  final bool hasPendingWrites;

  _Metadata({this.isFromCache = false, this.hasPendingWrites = false});
}

class _Snapshot extends Fake implements DocumentSnapshot<AvatarData> {
  final AvatarData? value;

  @override
  final SnapshotMetadata metadata;

  _Snapshot(this.value, {bool cached = false, bool pending = false})
    : metadata = _Metadata(isFromCache: cached, hasPendingWrites: pending);

  @override
  bool get exists => value != null;

  @override
  AvatarData? data() => value;
}

class _Document extends Fake implements DocumentReference<AvatarData> {
  int reads = 0;
  Source? lastSource;

  VoidCallbackForTest? duringRead;

  _Snapshot snapshot = _Snapshot(null);

  @override
  Future<DocumentSnapshot<AvatarData>> get([GetOptions? options]) async {
    reads++;
    lastSource = options?.source;
    duringRead?.call();
    return snapshot;
  }
}

typedef VoidCallbackForTest = void Function();

class _Collection extends Fake implements CollectionReference<AvatarData> {
  final _Document document;

  String? requestedUid;

  _Collection(this.document);

  @override
  DocumentReference<AvatarData> doc([String? path]) {
    requestedUid = path;
    return document;
  }
}

class _Transaction extends Fake implements Transaction {
  final _Document document;

  final operations = <String>[];

  AvatarData? writtenData;

  VoidCallbackForTest? duringGet;

  _Transaction(this.document);

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documentReference,
  ) async {
    expect(identical(documentReference, document), isTrue);

    operations.add('get');

    duringGet?.call();

    return document.snapshot as DocumentSnapshot<T>;
  }

  @override
  Transaction set<T>(
    DocumentReference<T> documentReference,
    T data, [
    SetOptions? options,
  ]) {
    expect(identical(documentReference, document), isTrue);
    expect(options, isNull);

    operations.add('set');
    writtenData = Map<String, dynamic>.from(data as Map);

    return this;
  }
}

class _Firestore extends Fake implements FirebaseFirestore {
  @override
  FirebaseApp app = _App();

  final document = _Document();

  late final collectionRef = _Collection(document);
  late final transaction = _Transaction(document);

  String? collectionPath;
  int transactionCalls = 0;
  int? requestedAttempts;

  bool replayCallback = false;
  bool failAfterCallback = false;

  VoidCallbackForTest? afterCallback;

  @override
  CollectionReference<AvatarData> collection(String collectionPath) {
    this.collectionPath = collectionPath;

    return collectionRef;
  }

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    transactionCalls++;
    requestedAttempts = maxAttempts;

    final result = await transactionHandler(transaction);

    if (replayCallback) {
      await transactionHandler(transaction);
    }

    afterCallback?.call();

    if (failAfterCallback) {
      throw StateError('Synthetic missing acknowledgement');
    }

    return result;
  }
}

class _Fixture {
  final auth = _Auth();
  final firestore = _Firestore();
  final session = _Session();

  bool current = true;

  late final repository = ProfileAvatarRepository(
    auth: auth,
    firestore: firestore,
    session: session,
    isCurrent: () => current,
  );

  final Uint8List photo = img.encodeJpg(img.Image(width: 256, height: 256));

  AvatarData record(Object? bytes) => {
    'imageBytes': bytes,
    'cafeId': session.cafeId,
    'membershipGeneration': session.membershipGeneration,
    'updatedAt': Timestamp.fromMillisecondsSinceEpoch(1000),
  };
}

void main() {
  test('different Firebase app binding is rejected', () async {
    final f = _Fixture();

    f.firestore.app = _App(name: 'synthetic-other-app');

    await expectLater(f.repository.save(f.photo), throwsStateError);

    expect(f.firestore.transactionCalls, 0);
  });

  test('save uses one self-owned binary transaction', () async {
    final f = _Fixture();

    await f.repository.save(f.photo);

    expect(f.firestore.collectionPath, 'profile_avatars');
    expect(f.firestore.collectionRef.requestedUid, f.session.uid);
    expect(f.firestore.transactionCalls, 1);
    expect(f.firestore.requestedAttempts, 1);

    expect(f.firestore.transaction.operations, ['get', 'set']);

    final data = f.firestore.transaction.writtenData!;

    expect(data.keys.toSet(), {
      'imageBytes',
      'cafeId',
      'membershipGeneration',
      'updatedAt',
    });

    expect(data['imageBytes'], isA<Blob>());
    expect((data['imageBytes'] as Blob).bytes, orderedEquals(f.photo));

    expect(data['cafeId'], f.session.cafeId);
    expect(data['membershipGeneration'], 2);
    expect(data['updatedAt'], isA<FieldValue>());
  });

  test('remove writes null marker without deleting', () async {
    final f = _Fixture();

    await f.repository.remove();

    expect(f.firestore.transactionCalls, 1);

    expect(f.firestore.transaction.operations, ['get', 'set']);

    expect(f.firestore.transaction.writtenData!['imageBytes'], isNull);
  });

  test('read requests server data explicitly', () async {
    final f = _Fixture();

    f.firestore.document.snapshot = _Snapshot(f.record(Blob(f.photo)));

    final result = await f.repository.read();

    expect(f.firestore.document.lastSource, Source.server);
    expect(result!.imageBytes, orderedEquals(f.photo));
    expect(f.firestore.transactionCalls, 0);
  });

  test('missing document differs from removal marker', () async {
    final f = _Fixture();

    expect(await f.repository.read(), isNull);

    f.firestore.document.snapshot = _Snapshot(f.record(null));

    final result = await f.repository.read();

    expect(result, isNotNull);
    expect(result!.isRemoved, isTrue);
  });

  test('cached server response is rejected', () async {
    final f = _Fixture();

    f.firestore.document.snapshot = _Snapshot(
      f.record(Blob(f.photo)),
      cached: true,
    );

    await expectLater(f.repository.read(), throwsStateError);
  });

  test('pending local response is rejected', () async {
    final f = _Fixture();

    f.firestore.document.snapshot = _Snapshot(
      f.record(Blob(f.photo)),
      pending: true,
    );

    await expectLater(f.repository.read(), throwsStateError);
  });

  test('wrong account cannot dispatch a transaction', () async {
    final f = _Fixture();

    f.auth.currentUser = _User(uid: 'other-user');

    await expectLater(f.repository.save(f.photo), throwsStateError);

    expect(f.firestore.transactionCalls, 0);
  });

  test('unverified Staff cannot remove avatar', () async {
    final f = _Fixture();

    f.auth.currentUser = _User(emailVerified: false);

    await expectLater(f.repository.remove(), throwsStateError);

    expect(f.firestore.transactionCalls, 0);
  });

  test('canonical unverified Owner can remove their own avatar', () async {
    final f = _Fixture();
    f.session.isOwner = true;
    f.auth.currentUser = _User(emailVerified: false);
    await f.repository.remove();
    expect(f.firestore.transactionCalls, 1);
  });

  test('different Firebase project is rejected', () async {
    final f = _Fixture();

    f.firestore.app = _App(project: 'synthetic-other-project');

    await expectLater(f.repository.save(f.photo), throwsStateError);

    expect(f.firestore.transactionCalls, 0);
  });

  test('session change during read prevents stale response', () async {
    final f = _Fixture();

    f.firestore.document.snapshot = _Snapshot(f.record(Blob(f.photo)));

    f.firestore.document.duringRead = () {
      f.session.authorityRevision++;
    };

    await expectLater(f.repository.read(), throwsStateError);
  });

  test('authority loss during transaction read blocks write', () async {
    final f = _Fixture();

    f.firestore.transaction.duringGet = () {
      f.session.isActive = false;
      f.session.authorityRevision++;
    };

    await expectLater(f.repository.save(f.photo), throwsStateError);

    expect(f.firestore.transaction.operations, ['get']);
    expect(f.firestore.transaction.writtenData, isNull);
  });

  test('repeated transaction callback cannot write twice', () async {
    final f = _Fixture();

    f.firestore.replayCallback = true;

    await expectLater(f.repository.save(f.photo), throwsStateError);

    expect(f.firestore.transactionCalls, 1);

    expect(f.firestore.transaction.operations, ['get', 'set']);
  });

  test('missing acknowledgement does not replay transaction', () async {
    final f = _Fixture();

    f.firestore.failAfterCallback = true;

    await expectLater(f.repository.save(f.photo), throwsStateError);

    expect(f.firestore.transactionCalls, 1);

    expect(f.firestore.transaction.operations, ['get', 'set']);
  });

  test('authority loss after callback suppresses success', () async {
    final f = _Fixture();

    f.firestore.afterCallback = () {
      f.current = false;
    };

    await expectLater(f.repository.save(f.photo), throwsStateError);

    expect(f.firestore.transactionCalls, 1);
  });

  test('combined save confirms photo and display name', () async {
    final f = _Fixture();
    final user = f.auth.currentUser as _User;

    f.firestore.afterCallback = () {
      f.firestore.document.snapshot = _Snapshot(f.record(Blob(f.photo)));
    };

    await f.repository.saveProfileChanges(
      initialName: 'Original Owner',
      displayName: 'Updated Owner',
      photoChanged: true,
      imageBytes: f.photo,
    );

    expect(f.firestore.transactionCalls, 1);
    expect(f.firestore.document.reads, 1);
    expect(user.nameWrites, 1);
    expect(user.displayName, 'Updated Owner');
  });

  test('lost photo acknowledgement uses read-back only', () async {
    final f = _Fixture();
    final user = f.auth.currentUser as _User;

    f.firestore.failAfterCallback = true;

    f.firestore.afterCallback = () {
      f.firestore.document.snapshot = _Snapshot(f.record(Blob(f.photo)));
    };

    await f.repository.saveProfileChanges(
      initialName: 'Original Owner',
      displayName: 'Original Owner',
      photoChanged: true,
      imageBytes: f.photo,
    );

    expect(f.firestore.transactionCalls, 1);
    expect(f.firestore.document.reads, 1);
    expect(user.nameWrites, 0);
  });

  test('unconfirmed photo blocks subsequent name mutation', () async {
    final f = _Fixture();
    final user = f.auth.currentUser as _User;

    f.firestore.failAfterCallback = true;

    await expectLater(
      f.repository.saveProfileChanges(
        initialName: 'Original Owner',
        displayName: 'Updated Owner',
        photoChanged: true,
        imageBytes: f.photo,
      ),
      throwsA(
        isA<ProfileSaveUnconfirmed>().having(
          (e) => e.message,
          'message',
          contains('No display name update was attempted'),
        ),
      ),
    );

    expect(f.firestore.transactionCalls, 1);
    expect(f.firestore.document.reads, 3);
    expect(user.nameWrites, 0);
  });

  test('confirmed photo and failed name report partial success', () async {
    final f = _Fixture();
    final user = f.auth.currentUser as _User;

    user.rejectNameWrite = true;

    f.firestore.afterCallback = () {
      f.firestore.document.snapshot = _Snapshot(f.record(Blob(f.photo)));
    };

    await expectLater(
      f.repository.saveProfileChanges(
        initialName: 'Original Owner',
        displayName: 'Updated Owner',
        photoChanged: true,
        imageBytes: f.photo,
      ),
      throwsA(
        isA<ProfileSaveUnconfirmed>().having(
          (e) => e.message,
          'message',
          contains('Photo saved.'),
        ),
      ),
    );

    expect(f.firestore.transactionCalls, 1);
    expect(user.nameWrites, 1);
    expect(user.displayName, 'Original Owner');
  });

  test('lost name acknowledgement confirms account without replay', () async {
    final f = _Fixture();
    final user = f.auth.currentUser as _User;

    user.loseNameAcknowledgement = true;

    await f.repository.saveProfileChanges(
      initialName: 'Original Owner',
      displayName: 'Updated Owner',
      photoChanged: false,
      imageBytes: null,
    );

    expect(f.firestore.transactionCalls, 0);
    expect(user.nameWrites, 1);
    expect(user.reloads, 1);
    expect(user.displayName, 'Updated Owner');
  });

  test(
    'combined save recovers a delayed photo observation without replay',
    () async {
      final f = _Fixture();
      final user = f.auth.currentUser as _User;

      f.firestore.document.duringRead = () {
        if (f.firestore.document.reads == 2) {
          f.firestore.document.snapshot = _Snapshot(f.record(Blob(f.photo)));
        }
      };

      await f.repository.saveProfileChanges(
        initialName: 'Original Owner',
        displayName: 'Updated Owner',
        photoChanged: true,
        imageBytes: f.photo,
      );

      expect(f.firestore.transactionCalls, 1);
      expect(f.firestore.document.reads, 2);
      expect(user.nameWrites, 1);
      expect(user.displayName, 'Updated Owner');
    },
  );

  test(
    'combined save recovers a transient confirmation read failure',
    () async {
      final f = _Fixture();
      final user = f.auth.currentUser as _User;

      f.firestore.document.duringRead = () {
        if (f.firestore.document.reads == 1) {
          throw StateError('Synthetic transient read failure');
        }

        f.firestore.document.snapshot = _Snapshot(f.record(Blob(f.photo)));
      };

      await f.repository.saveProfileChanges(
        initialName: 'Original Owner',
        displayName: 'Updated Owner',
        photoChanged: true,
        imageBytes: f.photo,
      );

      expect(f.firestore.transactionCalls, 1);
      expect(f.firestore.document.reads, 2);
      expect(user.nameWrites, 1);
    },
  );

  test('pending photo snapshot never confirms combined save', () async {
    final f = _Fixture();
    final user = f.auth.currentUser as _User;

    f.firestore.document.snapshot = _Snapshot(
      f.record(Blob(f.photo)),
      pending: true,
    );

    await expectLater(
      f.repository.saveProfileChanges(
        initialName: 'Original Owner',
        displayName: 'Updated Owner',
        photoChanged: true,
        imageBytes: f.photo,
      ),
      throwsA(isA<ProfileSaveUnconfirmed>()),
    );

    expect(f.firestore.transactionCalls, 1);
    expect(f.firestore.document.reads, 3);
    expect(user.nameWrites, 0);
  });

  test(
    'authority revision change stops confirmation without name write',
    () async {
      final f = _Fixture();
      final user = f.auth.currentUser as _User;

      f.firestore.document.duringRead = () {
        f.session.authorityRevision++;
      };

      await expectLater(
        f.repository.saveProfileChanges(
          initialName: 'Original Owner',
          displayName: 'Updated Owner',
          photoChanged: true,
          imageBytes: f.photo,
        ),
        throwsStateError,
      );

      expect(f.firestore.transactionCalls, 1);
      expect(f.firestore.document.reads, 1);
      expect(user.nameWrites, 0);
    },
  );

  test('mismatched membership generation blocks combined save', () async {
    final f = _Fixture();
    final user = f.auth.currentUser as _User;

    f.firestore.document.snapshot = _Snapshot(
      f.record(Blob(f.photo))..['membershipGeneration'] = 99,
    );

    await expectLater(
      f.repository.saveProfileChanges(
        initialName: 'Original Owner',
        displayName: 'Updated Owner',
        photoChanged: true,
        imageBytes: f.photo,
      ),
      throwsA(isA<ProfileSaveUnconfirmed>()),
    );

    expect(f.firestore.transactionCalls, 1);
    expect(f.firestore.document.reads, 1);
    expect(user.nameWrites, 0);
  });

  {
    for (final role in CafeRole.values) {
      testWidgets(
        'enabled avatar route: ${role.name} removes photo and updates name',
        (tester) async {
          SharedPreferences.setMockInitialValues({});

          final f = _Fixture();

          final session = WorkspaceSession.fromVerified(
            CafeWorkspace(
              cafeId: f.session.cafeId,
              uid: f.session.uid,
              ownerUid: role == CafeRole.owner
                  ? f.session.uid
                  : 'synthetic-owner',
              role: role,
              membershipGeneration: f.session.membershipGeneration,
              businessName: 'Synthetic Kitchen',
              businessType: 'Restaurant',
              businessAddress: null,
            ),
          );

          f.firestore.document.snapshot = _Snapshot(f.record(Blob(f.photo)));

          await tester.pumpWidget(
            MaterialApp(
              home: SettingsPage(
                auth: f.auth,
                workspaceSession: session,
                avatarFirestore: f.firestore,
              ),
            ),
          );

          await tester.pumpAndSettle();

          final header = find.byType(ProfileHeaderCard);

          expect(header, findsOneWidget);

          expect(
            tester.widget<ProfileHeaderCard>(header).allowLegacyPhoto,
            isFalse,
          );

          await tester.ensureVisible(header);
          await tester.tap(header);
          await tester.pumpAndSettle();

          expect(find.byType(EditProfilePage), findsOneWidget);
          expect(find.text('Photo URL'), findsNothing);
          expect(find.text('Remove photo'), findsOneWidget);

          await tester.enterText(find.byType(TextField), 'Unsaved Profile');
          await tester.pumpAndSettle();

          session.suspendAuthority();
          await tester.pumpAndSettle();

          expect(find.byType(EditProfilePage), findsOneWidget);
          expect(find.text('Profile editing unavailable'), findsNothing);
          expect(
            find.textContaining('Waiting for workspace verification'),
            findsOneWidget,
          );
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            'Unsaved Profile',
          );
          expect(
            tester
                .widget<ElevatedButton>(
                  find.widgetWithText(ElevatedButton, 'Save Changes'),
                )
                .onPressed,
            isNull,
          );
          expect(f.firestore.transactionCalls, 0);

          session.resumeAuthority();
          await tester.pumpAndSettle();

          expect(
            find.textContaining('Waiting for workspace verification'),
            findsNothing,
          );
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            'Unsaved Profile',
          );
          expect(
            tester
                .widget<ElevatedButton>(
                  find.widgetWithText(ElevatedButton, 'Save Changes'),
                )
                .onPressed,
            isNotNull,
          );

          expect(f.firestore.document.lastSource, Source.server);

          await tester.tap(find.text('Remove photo'));
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), 'Updated Profile');

          f.firestore.afterCallback = () {
            f.firestore.document.snapshot = _Snapshot(f.record(null));
          };

          final save = find.widgetWithText(ElevatedButton, 'Save Changes');

          await tester.ensureVisible(save);
          await tester.tap(save);
          await tester.pumpAndSettle();

          expect(f.firestore.transactionCalls, 1);

          expect(f.firestore.transaction.writtenData!['imageBytes'], isNull);

          final user = f.auth.currentUser as _User;

          expect(user.nameWrites, 1);
          expect(user.displayName, 'Updated Profile');

          expect(find.byType(EditProfilePage), findsNothing);
          expect(find.text('Updated Profile'), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          await f.auth.changes.close();
        },
      );
    }
  }
}
