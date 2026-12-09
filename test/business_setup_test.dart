import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'helpers/owner_verification_fake.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/main.dart' show VeloraApp;
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/screens/business_setup/business_setup_page.dart';
import 'package:velora/screens/auth/login_page.dart';
import 'package:velora/screens/auth/workspace_session_boundary.dart';
import 'package:velora/screens/business_setup/business_setup_widgets.dart';
import 'package:velora/screens/business_setup/inventory_preferences_step.dart';
import 'package:velora/services/workspace_https_provisioner.dart';
import 'package:velora/services/workspace_creation_recovery.dart';
import 'package:velora/services/workspace_provisioning_service.dart';
import 'package:velora/services/workspace_resolver.dart';
import 'package:velora/services/owner_email_verification.dart';
import 'platform_journal_store_test.dart' show FakeTransactionalJournalEngine;

class _Provisioner implements WorkspaceProvisioner {
  final Future<WorkspaceCreationResult> Function(WorkspaceCreationRequest)
  callback;
  final requests = <WorkspaceCreationRequest>[];
  _Provisioner(this.callback);

  @override
  Future<WorkspaceCreationResult> createWorkspace(
    WorkspaceCreationRequest request,
  ) {
    requests.add(request);
    return callback(request);
  }
}

class _Resolver extends WorkspaceResolver {
  final Future<CafeWorkspace> Function() callback;
  int calls = 0;
  _Resolver(this.callback);

  @override
  Future<CafeWorkspace> resolve() {
    calls++;
    return callback();
  }
}

const _workspace = CafeWorkspace(
  cafeId: 'cafe-a',
  uid: 'owner-a',
  ownerUid: 'owner-a',
  role: CafeRole.owner,
);

Widget setupApp({
  ThemeData? theme,
  double scale = 1,
  double keyboard = 0,
  WorkspaceProvisioner? provisioner,
  WorkspaceResolver? resolver,
  OwnerEmailVerification? verification,
  WorkspaceCreationRecovery? creationRecovery,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: theme ?? AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      viewInsets: EdgeInsets.only(bottom: keyboard),
    ),
    child: child!,
  ),
  home: BusinessSetupPage(
    verification: verification ?? VerifiedOwnerFake(),
    provisioner: provisioner,
    creationRecovery: creationRecovery,
    resolver: resolver,
    sessionIdentities: Stream.value(_workspace.uid),
    sessionAuthority: Stream.value(true),
    homeBuilder: (_, session) =>
        Scaffold(body: Text('Verified Dashboard ${session.cafeId}')),
  ),
);

