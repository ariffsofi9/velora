// ignore_for_file: subtype_of_sealed_class, must_be_immutable

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/core/localization/app_language.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/main.dart' show VeloraApp;
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/screens/auth/login_page.dart';
import 'package:velora/screens/auth/workspace_session_boundary.dart';
import 'package:velora/screens/team/team_management_page.dart';
import 'package:velora/screens/settings/edit_profile_page.dart';
import 'package:velora/screens/settings/settings_page.dart';
import 'package:velora/screens/settings/widgets_settings/profile_header_card.dart';
import 'package:velora/screens/settings/widgets_settings/preferences_settings_card.dart';
import 'package:velora/screens/settings/widgets_settings/settings_section_card.dart';
import 'package:velora/services/workspace_session.dart';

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

typedef AvatarData = Map<String, dynamic>;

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

class _User extends Fake implements User {
  @override
  final String uid;
  @override
  final bool emailVerified;
  final bool optionalFields;
  String? editedName;
  Completer<void>? pendingName;
  int nameUpdates = 0, photoUpdates = 0;
  _User(this.uid, {this.emailVerified = true, this.optionalFields = true});
  // A display name claiming ownership must never influence role presentation.
  @override
  String? get displayName =>
      editedName ?? (optionalFields ? 'Owner display metadata' : null);
  @override
  String? get email => optionalFields ? '$uid@example.test' : null;
  @override
  String? get photoURL => null;
  @override
  Future<void> reload() async {}
  @override
  Future<void> updateDisplayName(String? value) async {
    nameUpdates++;
    await pendingName?.future;
    editedName = value;
  }

  @override
  Future<void> updatePhotoURL(String? value) async => photoUpdates++;
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  final FirebaseApp app = _App(name: 'synthetic-app');

  final avatarFirestore = _Firestore();
  User? user = _User('actor');
  final changes = StreamController<User?>.broadcast();
  int signOuts = 0;
  Completer<void>? signOutGate;
  bool failSignOut = false;
  @override
  User? get currentUser => user;
  @override
  Stream<User?> idTokenChanges() => changes.stream;
  @override
  Future<void> signOut() async {
    signOuts++;
    await signOutGate?.future;
    if (failSignOut) throw StateError('PRIVATE FAILURE');
    user = null;
    changes.add(null);
  }
}

class _RejectedPreferences extends Fake implements SharedPreferences {
  @override
  bool? getBool(String key) => null;
  @override
  Future<bool> setBool(String key, bool value) async => false;
}

class _Routes extends NavigatorObserver {
  Route<dynamic>? latest;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      latest = route;
}

WorkspaceSession _session({
  CafeRole role = CafeRole.owner,
  int generation = 7,
  String? businessName = 'Market Kitchen',
  String? businessType = 'Food Truck',
  String? businessAddress,
}) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: 'cafe',
    uid: 'actor',
    ownerUid: role == CafeRole.owner ? 'actor' : 'owner',
    role: role,
    membershipGeneration: generation,
    businessName: businessName,
    businessType: businessType,
    businessAddress: businessAddress,
  ),
);

MaterialApp _app(
  _Auth auth,
  WorkspaceSession? session, {
  Future<SharedPreferences> Function()? preferences,
}) => MaterialApp(
  theme: AppTheme.light,
  home: SettingsPage(
    workspaceSession: session,
    auth: auth,
    avatarFirestore: auth.avatarFirestore,
    preferences: preferences,
  ),
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(find.text(text), 180);
  await tester.ensureVisible(find.text(text));
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
}

Future<void> _openBusinessInformation(WidgetTester tester) async {
  final entry = find.widgetWithText(ListTile, 'Business Information');

  await tester.scrollUntilVisible(entry, 100);
  await tester.ensureVisible(entry);
  await tester.tap(entry);
  await tester.pumpAndSettle();

  expect(find.widgetWithText(AppBar, 'Business Information'), findsOneWidget);
}

