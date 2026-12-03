import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:velora/screens/settings/widgets_settings/profile_photo_picker.dart';
import 'package:velora/services/profile_photo_processor.dart';

void main() {
  final photo = img.encodeJpg(img.Image(width: 256, height: 256));

  Widget fixture({
    required PickProfilePhoto picker,
    required ValueChanged<Uint8List?> onChanged,
    bool enabled = true,
    bool Function()? isCurrent,
    Uint8List? initial,
    ValueChanged<bool>? onBusyChanged,
    Brightness brightness = Brightness.light,
  }) {
    return MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ProfilePhotoPicker(
            imageBytes: initial,
            displayName: 'Business Owner',
            enabled: enabled,
            isCurrent: isCurrent ?? () => true,
            onChanged: onChanged,
            onBusyChanged: onBusyChanged ?? (_) {},
            picker: picker,
          ),
        ),
      ),
    );
  }

  testWidgets('shows initials without a photo', (tester) async {
    await tester.pumpWidget(
      fixture(picker: () async => null, onChanged: (_) {}),
    );

    expect(find.text('BO'), findsOneWidget);
    expect(find.text('Remove photo'), findsNothing);
  });

  testWidgets('selection produces a photo draft', (tester) async {
    Uint8List? selected;

    await tester.pumpWidget(
      fixture(
        picker: () async => photo,
        onChanged: (bytes) => selected = bytes,
      ),
    );

    await tester.tap(find.text('Change profile photo'));
    await tester.pumpAndSettle();

    expect(selected, orderedEquals(photo));
  });

  testWidgets('cancelled picker retains the previous draft', (tester) async {
    var changes = 0;

    await tester.pumpWidget(
      fixture(
        picker: () async => null,
        initial: photo,
        onChanged: (_) => changes++,
      ),
    );

    await tester.tap(find.text('Change profile photo'));
    await tester.pumpAndSettle();

    expect(changes, 0);
    expect(find.text('Remove photo'), findsOneWidget);
  });

  testWidgets('remove creates a null draft', (tester) async {
    var changes = 0;
    Uint8List? result = photo;

    await tester.pumpWidget(
      fixture(
        picker: () async => null,
        initial: photo,
        onChanged: (bytes) {
          result = bytes;
          changes++;
        },
      ),
    );

    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();

    expect(changes, 1);
    expect(result, isNull);
  });

  testWidgets('disabled picker cannot select or remove', (tester) async {
    var calls = 0;

    await tester.pumpWidget(
      fixture(
        enabled: false,
        initial: photo,
        picker: () async {
          calls++;
          return photo;
        },
        onChanged: (_) => calls++,
      ),
    );

    final select = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Change profile photo'),
    );

    final remove = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Remove photo'),
    );

    expect(select.onPressed, isNull);
    expect(remove.onPressed, isNull);
    expect(calls, 0);
  });

  testWidgets('revoked session ignores late picker result', (tester) async {
    final pending = Completer<Uint8List?>();
    var current = true;
    var changes = 0;

    await tester.pumpWidget(
      fixture(
        picker: () => pending.future,
        isCurrent: () => current,
        onChanged: (_) => changes++,
      ),
    );

    await tester.tap(find.text('Change profile photo'));
    await tester.pump();

    expect(find.text('Processing photo...'), findsOneWidget);

    current = false;
    pending.complete(photo);

    await tester.pumpAndSettle();

    expect(changes, 0);
  });

  testWidgets('invalid selection displays error', (tester) async {
    await tester.pumpWidget(
      fixture(
        picker: () async =>
            throw const ProfilePhotoException('Choose a valid image.'),
        onChanged: (_) {},
      ),
    );

    await tester.tap(find.text('Change profile photo'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a valid image.'), findsOneWidget);
  });

  testWidgets('busy state prevents duplicate picker calls', (tester) async {
    final pending = Completer<Uint8List?>();
    final busy = <bool>[];
    var calls = 0;

    await tester.pumpWidget(
      fixture(
        picker: () {
          calls++;
          return pending.future;
        },
        onChanged: (_) {},
        onBusyChanged: busy.add,
      ),
    );

    final callback = tester
        .widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Change profile photo'),
        )
        .onPressed!;

    callback();
    callback();

    await tester.pump();

    expect(calls, 1);
    expect(busy, [true]);

    pending.complete(null);
    await tester.pumpAndSettle();

    expect(busy, [true, false]);
  });

  testWidgets('renders using dark theme', (tester) async {
    await tester.pumpWidget(
      fixture(
        brightness: Brightness.dark,
        picker: () async => null,
        onChanged: (_) {},
      ),
    );

    expect(find.text('BO'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
