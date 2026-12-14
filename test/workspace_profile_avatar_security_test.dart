import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:velora/repositories/profile_avatar_repository.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/widgets/workspace_profile_avatar.dart';

// Flush asynchronous stream delivery, then render
// the frame scheduled by the resulting state change.
Future<void> flushAvatarEvents(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

class _User extends Fake implements User {
  @override
  final String uid;

  @override
  final bool emailVerified;

  _User(this.uid, {this.emailVerified = true});
}

class _Auth extends Fake implements FirebaseAuth {
  final changes = StreamController<User?>.broadcast();

  @override
  User? currentUser;

  @override
  Stream<User?> idTokenChanges() => changes.stream;

  void emit(User? user) {
    currentUser = user;
    changes.add(user);
  }
}

class _Session extends Fake implements WorkspaceSession {
  @override
  bool isOwner = false;

  final changes = ChangeNotifier();

  @override
  final String uid = 'synthetic-user';

  @override
  bool isActive = true;

  @override
  int authorityRevision = 0;

  @override
  void addListener(VoidCallback listener) => changes.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      changes.removeListener(listener);

  void suspend() {
    isActive = false;
    authorityRevision++;
    changes.notifyListeners();
  }

  void resume() {
    isActive = true;
    changes.notifyListeners();
  }
}

class _Fixture {
  final auth = _Auth();
  final session = _Session();

  final streams = <StreamController<ProfileAvatarRecord?>>[];

  final guards = <bool Function()>[];

  final photo = ProfileAvatarRecord.fromData({
    'imageBytes': Blob(img.encodeJpg(img.Image(width: 256, height: 256))),
    'cafeId': 'synthetic-cafe',
    'membershipGeneration': 1,
    'updatedAt': Timestamp.fromMillisecondsSinceEpoch(1000),
  });

  Stream<ProfileAvatarRecord?> watch(bool Function() current) {
    guards.add(current);

    final controller = StreamController<ProfileAvatarRecord?>.broadcast();

    streams.add(controller);

    return controller.stream;
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspaceProfileAvatar(
            auth: auth,
            session: session,
            displayName: 'Business Owner',
            radius: 28,
            watchAvatar: watch,
          ),
        ),
      ),
    );
  }

  Future<void> showPhoto(WidgetTester tester) async {
    auth.emit(_User(session.uid));
    await flushAvatarEvents(tester);

    expect(streams.length, 1);

    expect(
      streams.last.hasListener,
      isTrue,
      reason: 'Avatar stream must have an active subscriber',
    );

    expect(
      guards.last(),
      isTrue,
      reason: 'Verified avatar authority must remain active',
    );

    streams.last.add(photo);
    await flushAvatarEvents(tester);

    expect(image(tester), isA<MemoryImage>());
  }

  ImageProvider? image(WidgetTester tester) =>
      tester.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage;

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());

    await auth.changes.close();

    for (final controller in streams) {
      await controller.close();
    }

    session.changes.dispose();
  }
}

void main() {
  testWidgets('Staff has no avatar subscription before verified identity', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester);

    expect(f.streams, isEmpty);

    f.auth.emit(_User(f.session.uid, emailVerified: false));
    await flushAvatarEvents(tester);

    expect(f.streams, isEmpty);
    expect(f.image(tester), isNull);

    f.auth.emit(_User('different-user'));
    await flushAvatarEvents(tester);

    expect(f.streams, isEmpty);
    expect(f.image(tester), isNull);

    await f.close(tester);
  });

  testWidgets('sign out clears private avatar and old authority', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester);
    await f.showPhoto(tester);

    f.auth.emit(null);
    await flushAvatarEvents(tester);

    expect(f.image(tester), isNull);
    expect(f.guards.first(), false);

    f.streams.first.add(f.photo);
    await flushAvatarEvents(tester);

    expect(f.image(tester), isNull);

    await f.close(tester);
  });

  testWidgets('offline suspension clears photo until fresh data', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester);
    await f.showPhoto(tester);

    f.session.suspend();
    await flushAvatarEvents(tester);

    expect(f.image(tester), isNull);
    expect(f.guards.first(), false);

    f.session.resume();
    await flushAvatarEvents(tester);

    expect(f.streams.length, 2);
    expect(f.image(tester), isNull);

    f.streams.first.add(f.photo);
    await flushAvatarEvents(tester);

    expect(f.image(tester), isNull);

    f.streams.last.add(f.photo);
    await flushAvatarEvents(tester);

    expect(f.image(tester), isA<MemoryImage>());

    await f.close(tester);
  });

  testWidgets('photo removal returns to initials', (tester) async {
    final f = _Fixture();
    await f.open(tester);
    await f.showPhoto(tester);

    f.streams.last.add(null);
    await flushAvatarEvents(tester);

    expect(f.image(tester), isNull);
    expect(find.text('BO'), findsOneWidget);

    await f.close(tester);
  });

  testWidgets('account switch rejects previous private photo', (tester) async {
    final f = _Fixture();
    await f.open(tester);
    await f.showPhoto(tester);

    f.auth.emit(_User('another-account'));
    await flushAvatarEvents(tester);

    expect(f.image(tester), isNull);
    expect(f.guards.first(), false);
    expect(f.streams.length, 1);

    f.streams.first.add(f.photo);
    await flushAvatarEvents(tester);

    expect(f.image(tester), isNull);

    await f.close(tester);
  });
}