Future<void> _closeBusinessInformation(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

void main() {
  for (final (width, malay) in [
    (320.0, true),
    (360.0, false),
    (393.0, true),
    (430.0, false),
    (768.0, true),
    (1280.0, false),
  ]) {
    testWidgets('Preference sheets select and dismiss at ${width}dp', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 568);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final choices = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(malay ? 'ms' : 'en'),
          supportedLocales: AppLanguage.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: malay ? AppTheme.dark : AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: PreferencesSettingsCard(
              darkModePrep: null,
              onOpenAppearance: () {},
              onThemeChanged: choices.add,
              onLanguageChanged: choices.add,
            ),
          ),
        ),
      );
      for (final (label, value) in [
        (malay ? 'Penampilan' : 'Appearance', 'dark'),
        (malay ? 'Bahasa' : 'Language', malay ? 'en' : 'ms'),
      ]) {
        final opener = find.text(label);
        await tester.tap(opener);
        await tester.pumpAndSettle();
        final sheet = find.byType(BottomSheet);
        expect(sheet, findsOneWidget);
        expect(
          ModalRoute.of(tester.element(sheet))!.transitionDuration,
          Duration.zero,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        await tester.tap(opener);
        await tester.pumpAndSettle();
        final option = find.byKey(ValueKey('preference-option-$value'));
        await tester.ensureVisible(option);
        expect(tester.getSize(option).height, greaterThanOrEqualTo(48));
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(choices.last, value);
        expect(sheet, findsNothing);
      }
      expect(choices, ['dark', malay ? 'en' : 'ms']);
      expect(tester.takeException(), isNull);
    });
  }
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (width, ms) in [(320.0, false), (430.0, true)]) {
    testWidgets(
      'canonical root applies and restores Appearance at $width (Malay=$ms)',
      (tester) async {
        final auth = _Auth();
        final session = _session();
        addTearDown(auth.changes.close);
        final oldMode = AppTheme.mode.value;
        final oldLocale = AppLanguage.locale.value;
        addTearDown(() => AppTheme.mode.value = oldMode);
        addTearDown(() => AppLanguage.locale.value = oldLocale);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        await tester.binding.setSurfaceSize(Size(width, 680));
        AppLanguage.locale.value = Locale(ms ? 'ms' : 'en');

        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('darkModePrep', false);
        final appearance = find.byKey(
          const ValueKey('appearance-preference-row'),
        );
        final value = find.byKey(const ValueKey('appearance-preference-value'));

        Future<void> boot() async {
          // Apply the same persisted mode mapping as main without initializing Firebase.
          await prefs.reload();
          AppTheme.mode.value = AppTheme.modeFor(prefs.getBool('darkModePrep'));
          await tester.pumpWidget(const VeloraApp());
          final navigator = tester.state<NavigatorState>(
            find.byType(Navigator),
          );
          unawaited(
            navigator.pushReplacement<void, void>(
              MaterialPageRoute(builder: (_) => _app(auth, session).home!),
            ),
          );
          await tester.pumpAndSettle();
          await tester.pump(const Duration(seconds: 3));
        }

        Future<void> openAppearance() async {
          await tester.scrollUntilVisible(
            appearance,
            160,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(appearance);
          await tester.pumpAndSettle();
          await tester.tap(appearance);
          await tester.pumpAndSettle();
        }

        Future<void> select(String option) async {
          final choice = find.byKey(ValueKey('preference-option-$option'));
          await tester.ensureVisible(choice);
          await tester.pumpAndSettle();
          await tester.tap(choice);
          await tester.pumpAndSettle();
        }

        void expectAppearance(Brightness brightness, String label) {
          final rendered = Theme.of(tester.element(appearance));
          expect(rendered.brightness, brightness);
          expect(
            rendered.scaffoldBackgroundColor,
            brightness == Brightness.dark
                ? AppTheme.dark.scaffoldBackgroundColor
                : AppTheme.light.scaffoldBackgroundColor,
          );
          expect(tester.widget<Text>(value).data, label);
        }

        await boot();
        await openAppearance();
        // A valid token refresh can rebuild Settings while the sheet is open.
        auth.changes.add(auth.user);
        await tester.pumpAndSettle();
        await select('dark');
        expectAppearance(Brightness.dark, ms ? 'Gelap' : 'Dark');
        expect(prefs.getBool('darkModePrep'), isTrue);

        final business = find.widgetWithText(
          ListTile,
          ms ? 'Maklumat Perniagaan' : 'Business Information',
        );
        await tester.scrollUntilVisible(
          business,
          -140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(business);
        await tester.pumpAndSettle();
        await tester.tap(business);
        await tester.pumpAndSettle();
        final pageTitle = find.widgetWithText(
          AppBar,
          ms ? 'Maklumat Perniagaan' : 'Business Information',
        );
        expect(Theme.of(tester.element(pageTitle)).brightness, Brightness.dark);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox());
        AppTheme.mode.value = ThemeMode.light;
        await boot();
        await openAppearance();
        expect(
          find.byKey(const ValueKey('preference-option-dark')),
          findsOneWidget,
        );
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        expectAppearance(Brightness.dark, ms ? 'Gelap' : 'Dark');

        await openAppearance();
        await select('light');
        expectAppearance(Brightness.light, ms ? 'Cerah' : 'Light');
        expect(prefs.getBool('darkModePrep'), isFalse);
        await openAppearance();
        await select('system');
        expectAppearance(Brightness.light, ms ? 'Sistem' : 'System');
        expect(prefs.containsKey('darkModePrep'), isFalse);
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        expectAppearance(Brightness.dark, ms ? 'Sistem' : 'System');

        await openAppearance();
        auth.user = _User('other');
        auth.changes.add(auth.user);
        await tester.pumpAndSettle();
        await select('light');
        expect(session.isActive, isFalse);
        expect(AppTheme.mode.value, ThemeMode.system);
        expect(prefs.containsKey('darkModePrep'), isFalse);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'menu label sizes match App Information at $width (Malay=$ms)',
      (tester) async {
        final auth = _Auth();
        addTearDown(auth.changes.close);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(Size(width, 600));
        await tester.pumpWidget(
          MaterialApp(
            theme: ms ? AppTheme.dark : AppTheme.light,
            locale: Locale(ms ? 'ms' : 'en'),
            supportedLocales: const [Locale('en'), Locale('ms')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: _app(auth, _session()).home,
          ),
        );
        await tester.pumpAndSettle();
        final sizes = <double?>[];
        final labels = ms
            ? [
                'Maklumat Perniagaan',
                'Pengurusan Pasukan',
                'Penampilan',
                'Bahasa',
              ]
            : [
                'Business Information',
                'Team Management',
                'Appearance',
                'Language',
              ];
        for (final label in labels) {
          final entry = find.text(label);
          await tester.scrollUntilVisible(
            entry,
            120,
            scrollable: find.byType(Scrollable).first,
          );
          final style = tester.widget<Text>(entry).style!;
          sizes.add(style.fontSize);
          expect(style.fontWeight, FontWeight.w500);
        }
        final reference = find.text(ms ? 'Nama Aplikasi' : 'App Name');
        await tester.scrollUntilVisible(
          reference,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        final size = tester.widget<Text>(reference).style!.fontSize;
        expect(size, 13);
        expect(sizes, everyElement(size));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final role in CafeRole.values) {
    testWidgets(
      'verified ${role.name} uses session authority and authenticated profile',
      (tester) async {
        final auth = _Auth(), session = _session(role: role);
        await tester.pumpWidget(_app(auth, session));
        await tester.pumpAndSettle();
        expect(find.text('actor@example.test'), findsOneWidget);
        expect(find.text('Verified'), findsNothing);
        expect(find.text('Email unverified'), findsNothing);
        await _openBusinessInformation(tester);
        await tester.scrollUntilVisible(find.text('Account Role'), 100);
        expect(
          find.descendant(
            of: find.widgetWithText(SettingsDetailRow, 'Account Role'),
            matching: find.text(role == CafeRole.owner ? 'Owner' : 'Staff'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('by default'), findsNothing);
        expect(session.membershipGeneration, 7);
        await _closeBusinessInformation(tester);
        await tester.scrollUntilVisible(find.text('Team Management'), 100);
        expect(
          find.text(
            role == CafeRole.owner
                ? 'Manage staff and invitations'
                : 'View your membership',
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<ListTile>(
                find.widgetWithText(ListTile, 'Team Management'),
              )
              .onTap,
          isNotNull,
        );
        await tester.pumpWidget(const SizedBox());
        await auth.changes.close();
      },
    );
  }

  for (final type in const {
    'Restaurant': 'Restaurant',
    'Café': 'Café',
    'Bakery': 'Bakery',
    'Beverage Shop': 'Beverage Shop',
    'Catering': 'Catering',
    'Food Stall / Kiosk': 'Food Stall / Kiosk',
    'Food Truck': 'Food Truck',
    'Cloud Kitchen': 'Cloud Kitchen',
    'Other': 'Other F&B Business',
    'cafe': 'Café',
    'restaurant': 'Restaurant',
    'bakery': 'Bakery',
  }.entries) {
    testWidgets('verified workspace displays ${type.value}', (tester) async {
      final auth = _Auth();
      await tester.pumpWidget(_app(auth, _session(businessType: type.key)));
      await tester.pumpAndSettle();
      await _openBusinessInformation(tester);
      await tester.scrollUntilVisible(find.text(type.value), 100);
      expect(
        find.descendant(
          of: find.widgetWithText(SettingsDetailRow, 'Workspace'),
          matching: find.text(type.value),
        ),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Business Name'), 100);
      expect(
        find.descendant(
          of: find.widgetWithText(SettingsDetailRow, 'Business Name'),
          matching: find.text('Market Kitchen'),
        ),
        findsOneWidget,
      );
      expect(find.text('Business Type'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await auth.changes.close();
    });
  }

  testWidgets('missing optional fields keep the verified account usable', (
    tester,
  ) async {
    final auth = _Auth()..user = _User('actor', optionalFields: false);
    await tester.pumpWidget(
      _app(auth, _session(businessName: null, businessType: null)),
    );
    await tester.pumpAndSettle();
    expect(find.text('No display name'), findsOneWidget);
    expect(find.text('No email connected'), findsOneWidget);
    await _openBusinessInformation(tester);
    await tester.scrollUntilVisible(
      find.text('Workspace category unavailable'),
      100,
    );
    expect(find.text('Business name unavailable'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await auth.changes.close();
  });

  testWidgets('settings shows the verified workspace business address', (
    tester,
  ) async {
    final auth = _Auth();
    await tester.pumpWidget(
      _app(auth, _session(businessAddress: '12 Market Street')),
    );
    await tester.pumpAndSettle();
    await _openBusinessInformation(tester);
    await tester.scrollUntilVisible(find.text('12 Market Street'), 100);
    expect(find.text('Business Address'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await auth.changes.close();
  });

  for (final width in [320.0, 360.0, 393.0, 430.0, 768.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'Profile and editor at $width with ${scale}x text and keyboard',
        (tester) async {
          tester.view.physicalSize = Size(width, 568);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          final auth = _Auth()
            ..user = (_User('actor')
              ..editedName = 'Alexandria Noor Rose of the Market Kitchen');
          const business =
              'North Market Bakery and Catering at the Riverside Food Hall';
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: SettingsPage(
                auth: auth,
                avatarFirestore: auth.avatarFirestore,
                workspaceSession: _session(businessName: business),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final edit = tester
              .widget<ProfileHeaderCard>(find.byType(ProfileHeaderCard))
              .onEdit!;
          edit();
          edit();
          await tester.pumpAndSettle();
          expect(
            find.byType(EditProfilePage, skipOffstage: false),
            findsOneWidget,
          );
          final preview = find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == 'Profile photo preview',
          );
          expect(tester.getSize(preview), const Size.square(68));
          expect(
            tester.getTopLeft(preview).dy -
                tester.getBottomLeft(find.byType(AppBar)).dy,
            inInclusiveRange(12, 16),
          );
          tester.view.viewInsets = const FakeViewPadding(bottom: 220);
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).first, 'Market Owner');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Cancel'));
          await tester.tap(find.text('Cancel').hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('Discard changes?'), findsOneWidget);
          await tester.tap(find.text('Discard'));
          await tester.pumpAndSettle();
          final businessLabel = find.text(business);
          await tester.scrollUntilVisible(businessLabel, 100);
          await Scrollable.ensureVisible(
            tester.element(businessLabel),
            alignment: .5,
          );
          await tester.pumpAndSettle();
          final viewport = tester.getRect(find.byType(ListView));
          final label = tester.getRect(businessLabel);
          expect(label.top, greaterThanOrEqualTo(viewport.top));
          expect(label.bottom, lessThanOrEqualTo(viewport.bottom));
          expect(tester.widget<Text>(businessLabel).maxLines, isNull);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await auth.changes.close();
        },
      );
    }
  }

  for (final width in [320.0, 360.0, 393.0, 430.0, 768.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final dark in [false, true]) {
        for (final ms in [false, true]) {
          testWidgets(
            'Profile and Business Information at $width, scale $scale, dark=$dark, Malay=$ms',
            (tester) async {
              tester.view.physicalSize = Size(width, 640);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              final auth = _Auth();
              final role = dark == ms ? CafeRole.owner : CafeRole.staff;
              const business =
                  'North Market Bakery and Catering at the Riverside Food Hall';
              const address =
                  'Unit 17, North Market Riverside Food Hall and Community Centre';
              await tester.pumpWidget(
                MaterialApp(
                  locale: Locale(ms ? 'ms' : 'en'),
                  supportedLocales: const [Locale('en'), Locale('ms')],
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  theme: dark ? AppTheme.dark : AppTheme.light,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: SettingsPage(
                    auth: auth,
                    avatarFirestore: auth.avatarFirestore,
                    workspaceSession: _session(
                      role: role,
                      businessName: business,
                      businessAddress: address,
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(find.text(ms ? 'Profil' : 'Profile'), findsOneWidget);
              await tester.tap(find.byType(ProfileHeaderCard));
              await tester.pumpAndSettle();
              expect(
                find.widgetWithText(
                  AppBar,
                  ms ? 'Sunting Profil' : 'Edit Profile',
                ),
                findsOneWidget,
              );
              expect(find.byType(TextField), findsOneWidget);
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
              final appearance = find.byKey(
                const ValueKey('appearance-preference-row'),
              );
              await tester.scrollUntilVisible(appearance, 120);
              await tester.ensureVisible(appearance);
              await tester.pumpAndSettle();
              expect(
                tester.getSize(appearance).height,
                greaterThanOrEqualTo(48),
              );
              await tester.tap(appearance);
              await tester.pumpAndSettle();
              expect(find.text(ms ? 'Gelap' : 'Dark'), findsOneWidget);
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
              final signOut = find.widgetWithText(
                OutlinedButton,
                ms ? 'Log Keluar' : 'Sign Out',
              );
              await tester.scrollUntilVisible(signOut, 120);
              await tester.ensureVisible(signOut);
              await tester.pumpAndSettle();
              expect(signOut.hitTestable(), findsOneWidget);
              expect(tester.getSize(signOut).height, greaterThanOrEqualTo(48));
              final businessEntry = find.widgetWithText(
                ListTile,
                ms ? 'Maklumat Perniagaan' : 'Business Information',
              );
              await tester.scrollUntilVisible(businessEntry, -120);
              await tester.ensureVisible(businessEntry);
              await tester.pumpAndSettle();
              await tester.tap(businessEntry);
              await tester.pumpAndSettle();
              final addressRow = find.widgetWithText(
                SettingsDetailRow,
                address,
              );
              await tester.scrollUntilVisible(addressRow, 120);
              await tester.ensureVisible(addressRow);
              await tester.pumpAndSettle();
              expect(addressRow.hitTestable(), findsOneWidget);
              expect(find.text('cafe'), findsNothing);
              expect(tester.takeException(), isNull);
              await tester.pumpWidget(const SizedBox());
              await auth.changes.close();
            },
          );
        }
      }
    }
  }

  for (final kind in ['missing', 'invalidated', 'wrong-user', 'unverified']) {
    testWidgets('$kind authority has no Owner fallback or workspace actions', (
      tester,
    ) async {
      final auth = _Auth();
      final session = kind == 'missing'
          ? null
          : _session(
              role: kind == 'unverified' ? CafeRole.staff : CafeRole.owner,
            );
      if (kind == 'invalidated') session!.invalidate();
      if (kind == 'wrong-user') auth.user = _User('other');
      if (kind == 'unverified') {
        auth.user = _User('actor', emailVerified: false);
      }
      await tester.pumpWidget(_app(auth, session));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ProfileHeaderCard>(find.byType(ProfileHeaderCard)).onEdit,
        isNull,
      );
      await tester.scrollUntilVisible(find.text('Account Role'), 100);
      expect(find.text('Workspace access not verified'), findsOneWidget);
      expect(find.text('Business Name'), findsNothing);
      final businessEntry = find.widgetWithText(
        ListTile,
        'Business Information',
      );
      await tester.scrollUntilVisible(businessEntry, 100);
      expect(tester.widget<ListTile>(businessEntry).onTap, isNull);
      if (kind == 'unverified') {
        expect(find.text('Email unverified'), findsNothing);
        expect(find.text('Verified'), findsNothing);
      }
      await tester.scrollUntilVisible(find.text('Team Management'), 100);
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Team Management'))
            .onTap,
        isNull,
      );
      await tester.pumpWidget(const SizedBox());
      await auth.changes.close();
    });
  }

  testWidgets('unsupported notification switches and Menu are absent', (
    tester,
  ) async {
    final auth = _Auth();
    await tester.pumpWidget(_app(auth, _session()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sign Out'), 180);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text('Menu Management'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await auth.changes.close();
  });

  testWidgets('preference load failure is safe and retry can recover', (
    tester,
  ) async {
    final auth = _Auth();
    var fail = true;
    await tester.pumpWidget(
      _app(
        auth,
        _session(),
        preferences: () async {
          if (fail) throw StateError('PRIVATE FAILURE');
          return SharedPreferences.getInstance();
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Retry preferences'), 150);
    expect(find.text('Local preferences could not be loaded.'), findsOneWidget);
    fail = false;
    await _tap(tester, 'Retry preferences');
    await tester.pumpAndSettle();
    expect(find.text('Local preferences could not be loaded.'), findsNothing);
    expect(find.textContaining('PRIVATE'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await auth.changes.close();
  });

  testWidgets(
    'preference save failure restores displayed choice and reports failure',
    (tester) async {
      final auth = _Auth();
      var calls = 0;
      await tester.pumpWidget(
        _app(
          auth,
          _session(),
          preferences: () async {
            if (++calls > 1) throw StateError('PRIVATE FAILURE');
            return SharedPreferences.getInstance();
          },
        ),
      );
      await tester.pumpAndSettle();
      final appearance = find.byKey(
        const ValueKey('appearance-preference-row'),
      );
      await tester.scrollUntilVisible(
        find.text('Preferences'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.scrollUntilVisible(
        appearance,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(appearance);
      await tester.pumpAndSettle();
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preference-option-dark')));
      await tester.pumpAndSettle();
      expect(
        find.text('Preference could not be saved. Please retry.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('appearance-preference-value')),
            )
            .data,
        'System',
      );
      await tester.pumpWidget(const SizedBox());
      await auth.changes.close();
    },
  );

  testWidgets(
    'appearance saves the local theme and profile edit remains reachable',
    (tester) async {
      final auth = _Auth();
      final initialMode = AppTheme.mode.value;
      addTearDown(() => AppTheme.mode.value = initialMode);
      final settings = _app(auth, _session());
      await tester.pumpWidget(
        ValueListenableBuilder<ThemeMode>(
          valueListenable: AppTheme.mode,
          builder: (context, mode, _) => MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            home: settings.home,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<ProfileHeaderCard>(find.byType(ProfileHeaderCard)).onEdit,
        isNotNull,
      );
      final appearance = find.byKey(
        const ValueKey('appearance-preference-row'),
      );
      await tester.scrollUntilVisible(
        find.text('Preferences'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.scrollUntilVisible(
        appearance,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(appearance);
      await tester.pumpAndSettle();
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preference-option-dark')));
      await tester.pumpAndSettle();
      expect(
        (await SharedPreferences.getInstance()).getBool('darkModePrep'),
        true,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('appearance-preference-value')),
            )
            .data,
        'Dark',
      );
      expect(
        Theme.of(tester.element(find.text('Appearance'))).brightness,
        Brightness.dark,
      );
      await tester.ensureVisible(appearance);
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preference-option-system')));
      await tester.pumpAndSettle();
      expect(AppTheme.mode.value, ThemeMode.system);
      expect(
        (await SharedPreferences.getInstance()).containsKey('darkModePrep'),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
      await auth.changes.close();
    },
  );

  testWidgets(
    'logout ignores pending preference completion and clears routes',
    (tester) async {
      final auth = _Auth();
      final session = _session(), pending = Completer<SharedPreferences>();
      var calls = 0;
      auth.signOutGate = Completer<void>();
      await tester.pumpWidget(
        _app(
          auth,
          session,
          preferences: () {
            return ++calls == 1
                ? SharedPreferences.getInstance()
                : pending.future;
          },
        ),
      );
      await tester.pumpAndSettle();
      final appearance = find.byKey(
        const ValueKey('appearance-preference-row'),
      );
      await tester.scrollUntilVisible(
        find.text('Preferences'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.scrollUntilVisible(
        appearance,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(appearance);
      await tester.pumpAndSettle();
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preference-option-dark')));
      await tester.pump();
      await tester.pumpAndSettle();
      await _tap(tester, 'Sign Out');
      await tester.pump();
      expect(session.isActive, false);
      expect(auth.signOuts, 1);
      await tester.tap(find.text('Sign Out'));
      await tester.pump();
      expect(auth.signOuts, 1);
      auth.signOutGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(SettingsPage), findsNothing);
      pending.complete(await SharedPreferences.getInstance());
      await tester.pumpAndSettle();
      expect(
        (await SharedPreferences.getInstance()).getBool('darkModePrep'),
        isNull,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await auth.changes.close();
    },
  );

  testWidgets(
    'failed logout reports failure without restoring Owner authority',
    (tester) async {
      final auth = _Auth()..failSignOut = true, session = _session();
      await tester.pumpWidget(_app(auth, session));
      await tester.pumpAndSettle();
      await _tap(tester, 'Sign Out');
      await tester.pumpAndSettle();
      expect(find.text('Sign out failed. Please retry.'), findsOneWidget);
      expect(session.isActive, false);
      await tester.scrollUntilVisible(find.text('Account Role'), -180);
      await tester.pumpAndSettle();
      expect(find.text('Workspace access not verified'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await auth.changes.close();
    },
  );

  testWidgets(
    'account replacement invalidates session while preferences are pending',
    (tester) async {
      final auth = _Auth(), session = _session();
      final pending = Completer<SharedPreferences>();
      await tester.pumpWidget(
        _app(auth, session, preferences: () => pending.future),
      );
      await tester.pump();
      auth.user = _User('other');
      auth.changes.add(auth.user);
      await tester.pump();
      pending.complete(await SharedPreferences.getInstance());
      await tester.pumpAndSettle();
      expect(session.isActive, false);
      await tester.scrollUntilVisible(find.text('Account Role'), 100);
      expect(find.text('Workspace access not verified'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await auth.changes.close();
    },
  );

  testWidgets(
    'a rejected storage acknowledgement is reported as an unsuccessful save',
    (tester) async {
      final auth = _Auth();
      await tester.pumpWidget(
        _app(auth, _session(), preferences: () async => _RejectedPreferences()),
      );
      await tester.pumpAndSettle();
      final appearance = find.byKey(
        const ValueKey('appearance-preference-row'),
      );
      await tester.scrollUntilVisible(
        find.text('Preferences'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.scrollUntilVisible(
        appearance,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(appearance);
      await tester.pumpAndSettle();
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preference-option-dark')));
      await tester.pumpAndSettle();
      expect(
        find.text('Preference could not be saved. Please retry.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('appearance-preference-value')),
            )
            .data,
        'System',
      );
      await tester.pumpWidget(const SizedBox());
      await auth.changes.close();
    },
  );

  for (final destination in ['Team Management']) {
    testWidgets(
      '$destination retains its existing independently verified destination',
      (tester) async {
        final auth = _Auth(), observer = _Routes();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            navigatorObservers: [observer],
            home: SettingsPage(workspaceSession: _session(), auth: auth),
          ),
        );
        await tester.pumpAndSettle();
        await _tap(tester, destination);
        // Inspect navigation without starting the destination's Firebase defaults.
        final route = observer.latest! as MaterialPageRoute<dynamic>;
        final page = route.builder(tester.element(find.byType(SettingsPage)));
        expect(page, isA<TeamManagementPage>());
        await tester.pumpWidget(const SizedBox());
        await auth.changes.close();
      },
    );
  }

  testWidgets('authenticated profile card opens the new profile editor', (
    tester,
  ) async {
    final auth = _Auth();
    await tester.pumpWidget(_app(auth, _session()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ProfileHeaderCard));
    await tester.pumpAndSettle();
    expect(find.byType(EditProfilePage), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Updated account');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Updated account'), findsOneWidget);
    expect((auth.user! as _User).nameUpdates, 1);
    expect((auth.user! as _User).photoUpdates, 0);
    expect(auth.avatarFirestore.transactionCalls, 0);
    await tester.pumpWidget(const SizedBox());
    await auth.changes.close();
  });

  testWidgets('membership loss dismisses editor and fences a pending edit', (
    tester,
  ) async {
    const verified = CafeWorkspace(
      cafeId: 'cafe',
      uid: 'actor',
      ownerUid: 'owner',
      role: CafeRole.staff,
      businessName: 'Private Kitchen',
    );
    final session = WorkspaceSession.fromVerified(verified);
    final auth = _Auth();
    final user = auth.user! as _User;
    user.pendingName = Completer<void>();
    final authority = StreamController<bool>.broadcast(sync: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: WorkspaceSessionBoundary(
          session: session,
          identities: Stream.value('actor'),
          authority: authority.stream,
          resolve: () async => verified,
          child: SettingsPage(
            auth: auth,
            workspaceSession: session,
            avatarFirestore: auth.avatarFirestore,
          ),
        ),
      ),
    );
    authority.add(true);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ProfileHeaderCard));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Pending update');
    expect(find.byType(EditProfilePage), findsOneWidget);
    expect(find.text('Photo URL'), findsNothing);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    expect(user.nameUpdates, 1);
    authority.add(false);
    await tester.pumpAndSettle();
    user.pendingName!.complete();
    await tester.pumpAndSettle();
    expect(session.isActive, false);
    expect(user.photoUpdates, 0);
    expect(auth.avatarFirestore.transactionCalls, 0);
    expect(find.byType(EditProfilePage), findsNothing);
    expect(find.text('Private Kitchen'), findsNothing);
    expect(find.byType(SettingsPage), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await authority.close();
    await auth.changes.close();
  });

  testWidgets('same-account workspace replacement removes prior presentation', (
    tester,
  ) async {
    final auth = _Auth();
    var session = _session(businessName: 'Prior workspace');
    late StateSetter replace;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            replace = setState;
            return SettingsPage(auth: auth, workspaceSession: session);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Prior workspace'), 100);
    expect(find.text('Prior workspace'), findsOneWidget);
    replace(
      () => session = _session(
        role: CafeRole.staff,
        generation: 8,
        businessName: 'Current workspace',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Prior workspace'), findsNothing);
    expect(find.text('Current workspace'), findsOneWidget);
    await _openBusinessInformation(tester);
    expect(find.text('Prior workspace'), findsNothing);
    expect(find.widgetWithText(SettingsDetailRow, 'Staff'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await auth.changes.close();
  });
}
