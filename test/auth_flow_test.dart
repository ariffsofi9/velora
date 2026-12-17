import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/core/localization/app_language.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/screens/auth/login_page.dart';
import 'package:velora/screens/auth/owner_email_verification_page.dart';
import 'package:velora/screens/auth/signup_page.dart';
import 'package:velora/screens/auth/splash_page.dart';
import 'package:velora/screens/auth/welcome_page.dart';
import 'package:velora/screens/auth/workspace_gate.dart';
import 'package:velora/screens/dashboard/dashboard_page.dart';
import 'package:velora/screens/team/staff_invitation_page.dart';
import 'package:velora/services/auth_service.dart';
import 'package:velora/services/workspace_resolver.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/screens/business_setup/business_setup_page.dart';

import 'package:velora/services/firebase_startup_config.dart';
import 'package:velora/services/user_profile_service.dart';

class _NoWorkspace extends Fake implements WorkspaceResolver {
  @override
  Future<CafeWorkspace> resolve() async =>
      throw const WorkspaceResolutionException(
        WorkspaceFailure.missingMembership,
      );
}

class _User extends Fake implements User {
  final List<String> events;
  final Future<void> Function()? onSend;
  String? name;
  final String address;
  @override
  String uid = 'registered-user';
  bool verified = false;
  _User(this.events, [this.onSend, this.address = 'owner@example.test']);
  @override
  String get email => address;
  @override
  String? get displayName => name;
  @override
  bool get emailVerified => verified;
  @override
  Future<void> reload() async {}
  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async =>
      _VerifiedToken();
  @override
  Future<void> updateDisplayName(String? value) async {
    name = value;
    events.add('name');
  }

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    expect(settings, isNull);
    events.add('sendVerification');
    await onSend?.call();
  }
}

class _VerifiedToken extends Fake implements IdTokenResult {
  @override
  Map<String, dynamic> get claims => {'email_verified': true};
}

const _realOptions = FirebaseOptions(
  projectId: 'velora-73222',
  appId: 'fixture',
  messagingSenderId: 'fixture',
  apiKey: 'fixture',
);

class _App extends Fake implements FirebaseApp {
  @override
  FirebaseOptions get options => _realOptions;
}

class _Credential extends Fake implements UserCredential {
  final User? value;
  _Credential(this.value);
  @override
  User? get user => value;
}

class _Auth extends Fake implements FirebaseAuth {
  final List<String> events;
  User? user;
  bool failCreate = false;
  bool nullCredential = false;
  bool failSignOut = false;
  bool verifiedOnLogin = false;
  int creates = 0;
  Future<void> Function()? onSignOut;
  Future<void> Function()? onSend;
  Stream<User?>? restoration;
  _Auth(this.events);
  @override
  User? get currentUser => user;
  @override
  FirebaseApp get app => _App();
  @override
  Stream<User?> authStateChanges() =>
      restoration ??
      Stream<User?>.multi((events) {
        events.onCancel = () async {};
        events.addSync(user);
      });

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    creates++;
    events.add('create');
    if (failCreate) throw FirebaseAuthException(code: 'email-already-in-use');
    if (nullCredential) return _Credential(null);
    user = _User(events, onSend, email);
    return _Credential(user);
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    events.add('login');
    user = _User(events, null, email)..verified = verifiedOnLogin;
    return _Credential(user);
  }

  @override
  Future<void> signOut() async {
    events.add('signOut');
    await onSignOut?.call();
    if (failSignOut) {
      throw FirebaseAuthException(code: 'network-request-failed');
    }
    user = null;
  }
}

class _Profiles extends Fake implements UserProfileService {
  final List<String> events;
  Future<void> Function()? save;
  String? submittedName;
  _Profiles(this.events);
  @override
  Future<void> createUserProfileIfNeeded(
    User user, {
    String? initialUsername,
  }) async {
    submittedName = initialUsername;
    events.add('profile');
    await save?.call();
    events.add('profileSaved');
  }
}

