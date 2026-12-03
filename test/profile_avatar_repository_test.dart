import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:velora/repositories/profile_avatar_repository.dart';
import 'package:velora/services/workspace_session.dart';

class _UnusedAuth extends Fake implements FirebaseAuth {}

class _UnusedFirestore extends Fake implements FirebaseFirestore {}

class _Session extends Fake implements WorkspaceSession {
  @override
  final bool isActive;

  _Session({required this.isActive});

  @override
  int get authorityRevision => 0;
}

void main() {
  final jpeg = img.encodeJpg(img.Image(width: 256, height: 256));

  Map<String, dynamic> validData(Object? image) => {
    'imageBytes': image,
    'cafeId': 'synthetic-cafe',
    'membershipGeneration': 1,
    'updatedAt': Timestamp.fromMillisecondsSinceEpoch(1000),
  };

  test('accepts valid private avatar document', () {
    final record = ProfileAvatarRecord.fromData(validData(Blob(jpeg)));

    expect(record.isRemoved, false);
    expect(record.imageBytes, orderedEquals(jpeg));
    expect(record.cafeId, 'synthetic-cafe');
  });

  test('recognizes explicit photo removal', () {
    final record = ProfileAvatarRecord.fromData(validData(null));

    expect(record.isRemoved, true);
    expect(record.imageBytes, isNull);
  });

  test('rejects missing image field', () {
    final data = validData(null)..remove('imageBytes');

    expect(() => ProfileAvatarRecord.fromData(data), throwsFormatException);
  });

  test('rejects unexpected fields', () {
    final data = validData(null)..['role'] = 'owner';

    expect(() => ProfileAvatarRecord.fromData(data), throwsFormatException);
  });

  test('rejects negative generation', () {
    final data = validData(null)..['membershipGeneration'] = -1;

    expect(() => ProfileAvatarRecord.fromData(data), throwsFormatException);
  });

  test('rejects URL instead of binary image', () {
    expect(
      () => ProfileAvatarRecord.fromData(
        validData('https://example.invalid/photo.jpg'),
      ),
      throwsFormatException,
    );
  });

  test('rejects oversized image', () {
    expect(
      () => ProfileAvatarRecord.validateThumbnail(Uint8List(102401)),
      throwsFormatException,
    );
  });

  test('rejects incorrect thumbnail dimensions', () {
    final bytes = img.encodeJpg(img.Image(width: 64, height: 64));

    expect(
      () => ProfileAvatarRecord.validateThumbnail(bytes),
      throwsFormatException,
    );
  });

  test('rejects PNG as stored JPEG thumbnail', () {
    final bytes = img.encodePng(img.Image(width: 256, height: 256));

    expect(
      () => ProfileAvatarRecord.validateThumbnail(bytes),
      throwsA(isA<Exception>()),
    );
  });

  test('validated bytes are copied', () {
    final copy = ProfileAvatarRecord.validateThumbnail(jpeg);

    expect(identical(copy, jpeg), false);
    expect(copy, orderedEquals(jpeg));
  });

  test('inactive workspace rejects server reads', () async {
    final repository = ProfileAvatarRepository(
      auth: _UnusedAuth(),
      firestore: _UnusedFirestore(),
      session: _Session(isActive: false),
      isCurrent: () => true,
    );

    await expectLater(repository.read(), throwsStateError);
  });

  test('inactive workspace rejects avatar removal', () async {
    final repository = ProfileAvatarRepository(
      auth: _UnusedAuth(),
      firestore: _UnusedFirestore(),
      session: _Session(isActive: false),
      isCurrent: () => true,
    );

    await expectLater(repository.remove(), throwsStateError);
  });

  test('invalidated caller rejects avatar save', () async {
    final repository = ProfileAvatarRepository(
      auth: _UnusedAuth(),
      firestore: _UnusedFirestore(),
      session: _Session(isActive: true),
      isCurrent: () => false,
    );

    await expectLater(repository.save(jpeg), throwsStateError);
  });
}