Future<void> tapSetup(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(
    target.hitTestable(),
    findsOneWidget,
    reason: 'Setup action must be reachable before tapping',
  );
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> enterBusiness(
  WidgetTester tester, {
  bool address = true,
  String businessType = 'Bakery',
}) async {
  await tester.enterText(
    find.byKey(const ValueKey('business-name')),
    '  Sunrise Cafe  ',
  );
  if (address) {
    await tester.enterText(
      find.byKey(const ValueKey('business-address')),
      '12 Market Street',
    );
  }
  await tester.pumpAndSettle();
  await tapSetup(tester, find.byKey(ValueKey('type-$businessType')));
  await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
}

SetupChoices choices(WidgetTester tester, String group) =>
    tester.widget<SetupChoices>(
      find.byWidgetPredicate(
        (widget) => widget is SetupChoices && widget.group == group,
      ),
    );

void main() {
  testWidgets('lost creation acknowledgement survives setup recreation', (
    tester,
  ) async {
    final engine = FakeTransactionalJournalEngine();
    WorkspaceCreationRecovery reopen() => WorkspaceCreationRecovery(
      engine: engine,
      projectId: 'velora-73222',
      uid: _workspace.uid,
      requireCurrent: () {},
    );
    final lost = _Provisioner((_) async {
      throw const WorkspaceHttpsProvisioningException(
        WorkspaceProvisioningFailure.timedOut,
        'deadline-exceeded',
        outcomeUncertain: true,
      );
    });
    await tester.pumpWidget(
      setupApp(provisioner: lost, creationRecovery: reopen()),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
    expect(lost.requests, hasLength(1));
    final operationId = await reopen().pending();
    expect(operationId, isNotNull);
    await tester.pumpWidget(const SizedBox());

    var visible = false;
    final resolver = _Resolver(() async {
      if (!visible) {
        throw const WorkspaceResolutionException(
          WorkspaceFailure.missingMembership,
        );
      }
      return _workspace;
    });
    final later429 = _Provisioner((_) async {
      throw const WorkspaceHttpsProvisioningException(
        WorkspaceProvisioningFailure.unavailable,
        'resource-exhausted',
        outcomeUncertain: false,
      );
    });
    await tester.pumpWidget(
      setupApp(
        provisioner: later429,
        creationRecovery: reopen(),
        resolver: resolver,
      ),
    );
    await tester.pumpAndSettle();
    expect(resolver.calls, 0);
    await tapSetup(tester, find.text('Recheck Workspace'));
    expect(later429.requests, isEmpty);
    expect(await reopen().pending(), operationId);
    visible = true;
    await tapSetup(tester, find.text('Recheck Workspace'));
    expect(later429.requests, isEmpty);
    expect(await reopen().pending(), isNull);
    expect(
      engine.values.keys.any((key) => key.endsWith('/$operationId')),
      isTrue,
    );
    expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
  });
  testWidgets(
    'verification round trip preserves draft and requires explicit Create tap',
    (tester) async {
      final verification = VerifiedOwnerFake(verified: false);
      final provisioner = _Provisioner(
        (_) async => const WorkspaceCreationResult(created: true),
      );
      await tester.pumpWidget(
        setupApp(
          verification: verification,
          provisioner: provisioner,
          resolver: _Resolver(() async => _workspace),
        ),
      );
      await enterBusiness(tester);
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      await tester.tap(find.byKey(const ValueKey('setup-dashboard')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('setup-dashboard')))
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('Verify email'));
      await tester.pumpAndSettle();
      expect(find.text('Verify email').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Verify email'));
      await tester.pumpAndSettle();
      verification.verified = true;
      await tester.tap(find.byKey(const ValueKey('owner-check-verification')));
      await tester.pumpAndSettle();
      expect(provisioner.requests, isEmpty);
      await tester.tap(find.byKey(const ValueKey('setup-dashboard')));
      await tester.pumpAndSettle();
      expect(provisioner.requests.single.businessName, 'Sunrise Cafe');
    },
  );
  testWidgets('unverified Owner cannot submit even an injected provisioner', (
    tester,
  ) async {
    final provisioner = _Provisioner(
      (_) async => const WorkspaceCreationResult(created: true),
    );
    await tester.pumpWidget(
      setupApp(
        provisioner: provisioner,
        verification: VerifiedOwnerFake(verified: false),
      ),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tester.tap(find.byKey(const ValueKey('setup-dashboard')));
    await tester.pumpAndSettle();
    expect(provisioner.requests, isEmpty);
    expect(find.text('Verify email'), findsOneWidget);
    expect(
      find.textContaining('Verify your email, then sign in again'),
      findsOneWidget,
    );
  });
  testWidgets(
    'backend-invalid form bounds reject before navigation and preserve text',
    (tester) async {
      await tester.pumpWidget(setupApp());
      await tester.enterText(find.byKey(const ValueKey('business-name')), 'a');
      await tapSetup(tester, find.byKey(const ValueKey('type-Bakery')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      expect(
        find.text('Business name must be between 2 and 80 characters.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('business-name')))
            .controller!
            .text,
        'a',
      );
      await tester.enterText(
        find.byKey(const ValueKey('business-name')),
        'Valid Cafe',
      );
      await tester.enterText(
        find.byKey(const ValueKey('business-address')),
        'x' * 201,
      );
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      expect(
        find.text('Business address must be 200 characters or fewer.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('business-address')),
            )
            .controller!
            .text,
        'x' * 201,
      );
    },
  );
  testWidgets(
    'Root setup Back is visible and exits to Login without provisioning',
    (tester) async {
      final provisioner = _Provisioner(
        (_) async => throw StateError('must not create'),
      );
      await tester.pumpWidget(setupApp(provisioner: provisioner));
      final back = find.byKey(const ValueKey('setup-header-back'));
      expect(back, findsOneWidget);
      expect(tester.getSize(back).width, greaterThanOrEqualTo(48));
      expect(tester.widget<IconButton>(back).tooltip, 'Back');
      await tapSetup(tester, back);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(BusinessSetupPage), findsNothing);
      expect(provisioner.requests, isEmpty);
    },
  );
  testWidgets('Step one Back pops existing onboarding route once', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const BusinessSetupPage(),
                ),
              ),
              child: const Text('Previous onboarding'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Previous onboarding'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('setup-header-back')));
    await tester.tap(
      find.byKey(const ValueKey('setup-header-back')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('Previous onboarding'), findsOneWidget);
    expect(find.byType(BusinessSetupPage), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Visible Back returns through steps preserving entered values', (
    tester,
  ) async {
    final provisioner = _Provisioner(
      (_) async => throw StateError('must not create'),
    );
    await tester.pumpWidget(setupApp(provisioner: provisioner));
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tapSetup(tester, find.byKey(const ValueKey('setup-header-back')));
    expect(find.text('Notification Preferences'), findsOneWidget);
    await tapSetup(tester, find.byKey(const ValueKey('setup-header-back')));
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('business-name')))
          .controller!
          .text
          .trim(),
      'Sunrise Cafe',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('business-address')))
          .controller!
          .text,
      '12 Market Street',
    );
    expect(choices(tester, 'type').selected, 'Bakery');
    expect(provisioner.requests, isEmpty);
  });
  testWidgets('Back is disabled during a pending creation', (tester) async {
    final pending = Completer<WorkspaceCreationResult>();
    await tester.pumpWidget(
      setupApp(
        provisioner: _Provisioner((_) => pending.future),
        resolver: _Resolver(() async => _workspace),
      ),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tester.tap(find.byKey(const ValueKey('setup-dashboard')));
    await tester.pump();
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('setup-header-back')))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(BusinessSetupPage), findsOneWidget);
    pending.complete(const WorkspaceCreationResult(created: true));
    await tester.pumpAndSettle();
  });

  testWidgets('Successful creation verifies membership before Dashboard', (
    tester,
  ) async {
    final provisioner = _Provisioner(
      (_) async => const WorkspaceCreationResult(created: true),
    );
    final resolver = _Resolver(() async => _workspace);
    await tester.pumpWidget(
      setupApp(provisioner: provisioner, resolver: resolver),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));

    expect(provisioner.requests, hasLength(1));
    final request = provisioner.requests.single;
    expect(request.businessName, 'Sunrise Cafe');
    expect(request.businessType, 'Bakery');
    expect(request.address, '12 Market Street');
    expect(request.inventoryUnit, 'kg');
    expect(resolver.calls, greaterThanOrEqualTo(1));
    expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
    expect(find.byType(WorkspaceSessionBoundary), findsOneWidget);
  });

  testWidgets('Duplicate submit taps create only one callable request', (
    tester,
  ) async {
    final completion = Completer<WorkspaceCreationResult>();
    final provisioner = _Provisioner((_) => completion.future);
    final resolver = _Resolver(() async => _workspace);
    await tester.pumpWidget(
      setupApp(provisioner: provisioner, resolver: resolver),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));

    final submit = find.byKey(const ValueKey('setup-dashboard'));
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(provisioner.requests, hasLength(1));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    completion.complete(const WorkspaceCreationResult(created: true));
    await tester.pumpAndSettle();
    expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
    expect(find.byType(WorkspaceSessionBoundary), findsOneWidget);
  });

  for (final entry in {
    WorkspaceProvisioningFailure.emailUnverified: 'Verify your email',
    WorkspaceProvisioningFailure.existingMembership:
        'existing workspace membership',
  }.entries) {
    testWidgets('setup feedback distinguishes ${entry.key}', (tester) async {
      await tester.pumpWidget(
        setupApp(
          provisioner: _Provisioner(
            (_) async => throw WorkspaceProvisioningException(entry.key),
          ),
          resolver: _Resolver(() async => _workspace),
        ),
      );
      await enterBusiness(tester);
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
      expect(find.textContaining(entry.value), findsOneWidget);
      expect(find.textContaining('Verified Dashboard'), findsNothing);
    });
  }
  testWidgets('existing membership rechecks without another create', (
    tester,
  ) async {
    final provisioner = _Provisioner((_) async {
      throw const WorkspaceHttpsProvisioningException(
        WorkspaceProvisioningFailure.existingMembership,
        'already-exists',
        outcomeUncertain: false,
      );
    });
    final resolver = _Resolver(() async => _workspace);
    await tester.pumpWidget(
      setupApp(provisioner: provisioner, resolver: resolver),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tapSetup(tester, find.text('Create Workspace'));
    expect(resolver.calls, 0);
    await tapSetup(tester, find.text('Recheck Workspace'));
    expect(provisioner.requests, hasLength(1));
    expect(resolver.calls, greaterThan(0));
    expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
  });
  testWidgets('newly provisioned home is removed on authority revocation', (
    tester,
  ) async {
    final authority = StreamController<bool>.broadcast();
    await tester.pumpWidget(
      MaterialApp(
        home: BusinessSetupPage(
          verification: VerifiedOwnerFake(),
          provisioner: _Provisioner(
            (_) async => const WorkspaceCreationResult(created: true),
          ),
          resolver: _Resolver(() async => _workspace),
          sessionIdentities: Stream.value(_workspace.uid),
          sessionAuthority: authority.stream,
          homeBuilder: (_, session) =>
              const Scaffold(body: Text('Protected created home')),
        ),
      ),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tester.tap(find.byKey(const ValueKey('setup-dashboard')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Protected created home'), findsNothing);
    authority.add(true);
    await tester.pumpAndSettle();
    expect(find.text('Protected created home'), findsOneWidget);
    authority.add(false);
    await tester.pumpAndSettle();
    expect(find.text('Protected created home'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await authority.close();
  });

  testWidgets(
    'definite preflight failure permits explicit retry without recheck-only trap',
    (tester) async {
      final provisioner = _Provisioner(
        (_) async => throw const WorkspaceProvisioningException(
          WorkspaceProvisioningFailure.unavailable,
          outcomeUncertain: false,
        ),
      );
      final resolver = _Resolver(() async => _workspace);
      await tester.pumpWidget(
        setupApp(provisioner: provisioner, resolver: resolver),
      );
      await enterBusiness(tester);
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
      expect(find.textContaining('creation was not started'), findsOneWidget);
      expect(find.text('Recheck Workspace'), findsNothing);
      expect(resolver.calls, 0);
      await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
      expect(provisioner.requests, hasLength(2));
      expect(resolver.calls, 0);
    },
  );

  testWidgets(
    'lost create response recovers through canonical resolution without another creation',
    (tester) async {
      final provisioner = _Provisioner(
        (_) async => throw const WorkspaceProvisioningException(
          WorkspaceProvisioningFailure.timedOut,
        ),
      );
      final resolver = _Resolver(() async => _workspace);
      await tester.pumpWidget(
        setupApp(provisioner: provisioner, resolver: resolver),
      );
      await enterBusiness(tester);
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
      expect(find.text('Recheck Workspace'), findsOneWidget);
      expect(provisioner.requests, hasLength(1));
      await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
      expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
      expect(provisioner.requests, hasLength(1));
      // Setup resolves first; the session boundary revalidates authority on entry.
      expect(resolver.calls, 2);
    },
  );
  for (final failure in [
    WorkspaceProvisioningFailure.unavailable,
    WorkspaceProvisioningFailure.timedOut,
    WorkspaceProvisioningFailure.internal,
  ]) {
    testWidgets(
      'uncertain $failure permits resolution only, never reprovisions',
      (tester) async {
        final provisioner = _Provisioner(
          (_) async => throw WorkspaceProvisioningException(failure),
        );
        final resolver = _Resolver(
          () async => throw const WorkspaceResolutionException(
            WorkspaceFailure.missingMembership,
          ),
        );
        await tester.pumpWidget(
          setupApp(provisioner: provisioner, resolver: resolver),
        );
        await enterBusiness(tester);
        await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
        await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
        expect(find.text('Recheck Workspace'), findsOneWidget);
        expect(provisioner.requests, hasLength(1));
        await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
        await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
        expect(provisioner.requests, hasLength(1));
        expect(resolver.calls, 2);
        expect(find.textContaining('outcome is still unknown'), findsOneWidget);
        expect(find.textContaining('Verified Dashboard'), findsNothing);
      },
    );
  }
  for (final entry in {
    WorkspaceProvisioningFailure.callableNotFound:
        'creation service was not found',
    WorkspaceProvisioningFailure.permissionDenied: 'creation was denied',
    WorkspaceProvisioningFailure.unauthenticated: 'Please sign in again',
  }.entries) {
    testWidgets('classified feedback ${entry.key}', (tester) async {
      await tester.pumpWidget(
        setupApp(
          provisioner: _Provisioner(
            (_) async => throw WorkspaceProvisioningException(entry.key),
          ),
          resolver: _Resolver(() async => _workspace),
        ),
      );
      await enterBusiness(tester);
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
      expect(find.textContaining(entry.value), findsOneWidget);
    });
  }
  testWidgets('a server validation field gives actionable setup feedback', (
    tester,
  ) async {
    final resolver = _Resolver(() async => _workspace);
    await tester.pumpWidget(
      setupApp(
        provisioner: _Provisioner(
          (_) async => throw const WorkspaceHttpsProvisioningException(
            WorkspaceProvisioningFailure.invalidInput,
            'invalid-argument',
            outcomeUncertain: false,
            validationField: 'businessType',
          ),
        ),
        resolver: resolver,
      ),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
    expect(find.text('Select a supported Workspace category.'), findsOneWidget);
    expect(resolver.calls, 0);
  });
  testWidgets('Callable error stays fail-closed and allows retry', (
    tester,
  ) async {
    final provisioner = _Provisioner(
      (_) async => throw const WorkspaceProvisioningException(
        WorkspaceProvisioningFailure.unavailable,
      ),
    );
    final resolver = _Resolver(() async => _workspace);
    await tester.pumpWidget(
      setupApp(provisioner: provisioner, resolver: resolver),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));

    expect(find.textContaining('Verified Dashboard'), findsNothing);
    expect(
      find.byKey(const ValueKey('setup-submission-error')),
      findsOneWidget,
    );
    expect(provisioner.requests, hasLength(1));
    expect(resolver.calls, 0);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('setup-dashboard')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('Verification retry never creates a second workspace', (
    tester,
  ) async {
    final provisioner = _Provisioner(
      (_) async => const WorkspaceCreationResult(created: true),
    );
    var failVerification = true;
    final resolver = _Resolver(() async {
      if (failVerification) {
        throw const WorkspaceResolutionException(WorkspaceFailure.unavailable);
      }
      return _workspace;
    });
    await tester.pumpWidget(
      setupApp(provisioner: provisioner, resolver: resolver),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));

    expect(find.text('Recheck Workspace'), findsOneWidget);
    expect(find.textContaining('Verified Dashboard'), findsNothing);
    expect(provisioner.requests, hasLength(1));

    failVerification = false;
    await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
    expect(provisioner.requests, hasLength(1));
    expect(resolver.calls, greaterThanOrEqualTo(2));
    expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
    expect(find.byType(WorkspaceSessionBoundary), findsOneWidget);
  });

  testWidgets('Disabled reminders are accurately reported in the summary', (
    tester,
  ) async {
    await tester.pumpWidget(setupApp());
    await enterBusiness(tester, address: false);
    await tapSetup(tester, find.byKey(const ValueKey('expiry-reminders')));
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('summary-Expiry Reminders')))
          .data,
      'Disabled',
    );
    expect(find.byKey(const ValueKey('summary-Reminder Timing')), findsNothing);
    expect(find.text('Reminder Timing'), findsNothing);
    expect(
      find.byKey(const ValueKey('summary-Business Address')),
      findsNothing,
    );
  });

  testWidgets(
    'Leaving the preview does not persist or reuse a business draft',
    (tester) async {
      await tester.pumpWidget(setupApp());
      await enterBusiness(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(setupApp());
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('business-name')))
            .controller!
            .text,
        isEmpty,
      );
      expect(choices(tester, 'type').selected, isNull);
    },
  );
  testWidgets('Step 1 validates name and type, while address stays optional', (
    tester,
  ) async {
    await tester.pumpWidget(setupApp());
    expect(find.text('BUSINESS SETUP'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    final action = find.byKey(const ValueKey('setup-next'));
    expect(action.hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(action).dy,
      lessThanOrEqualTo(
        tester.view.physicalSize.height / tester.view.devicePixelRatio,
      ),
    );
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    expect(
      find.text('Business name must be between 2 and 80 characters.'),
      findsOneWidget,
    );
    expect(find.text('Please select a business category.'), findsOneWidget);
    await enterBusiness(tester, address: false);
    expect(find.text('Notification Preferences'), findsOneWidget);
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets(
      'Guided header and adaptive footer across steps ${theme.brightness}',
      (tester) async {
        tester.view.physicalSize = const Size(393, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(setupApp(theme: theme));
        final next = find.byKey(const ValueKey('setup-next'));
        expect(tester.getBottomLeft(next).dy, inInclusiveRange(940, 1000));
        await enterBusiness(tester);
        expect(find.text('BUSINESS SETUP'), findsOneWidget);
        expect(find.text('Step 2 of 3'), findsOneWidget);
        expect(Theme.of(tester.element(next)).brightness, theme.brightness);
        expect(tester.getBottomLeft(next).dy, inInclusiveRange(940, 1000));
        await tapSetup(tester, next);
        expect(find.text('Step 3 of 3'), findsOneWidget);
        final submit = find.byKey(const ValueKey('setup-dashboard'));
        expect(Theme.of(tester.element(submit)).brightness, theme.brightness);
        expect(tester.getBottomLeft(submit).dy, inInclusiveRange(940, 1000));
        expect(
          find.byKey(const ValueKey('setup-edit-business')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('setup-edit-preferences')),
          findsOneWidget,
        );
        expect(find.text('12 Market Street'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Review wraps a long optional address and keeps edits available',
    (tester) async {
      tester.view.physicalSize = const Size(351, 806);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final provisioner = _Provisioner(
        (_) async => throw StateError('must not create'),
      );
      await tester.pumpWidget(setupApp(provisioner: provisioner));
      await tester.enterText(
        find.byKey(const ValueKey('business-name')),
        'Sunrise Bakery',
      );
      const address =
          '12, Jalan Kebun Sultan, 15300 Kota Bharu, Kelantan, Malaysia';
      await tester.enterText(
        find.byKey(const ValueKey('business-address')),
        address,
      );
      await tapSetup(tester, find.byKey(const ValueKey('type-Bakery')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      final value = find.byKey(const ValueKey('summary-Business Address'));
      expect(tester.widget<Text>(value).data, address);
      expect(tester.getSize(value).width, lessThanOrEqualTo(351));
      await tapSetup(tester, find.byKey(const ValueKey('setup-edit-business')));
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('business-address')),
            )
            .controller!
            .text,
        address,
      );
      expect(provisioner.requests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('New setup excludes the legacy Other category', (tester) async {
    await tester.pumpWidget(setupApp());

    expect(choices(tester, 'type').options, hasLength(8));

    final categories = choices(tester, 'type');

    for (final category in categories.options) {
      expect(categories.icons[category], isNotNull);
      expect(find.byKey(ValueKey('type-$category')), findsOneWidget);
    }
    expect(choices(tester, 'type').options, isNot(contains('Other')));
    expect(find.byKey(const ValueKey('type-Other')), findsNothing);
    expect(find.text('Other F&B Business'), findsNothing);
  });

  testWidgets('Guided Step 1 keeps dark contrast and reduced motion', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(setupApp(theme: AppTheme.dark));
    final category = find.byKey(const ValueKey('type-Bakery'));
    await tapSetup(tester, category);
    expect(choices(tester, 'type').selected, 'Bakery');
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(Theme.of(tester.element(category)).brightness, Brightness.dark);
    final container = find
        .ancestor(of: category, matching: find.byType(AnimatedContainer))
        .first;
    expect(tester.widget<AnimatedContainer>(container).duration, Duration.zero);
  });

  if (const bool.fromEnvironment('CAPTURE_GUIDED_SETUP')) {
    testWidgets('Capture guided Step 1 in both themes', (tester) async {
      tester.view.physicalSize = const Size(430, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const sdk = String.fromEnvironment('FLUTTER_SDK');
      await tester.runAsync(() async {
        for (final entry in {
          'Roboto': '${Platform.environment['WINDIR']}/Fonts/segoeui.ttf',
          'MaterialIcons':
              '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        }.entries) {
          final loader = FontLoader(entry.key)
            ..addFont(
              File(entry.value).readAsBytes().then(ByteData.sublistView),
            );
          await loader.load();
        }
      });
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: setupApp(theme: theme),
          ),
        );
        final name = find.byKey(const ValueKey('business-name'));
        await tester.runAsync(() async {
          await precacheImage(
            AssetImage(
              'assets/images/brand/wordmark-${theme.brightness.name}.png',
            ),
            tester.element(name),
          );
        });
        await tapSetup(tester, find.byKey(const ValueKey('type-Bakery')));
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await render.toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final folder = Directory('.dart_tool/guided-business-setup');
          await folder.create(recursive: true);
          await File(
            '${folder.path}/step1-${theme.brightness.name}.png',
          ).writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }

  test('Legacy Other workspace category remains compatible', () {
    const workspace = CafeWorkspace(
      cafeId: 'legacy-cafe',
      uid: 'legacy-owner',
      ownerUid: 'legacy-owner',
      role: CafeRole.owner,
      businessType: 'Other',
    );

    expect(workspace.businessType, 'Other');
    expect(CafeWorkspace.canonicalBusinessType('Other'), 'Other');
    expect(
      CafeWorkspace.categoryLabelFor(workspace.businessType),
      'Other F&B Business',
    );
    expect(
      WorkspaceCreationRequest.businessTypeLabels['Other'],
      'Other F&B Business',
    );
  });

  const businessTypes = {
    'Restaurant': 'Restaurant',
    'Caf\u00e9': 'Caf\u00e9',
    'Bakery': 'Bakery',
    'Beverage Shop': 'Beverage Shop',
    'Catering': 'Catering',
    'Food Stall / Kiosk': 'Food Stall / Kiosk',
    'Food Truck': 'Food Truck',
    'Cloud Kitchen': 'Cloud Kitchen',
  };
  for (final type in businessTypes.entries) {
    testWidgets('Business Setup submits ${type.value} as ${type.key}', (
      tester,
    ) async {
      final provisioner = _Provisioner(
        (_) async => const WorkspaceCreationResult(created: true),
      );
      await tester.pumpWidget(
        setupApp(
          provisioner: provisioner,
          resolver: _Resolver(() async => _workspace),
        ),
      );
      expect(
        choices(tester, 'type').options,
        orderedEquals(businessTypes.keys),
      );
      expect(find.text(type.value), findsOneWidget);
      await enterBusiness(tester, businessType: type.key);
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      expect(find.text(type.value), findsOneWidget);
      await tapSetup(tester, find.byKey(const ValueKey('setup-dashboard')));
      expect(
        provisioner.requests.single.toCallableData()['businessType'],
        type.key,
      );
      expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
    });
  }

  testWidgets('HTTP 429 preserves Food Truck and allows a deliberate retry', (
    tester,
  ) async {
    var busy = true;
    final provisioner = _Provisioner((_) async {
      if (busy) {
        throw const WorkspaceHttpsProvisioningException(
          WorkspaceProvisioningFailure.unavailable,
          'resource-exhausted',
          outcomeUncertain: false,
        );
      }
      return const WorkspaceCreationResult(created: true);
    });
    final resolver = _Resolver(() async => _workspace);
    await tester.pumpWidget(
      setupApp(provisioner: provisioner, resolver: resolver),
    );
    await enterBusiness(tester, businessType: 'Food Truck');
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    final submit = find.byKey(const ValueKey('setup-dashboard'));
    await tapSetup(tester, submit);
    expect(find.textContaining('Workspace setup is busy'), findsOneWidget);
    expect(provisioner.requests, hasLength(1));
    expect(resolver.calls, 0);
    busy = false;
    await tapSetup(tester, submit);
    expect(provisioner.requests.map((request) => request.businessType), [
      'Food Truck',
      'Food Truck',
    ]);
    expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
  });

  testWidgets('HTTP 429 with prior uncertainty only rechecks access', (
    tester,
  ) async {
    final provisioner = _Provisioner((_) async {
      throw const WorkspaceHttpsProvisioningException(
        WorkspaceProvisioningFailure.unavailable,
        'resource-exhausted',
        outcomeUncertain: true,
      );
    });
    final resolver = _Resolver(() async => _workspace);
    await tester.pumpWidget(
      setupApp(provisioner: provisioner, resolver: resolver),
    );
    await enterBusiness(tester);
    await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
    final submit = find.byKey(const ValueKey('setup-dashboard'));
    await tapSetup(tester, submit);
    expect(
      find.textContaining('creation outcome is still unknown'),
      findsOneWidget,
    );
    expect(resolver.calls, 0);
    await tapSetup(tester, submit);
    expect(provisioner.requests, hasLength(1));
    expect(resolver.calls, greaterThanOrEqualTo(1));
    expect(find.text('Verified Dashboard cafe-a'), findsOneWidget);
  });

  testWidgets(
    'Defaults, disabled timing and back navigation preserve entered state',
    (tester) async {
      await tester.pumpWidget(setupApp());
      await enterBusiness(tester);
      final preferences = find.byType(InventoryPreferencesStep);

      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.unit,
        'kg',
      );
      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.reminderDays,
        3,
      );

      expect(find.text('Default Inventory Unit'), findsNothing);
      expect(find.byKey(const ValueKey('unit-kg')), findsNothing);
      expect(find.byKey(const ValueKey('unit-L')), findsNothing);

      for (final days in [1, 3, 7]) {
        expect(find.byKey(ValueKey('timing-$days')), findsOneWidget);
      }
      expect(
        tester
            .widget<Switch>(find.byKey(const ValueKey('low-stock-alerts')))
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<Switch>(find.byKey(const ValueKey('expiry-reminders')))
            .value,
        isTrue,
      );
      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.unit,
        'kg',
      );
      await tapSetup(tester, find.byKey(const ValueKey('timing-7')));
      await tapSetup(tester, find.byKey(const ValueKey('low-stock-alerts')));
      await tapSetup(tester, find.byKey(const ValueKey('expiry-reminders')));
      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.reminderDays,
        7,
      );
      expect(find.text('Remind me'), findsNothing);

      for (final days in [1, 3, 7]) {
        expect(find.byKey(ValueKey('timing-$days')), findsNothing);
      }
      await tapSetup(tester, find.byKey(const ValueKey('setup-back')));
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('business-name')))
            .controller!
            .text,
        '  Sunrise Cafe  ',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('business-address')),
            )
            .controller!
            .text,
        '12 Market Street',
      );
      expect(choices(tester, 'type').selected, 'Bakery');
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.unit,
        'kg',
      );
      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.reminderDays,
        7,
      );
      expect(
        tester
            .widget<Switch>(find.byKey(const ValueKey('low-stock-alerts')))
            .value,
        isFalse,
      );
      expect(
        tester
            .widget<Switch>(find.byKey(const ValueKey('expiry-reminders')))
            .value,
        isFalse,
      );
      expect(find.byKey(const ValueKey('timing-7')), findsNothing);

      await tapSetup(tester, find.byKey(const ValueKey('expiry-reminders')));

      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.reminderDays,
        7,
      );
      expect(find.text('Remind me'), findsOneWidget);
      expect(find.byKey(const ValueKey('timing-7')), findsOneWidget);

      expect(
        tester.widget<InkWell>(find.byKey(const ValueKey('timing-7'))).onTap,
        isNotNull,
      );

      await tapSetup(tester, find.byKey(const ValueKey('timing-1')));
      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.reminderDays,
        1,
      );

      await tapSetup(tester, find.byKey(const ValueKey('timing-7')));
      expect(
        tester.widget<InventoryPreferencesStep>(preferences).draft.reminderDays,
        7,
      );
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      expect(find.text('Review Your Setup'), findsOneWidget);
      expect(
        tester.getBottomRight(find.byKey(const ValueKey('setup-dashboard'))).dy,
        lessThanOrEqualTo(
          tester.view.physicalSize.height / tester.view.devicePixelRatio,
        ),
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('summary-Business Name')))
            .data,
        'Sunrise Cafe',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('summary-Workspace')))
            .data,
        'Bakery',
      );
      expect(
        find.byKey(const ValueKey('summary-Default Inventory Unit')),
        findsNothing,
      );
      expect(find.text('Default Inventory Unit'), findsNothing);
      expect(find.text('Business Details'), findsOneWidget);
      expect(find.text('Notification Preferences'), findsOneWidget);
      expect(find.text('What You Can Do With Velora'), findsNothing);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('summary-Low Stock Alerts')),
            )
            .data,
        'Disabled',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('summary-Reminder Timing')))
            .data,
        '7 days before',
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('setup-dashboard')))
            .onPressed,
        isNotNull,
      );
      await tapSetup(
        tester,
        find.byKey(const ValueKey('setup-edit-preferences')),
      );
      expect(find.text('Notification Preferences'), findsOneWidget);
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-edit-business')));
      expect(find.text('Set up your business'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('business-name')),
        'Updated Cafe',
      );
      await tapSetup(tester, find.byKey(const ValueKey('type-Bakery')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('summary-Business Name')))
            .data,
        'Updated Cafe',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('summary-Workspace')))
            .data,
        'Bakery',
      );
    },
  );

  testWidgets('System Back returns to previous step and retains form values', (
    tester,
  ) async {
    await tester.pumpWidget(setupApp());
    await enterBusiness(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Set up your business'), findsOneWidget);
    expect(choices(tester, 'type').selected, 'Bakery');
  });

  for (final route in [
    '/home',
    '/business-setup',
    '/add-item',
    '/alerts',
    '/discover',
  ]) {
    testWidgets('REAL named route $route requires the workspace flow', (
      tester,
    ) async {
      await tester.pumpWidget(const VeloraApp());
      tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('Open this feature from your verified workspace.'),
        findsOneWidget,
      );
      expect(find.byType(BusinessSetupPage), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  for (final width in [320.0, 393.0, 768.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('All steps fit $width with text scale $scale and keyboard', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, width == 320 ? 568 : 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(setupApp(scale: scale, keyboard: 220));
        await enterBusiness(
          tester,
          address: false,
          businessType: 'Food Stall / Kiosk',
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Notification Preferences'), findsOneWidget);
        await tapSetup(tester, find.byKey(const ValueKey('setup-next')));
        expect(find.text('Review Your Setup'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const ValueKey('setup-dashboard')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byKey(const ValueKey('setup-dashboard'))).height,
          greaterThanOrEqualTo(48),
        );
      });
    }
  }
}
