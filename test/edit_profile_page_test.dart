import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:velora/screens/settings/edit_profile_page.dart';
import 'package:velora/screens/settings/widgets_settings/profile_photo_picker.dart';

void main() {
  final photo = img.encodeJpg(img.Image(width: 256, height: 256));

  Future<void> openPage(
    WidgetTester tester, {
    required SaveProfileChanges save,
    PickProfilePhoto? picker,
    Uint8List? initial,
    bool Function()? isCurrent,
    Brightness brightness = Brightness.light,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => EditProfilePage(
                    displayName: 'Business Owner',
                    email: 'owner@example.com',
                    emailVerified: true,
                    imageBytes: initial,
                    isCurrent: isCurrent ?? () => true,
                    onSave: save,
                    picker: picker,
                  ),
                ),
              ),
              child: const Text('Open profile'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open profile'));
    await tester.pumpAndSettle();
  }

  Finder saveButton() => find.widgetWithText(ElevatedButton, 'Save Changes');

  Future<void> tapSave(WidgetTester tester) async {
    await tester.ensureVisible(saveButton());
    await tester.tap(saveButton());
    await tester.pumpAndSettle();
  }

  testWidgets('profile has no URL input and save starts disabled', (
    tester,
  ) async {
    await openPage(tester, save: (_, _, _) async {});

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Photo URL'), findsNothing);
    expect(find.text('owner@example.com'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);

    expect(tester.widget<ElevatedButton>(saveButton()).onPressed, isNull);
  });

  testWidgets('display name update leaves photo unchanged', (tester) async {
    String? name;
    bool? changed;

    await openPage(
      tester,
      save: (value, photoChanged, _) async {
        name = value;
        changed = photoChanged;
      },
    );

    await tester.enterText(find.byType(TextField), 'Updated Owner');

    await tester.pumpAndSettle();
    await tapSave(tester);

    expect(name, 'Updated Owner');
    expect(changed, false);
    expect(find.byType(EditProfilePage), findsNothing);
  });

  testWidgets('picked photo remains a draft until save', (tester) async {
    var saves = 0;
    Uint8List? saved;

    await openPage(
      tester,
      picker: () async => photo,
      save: (_, changed, bytes) async {
        expect(changed, true);
        saves++;
        saved = bytes;
      },
    );

    await tester.tap(find.text('Change profile photo'));
    await tester.pumpAndSettle();

    expect(saves, 0);
    expect(find.text('Remove photo'), findsOneWidget);

    await tapSave(tester);

    expect(saves, 1);
    expect(saved, orderedEquals(photo));
  });

  testWidgets('remove photo saves explicit null draft', (tester) async {
    var saves = 0;

    await openPage(
      tester,
      initial: photo,
      save: (_, changed, bytes) async {
        expect(changed, true);
        expect(bytes, isNull);
        saves++;
      },
    );

    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    await tapSave(tester);

    expect(saves, 1);
  });

  testWidgets('cancel discards a selected photo', (tester) async {
    var saves = 0;

    await openPage(
      tester,
      picker: () async => photo,
      save: (_, _, _) async {
        saves++;
      },
    );

    await tester.tap(find.text('Change profile photo'));
    await tester.pumpAndSettle();

    final cancel = find.widgetWithText(TextButton, 'Cancel');

    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfilePage), findsOneWidget);
    expect(find.text('Remove photo'), findsOneWidget);
    expect(saves, 0);

    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(saves, 0);
    expect(find.byType(EditProfilePage), findsNothing);
  });

  testWidgets('unconfirmed save cannot be blindly repeated', (tester) async {
    var saves = 0;

    await openPage(
      tester,
      save: (_, _, _) async {
        saves++;
        throw StateError('Synthetic uncertain write');
      },
    );

    await tester.enterText(find.byType(TextField), 'Changed Name');

    await tester.pumpAndSettle();
    await tapSave(tester);

    expect(saves, 1);
    expect(find.textContaining('could not be confirmed'), findsOneWidget);

    expect(tester.widget<ElevatedButton>(saveButton()).onPressed, isNull);
  });

  testWidgets('restricted session cannot edit profile', (tester) async {
    await openPage(
      tester,
      isCurrent: () => false,
      save: (_, _, _) async {
        fail('Restricted session attempted a write');
      },
    );

    expect(find.text('Profile editing unavailable'), findsOneWidget);

    expect(saveButton(), findsNothing);
  });

  testWidgets('dark layout fits narrow viewport', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openPage(
      tester,
      brightness: Brightness.dark,
      save: (_, _, _) async {},
    );

    expect(tester.takeException(), isNull);

    await tester.ensureVisible(saveButton());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('system Back confirms unsaved photo changes', (tester) async {
    var saves = 0;

    await openPage(
      tester,
      picker: () async => photo,
      save: (_, _, _) async {
        saves++;
      },
    );

    await tester.tap(find.text('Change profile photo'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfilePage), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfilePage), findsNothing);
    expect(saves, 0);
  });
}