void main() {
  late List<String> events;
  late _Auth auth;
  late _Profiles profiles;
  late AuthService service;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    events = [];
    auth = _Auth(events);
    profiles = _Profiles(events);
    service = AuthService(auth: auth, profiles: profiles);
  });
  Future<void> register() => service.register(
    name: 'Cafe Owner',
    email: 'owner@example.test',
    password: 'test-password',
  );

  test('Owner registration signs out and requires explicit login', () async {
    await service.registerOwner(
      name: 'Cafe Owner',
      email: 'owner@example.test',
      password: 'test-password',
    );
    expect(events, ['create', 'name', 'profile', 'profileSaved', 'signOut']);
    expect(auth.creates, 1);
    expect(auth.currentUser, isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('velora_registration_requires_login'), isTrue);

    // A restarted application must not restore registration credentials.
    final restarted = AuthService(auth: auth, profiles: profiles);
    expect(await restarted.canRestoreSession(), isFalse);
    expect(auth.currentUser, isNull);

    // Explicit login restores normal session persistence.
    await restarted.signIn(
      email: 'owner@example.test',
      password: 'test-password',
    );
    expect(auth.currentUser, isNotNull);
    expect(prefs.getBool('velora_registration_requires_login'), isFalse);
    expect(await restarted.canRestoreSession(), isTrue);

    // Explicit logout must prevent subsequent restoration.
    await restarted.signOut();
    expect(await restarted.canRestoreSession(), isFalse);
  });

  test(
    'Staff registration waits for profile creation before signing out',
    () async {
      final save = Completer<void>();
      profiles.save = () => save.future;
      final registration = register();
      await Future<void>.delayed(Duration.zero);
      expect(events, ['create', 'name', 'profile']);
      expect(auth.currentUser?.displayName, 'Cafe Owner');
      save.complete();
      await registration;
      expect(profiles.submittedName, 'Cafe Owner');
      expect(events, [
        'create',
        'name',
        'profile',
        'profileSaved',
        'sendVerification',
        'signOut',
      ]);
      expect(auth.currentUser, isNull);
      expect(await service.canRestoreSession(), isFalse);
    },
  );

  test(
    'Unverified manual login clears registration guard and restores persistence',
    () async {
      await register();
      await service.signIn(
        email: 'owner@example.test',
        password: 'test-password',
      );
      expect(auth.currentUser?.emailVerified, isFalse);
      expect(await service.canRestoreSession(), isTrue);
      expect(events.where((e) => e == 'login'), hasLength(1));
    },
  );

  test(
    'Profile failure signs out and reports incomplete setup, not success',
    () async {
      profiles.save = () async => throw StateError('simulated storage failure');
      await expectLater(
        register(),
        throwsA(
          isA<AuthFlowException>().having(
            (e) => e.message,
            'message',
            contains('profile setup did not finish'),
          ),
        ),
      );
      expect(auth.currentUser, isNull);
      expect(auth.creates, 1);
      expect(await service.canRestoreSession(), isFalse);
      profiles.save = null;
      await service.signIn(
        email: 'owner@example.test',
        password: 'test-password',
      );
      expect(await service.canRestoreSession(), isTrue);
    },
  );

  test('Failed sign-out cannot auto-restore the newly created session', () async {
    auth.failSignOut = true;
    await expectLater(
      register(),
      throwsA(
        isA<AuthFlowException>().having(
          (e) => e.message,
          'message',
          contains('sign-out could not be completed'),
        ),
      ),
    );
    expect(auth.currentUser, isNotNull);
    // A fresh service instance sees the persistent guard even after app restart.
    final restarted = AuthService(auth: auth, profiles: profiles);
    expect(await restarted.canRestoreSession(), isFalse);
    auth.failSignOut = false;
    await restarted.signIn(
      email: 'owner@example.test',
      password: 'test-password',
    );
    expect(await restarted.canRestoreSession(), isTrue);
  });

  test(
    'Account creation errors preserve Firebase error codes and never save a profile',
    () async {
      auth.failCreate = true;
      await expectLater(
        register(),
        throwsA(
          isA<FirebaseAuthException>().having(
            (e) => e.code,
            'code',
            'email-already-in-use',
          ),
        ),
      );
      expect(events, isNot(contains('profile')));
      expect(await service.canRestoreSession(), isFalse);

      await service.signIn(
        email: 'owner@example.test',
        password: 'test-password',
      );
      expect(events.where((event) => event == 'profile'), hasLength(1));
      expect(auth.currentUser, isNotNull);
      expect(await service.canRestoreSession(), isTrue);
    },
  );

  test('Every login idempotently ensures the current user profile', () async {
    await service.signIn(
      email: 'owner@example.test',
      password: 'test-password',
    );

    expect(events, ['login', 'profile', 'profileSaved']);
    expect(auth.currentUser, isNotNull);
  });

  test(
    'Interrupted registration profile recovery must succeed before login returns',
    () async {
      await register();
      profiles.save = () async => throw StateError('simulated storage failure');
      await expectLater(
        service.signIn(email: 'owner@example.test', password: 'test-password'),
        throwsA(isA<AuthFlowException>()),
      );
      expect(auth.currentUser, isNull);
      expect(await service.canRestoreSession(), isFalse);
    },
  );

  test('Null account response never claims successful registration', () async {
    auth.nullCredential = true;
    await expectLater(
      register(),
      throwsA(
        isA<AuthFlowException>().having(
          (e) => e.message,
          'message',
          contains('could not be confirmed'),
        ),
      ),
    );
    expect(events, isNot(contains('profile')));
    expect(await service.canRestoreSession(), isFalse);
  });

  test(
    'Existing sessions are restored for the separate workspace checkpoint',
    () async {
      auth.user = _User(events);
      expect(await service.canRestoreSession(), isTrue);
      expect(events, isEmpty);
    },
  );

  Future<void> submit(WidgetTester tester, String label) async {
    await tester.pumpAndSettle();
    final button = find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> openSignup(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SignUpPage(
          authService: service,
          workspaceResolver: _NoWorkspace(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Cafe Owner');
    await tester.enterText(fields.at(1), 'owner@example.test');
    await tester.enterText(fields.at(2), 'test-password');
    await tester.enterText(fields.at(3), 'test-password');
    final submit = find.byType(FilledButton);
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pump();
  }

  testWidgets(
    'Owner signup waits for sign-out and opens Login before Business Setup',
    (tester) async {
      final save = Completer<void>();
      final signOut = Completer<void>();
      profiles.save = () => save.future;
      auth.onSignOut = () => signOut.future;
      await openSignup(tester);
      expect(find.byType(SignUpPage), findsOneWidget);
      expect(find.byType(BusinessSetupPage), findsNothing);
      save.complete();
      await tester.pump();
      expect(events, ['create', 'name', 'profile', 'profileSaved', 'signOut']);
      expect(find.byType(SignUpPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
      signOut.complete();
      await tester.pumpAndSettle();
      expect(auth.currentUser, isNull);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(SignUpPage), findsNothing);
      expect(find.byType(WorkspaceGate), findsNothing);
      expect(find.byType(BusinessSetupPage), findsNothing);
      expect(find.byType(DashboardPage), findsNothing);
      expect(
        Navigator.of(tester.element(find.byType(LoginPage))).canPop(),
        isFalse,
      );
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'owner@example.test');
      await tester.enterText(fields.at(1), 'test-password');
      await submit(tester, 'Log In');
      expect(auth.currentUser?.emailVerified, isFalse);
      expect(events.where((event) => event == 'login'), hasLength(1));
      expect(find.byType(BusinessSetupPage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Owner sign-out failure stays on Sign Up', (tester) async {
    auth.failSignOut = true;
    await openSignup(tester);
    await tester.pumpAndSettle();
    expect(auth.creates, 1);
    expect(
      find.textContaining('sign-out could not be completed'),
      findsOneWidget,
    );
    expect(find.byType(SignUpPage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
    expect(find.byType(WorkspaceGate), findsNothing);
    expect(find.byType(BusinessSetupPage), findsNothing);
    expect(find.byType(DashboardPage), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'velora_registration_requires_login',
      ),
      isTrue,
    );
  });

  test('Owner registration leaves a replacement identity signed in', () async {
    final replacement = _User(events)..uid = 'replacement-user';
    profiles.save = () async => auth.user = replacement;
    await expectLater(
      service.registerOwner(
        name: 'Cafe Owner',
        email: 'owner@example.test',
        password: 'test-password',
      ),
      throwsA(isA<AuthFlowException>()),
    );
    expect(auth.currentUser, same(replacement));
    expect(events, isNot(contains('signOut')));
  });

  testWidgets(
    'Profile error stays on registration without success navigation',
    (tester) async {
      profiles.save = () async => throw StateError('simulated failure');
      await openSignup(tester);
      await tester.pumpAndSettle();
      expect(find.byType(SignUpPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
      expect(
        find.textContaining('profile setup did not finish'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Account created. Check your inbox'),
        findsNothing,
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
    },
  );

  Future<void> openInvitationRegistration(WidgetTester tester) async {
    await tester.pumpWidget(
      FirebaseStartupProfile(
        options: _realOptions,
        child: MaterialApp(
          theme: AppTheme.light,
          home: LoginPage(authService: service),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final signUp = find.widgetWithText(TextButton, 'Sign Up');
    await tester.ensureVisible(signUp);
    await tester.pumpAndSettle();
    expect(signUp.hitTestable(), findsOneWidget);
    await tester.tap(signUp);
    await tester.pumpAndSettle();

    final join = find.text('Staff');
    await tester.ensureVisible(join);
    await tester.pumpAndSettle();
    expect(join.hitTestable(), findsOneWidget);
    await tester.tap(join);
    await tester.pumpAndSettle();
    expect(find.byType(SignUpPage), findsNothing);
    final proceed = find.byKey(const ValueKey('account-continue'));
    await tester.ensureVisible(proceed);
    await tester.pumpAndSettle();
    await tester.tap(proceed);
    await tester.pumpAndSettle();
    expect(find.byType(SignUpPage), findsOneWidget);
    expect(events, isEmpty);
  }

  Finder field(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );

  Future<void> enter(WidgetTester tester, String label, String value) async {
    final input = field(label);
    await tester.ensureVisible(input);
    await tester.enterText(input, value);
  }

  testWidgets('uncertain email delivery keeps registration successful', (
    tester,
  ) async {
    auth.onSend = () async =>
        throw FirebaseAuthException(code: 'network-request-failed');
    await openInvitationRegistration(tester);
    await enter(tester, 'Full name', 'Cafe Staff');
    await enter(tester, 'Invited email address', 'staff@example.test');
    await enter(tester, 'Invitation code', 'fixture-invitation-code');
    await enter(tester, 'Password', 'fixture-password');
    await enter(tester, 'Confirm password', 'fixture-password');
    await submit(tester, 'Create Account');
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.textContaining('log in to check or resend it'), findsOneWidget);
    expect(events.where((event) => event == 'sendVerification'), hasLength(1));
    expect(auth.creates, 1);
    expect(auth.currentUser, isNull);
  });

  testWidgets(
    'new Staff retain invitation context and invalid codes fall back',
    (tester) async {
      const code = 'fixture-invitation-code';
      const password = 'fixture-password';
      await openInvitationRegistration(tester);
      await enter(tester, 'Full name', 'Cafe Staff');
      await enter(tester, 'Invited email address', 'staff@example.test');
      await enter(tester, 'Invitation code', code);
      await enter(tester, 'Password', password);
      await enter(tester, 'Confirm password', password);
      await submit(tester, 'Create Account');
      expect(auth.creates, 1);
      expect(profiles.submittedName, 'Cafe Staff');
      expect(events, [
        'create',
        'name',
        'profile',
        'profileSaved',
        'sendVerification',
        'signOut',
      ]);
      expect(
        tester.widget<TextField>(field('Password')).controller!.text,
        isEmpty,
      );
      expect(
        tester.widget<TextField>(field('Email address')).controller!.text,
        'staff@example.test',
      );

      await enter(tester, 'Password', password);
      await submit(tester, 'Log In');
      expect(find.byType(OwnerEmailVerificationPage), findsOneWidget);
      expect(find.byType(StaffInvitationPage), findsNothing);
      (auth.currentUser! as _User).verified = true;
      await submit(tester, 'Check again');
      expect(find.byType(StaffInvitationPage), findsOneWidget);
      final invitation = tester.widget<StaffInvitationPage>(
        find.byType(StaffInvitationPage),
      );
      expect(invitation.initialInvitationCode, code);
      expect(invitation.automaticInvitationEmail, 'staff@example.test');
      expect(
        tester.widget<TextField>(field('Invitation code')).controller!.text,
        isEmpty,
      );
      expect(
        tester.widget<TextField>(field('Invitation code')).obscureText,
        isTrue,
      );
      final preferences = await SharedPreferences.getInstance();
      final languageKey = AppLanguage.accountPreferenceKey(
        auth.currentUser!.uid,
      );
      expect(preferences.getString(languageKey), 'en');
      expect(
        preferences
            .getKeys()
            .where((key) => key != languageKey)
            .map(preferences.get),
        everyElement(isNot(isA<String>())),
      );
    },
  );

  testWidgets('an existing invited account can sign in without registering', (
    tester,
  ) async {
    auth.verifiedOnLogin = true;
    await openInvitationRegistration(tester);
    await enter(tester, 'Invited email address', 'staff@example.test');
    await submit(tester, 'Log In');
    await enter(tester, 'Password', 'fixture-password');
    await submit(tester, 'Log In');
    expect(find.byType(StaffInvitationPage), findsOneWidget);
    expect(events, ['login', 'profile', 'profileSaved']);
    expect(auth.creates, 0);
  });

  testWidgets(
    'Splash never restores an unfinished registration, even if sign-out fails',
    (tester) async {
      auth.failSignOut = true;
      await expectLater(register(), throwsA(isA<AuthFlowException>()));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SplashPage(authService: service),
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.byType(SplashPage), findsNothing);
      final login = find.text('Log In');
      await tester.ensureVisible(login);
      await tester.pumpAndSettle();
      expect(login.hitTestable(), findsOneWidget);
      await tester.tap(login);
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
    },
  );

  testWidgets('Splash waits for Auth restoration before showing Welcome', (
    tester,
  ) async {
    final restoration = StreamController<User?>.broadcast(sync: true);
    auth.restoration = restoration.stream;
    await tester.pumpWidget(
      MaterialApp(home: SplashPage(authService: service)),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(restoration.hasListener, isTrue);
    expect(find.byType(SplashPage), findsOneWidget);
    expect(find.byType(WelcomePage), findsNothing);
    restoration.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(WelcomePage), findsOneWidget);
    await restoration.close();
  });
}
