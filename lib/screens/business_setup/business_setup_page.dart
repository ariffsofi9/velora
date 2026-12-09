import '../../core/theme/app_theme.dart';
import '../../core/animation/app_step_transition.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../widgets/auth/brand_intro.dart';
import '../../models/cafe_workspace.dart';
import '../../services/firebase_startup_config.dart';
import '../../services/real_inventory_journal.dart'
    if (dart.library.js_interop) '../../services/real_inventory_journal_web.dart';
import '../../services/workspace_creation_recovery.dart';
import '../../services/workspace_provisioning_service.dart';
import '../../services/workspace_https_provisioner.dart';
import '../../services/workspace_resolver.dart';
import '../../services/workspace_session.dart';
import '../home/home_page.dart';
import '../auth/workspace_session_boundary.dart';
import '../auth/login_page.dart';
import 'business_information_step.dart';
import 'business_setup_draft.dart';
import 'business_setup_widgets.dart';
import 'inventory_preferences_step.dart';
import 'setup_complete_step.dart';
import '../../services/owner_email_verification.dart';
import '../auth/owner_email_verification_page.dart';
import '../auth/workspace_gate.dart';
import '../../services/android_pilot_policy.dart';

class BusinessSetupPage extends StatefulWidget {
  final AndroidPilotAuthDependencies? pilot;
  final WorkspaceProvisioner? provisioner;
  final WorkspaceCreationRecovery? creationRecovery;
  final WorkspaceResolver? resolver;
  final OwnerEmailVerification? verification;
  final Stream<String?>? sessionIdentities;
  final Stream<bool>? sessionAuthority;
  final Widget Function(BuildContext context, WorkspaceSession session)?
  homeBuilder;

  const BusinessSetupPage({
    super.key,
    this.pilot,
    this.provisioner,
    this.creationRecovery,
    this.resolver,
    this.verification,
    this.sessionIdentities,
    this.sessionAuthority,
    this.homeBuilder,
  });
  @override
  State<BusinessSetupPage> createState() => _BusinessSetupPageState();
}

class _BusinessSetupPageState extends State<BusinessSetupPage> {
  AndroidPilotAuthDependencies? get _pilot =>
      widget.pilot ?? AndroidPilotAuthScope.read(context);
  bool get _canSetup =>
      _pilot?.allows(AndroidPilotCapability.businessSetup) ?? true;
  final _draft = BusinessSetupDraft();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _progress = GlobalKey();
  final _scroll = ScrollController();
  int _step = 0;
  bool _submitting = false;
  bool _leaving = false;
  bool _creationAccepted = false;
  bool _creationUncertain = false;
  bool _existingMembership = false;
  bool get _recheckOnly =>
      _creationAccepted || _creationUncertain || _existingMembership;
  bool _recoveryInitialized = false;
  bool _recoveryRequired = false;
  bool _recoveryLoaded = false;
  bool get _checkingRecovery => _recoveryRequired && !_recoveryLoaded;
  bool _restoredHold = false;
  bool _recoveryIdentityChanged = false;
  WorkspaceCreationRecovery? _recovery;
  EmailVerificationSession? _recoverySession;
  StreamSubscription<User?>? _recoveryIdentity;
  static const _recoveryUnavailable =
      'Workspace recovery storage is unavailable. Return to sign-in before trying again.';
  String? _submissionError;
  late final OwnerEmailVerification _verification =
      widget.verification ??
      FirebaseOwnerEmailVerification(
        auth: _pilot?.auth,
        pilotPolicy: _pilot?.policy,
      );
  bool _needsVerification = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_recoveryInitialized) return;
    _recoveryInitialized = true;
    final projectId = FirebaseStartupProfile.read(context)?.projectId;
    _recoveryRequired =
        widget.creationRecovery != null ||
        (widget.provisioner == null &&
            projectId == AndroidPilotPolicy.approvedProject);
    if (_recoveryRequired) unawaited(_restoreRecovery(projectId));
  }

  Future<void> _restoreRecovery(String? projectId) async {
    try {
      final injected = widget.creationRecovery;
      if (injected != null) {
        _recovery = injected;
      } else {
        final auth = _pilot?.auth ?? FirebaseAuth.instance;
        final uid = auth.currentUser?.uid;
        if (uid == null || auth.app.options.projectId != projectId) {
          throw StateError('Invalid workspace recovery scope.');
        }
        final session = _recoverySession = EmailVerificationSession(auth, uid);
        _recoveryIdentity = auth
            .authStateChanges()
            .skip(1)
            .listen(
              (_) {
                if (mounted) setState(() => _recoveryIdentityChanged = true);
              },
              onError: (Object _) {
                if (mounted) setState(() => _recoveryIdentityChanged = true);
              },
            );
        await session.ready(FirebaseOwnerEmailVerification.defaultTimeout);
        final engine = workspaceCreationJournalEngine(
          projectId!,
          uid,
          session.requireCurrent,
        );
        if (engine == null) {
          throw StateError('Workspace recovery storage is unavailable.');
        }
        _recovery = WorkspaceCreationRecovery(
          engine: engine,
          projectId: projectId,
          uid: uid,
          requireCurrent: session.requireCurrent,
        );
      }
      final pending = await _recovery!.pending();
      if (!mounted || _recoveryIdentityChanged) return;
      if (pending != null) {
        setState(() {
          _step = 2;
          _restoredHold = true;
          _creationUncertain = true;
        });
      }
    } catch (_) {
      _recovery = null;
      if (!mounted || _recoveryIdentityChanged) return;
      setState(() {
        _step = 2;
        _restoredHold = true;
        _submissionError = _recoveryUnavailable;
      });
    } finally {
      if (mounted) setState(() => _recoveryLoaded = true);
    }
  }

  @override
  void dispose() {
    unawaited(_recoveryIdentity?.cancel());
    unawaited(_recoverySession?.close());
    _name.dispose();
    _address.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _goToStep(int step) {
    if (!mounted || !_canSetup) return;
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _back() {
    if (!mounted || _submitting || _leaving) return;
    FocusScope.of(context).unfocus();
    if (_step > 0 && !_restoredHold && !_recheckOnly) {
      _goToStep(_step - 1);
      return;
    }
    _leaving = true;
    final pilot = _pilot;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      // Setup replaces WorkspaceGate on normal entry. Login is the existing
      // safe entry screen; returning to the gate would redirect back to setup.
      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => LoginPage(pilot: pilot),
          settings: const RouteSettings(name: '/login'),
        ),
        (_) => false,
      );
    }
  }

  void _next() {
    if (!mounted || !_canSetup) return;
    if (_step == 0) {
      if (!_form.currentState!.validate()) return;
      _draft.businessName = _name.text.trim();
      _draft.address = _address.text.trim();
    }
    _goToStep(_step + 1);
  }

  WorkspaceCreationRequest get _request => WorkspaceCreationRequest(
    businessName: _draft.businessName,
    businessType: _draft.businessType!,
    address: _draft.address,
    inventoryUnit: _draft.unit,
    lowStockAlerts: _draft.lowStockAlerts,
    expiryReminders: _draft.expiryReminders,
    reminderDays: _draft.reminderDays,
  );

  Future<void> _submit() async {
    if (!mounted || _submitting || !_canSetup || _checkingRecovery) return;
    final pilot = _pilot;
    bool current() =>
        mounted &&
        identical(pilot, _pilot) &&
        _canSetup &&
        !_recoveryIdentityChanged &&
        (_recoverySession?.isCurrent ?? true);
    setState(() {
      _submitting = true;
      _submissionError = null;
    });
    try {
      final recovery = _recovery;
      if (_recoveryRequired && recovery == null) {
        throw StateError(_recoveryUnavailable);
      }
      var operationId = await recovery?.pending();
      if (!current()) return;
      if (operationId != null) setState(() => _creationUncertain = true);
      if (!_recheckOnly) {
        final request = _request.normalized();
        final provisioner = widget.provisioner;
        // The Worker transport verifies within its Auth episode. Apply the
        // page's verification check to explicitly injected provisioners.
        if (provisioner != null && !await _verification.refreshVerified()) {
          throw const WorkspaceProvisioningException(
            WorkspaceProvisioningFailure.emailUnverified,
          );
        }
        if (!mounted || !current()) return;
        final startupOptions = FirebaseStartupProfile.read(context);
        if (provisioner == null) {
          if (startupOptions == null ||
              startupOptions.projectId != AndroidPilotPolicy.approvedProject) {
            throw const WorkspaceProvisioningException(
              WorkspaceProvisioningFailure.invalidProfile,
              outcomeUncertain: false,
            );
          }
          if (recovery == null) throw StateError(_recoveryUnavailable);
          await WorkspaceHttpsProvisioner.createRealWorkspace(
            selectedProfile: startupOptions,
            auth: pilot?.auth ?? FirebaseAuth.instance,
            request: request,
            recovery: recovery,
          );
        } else if (recovery == null) {
          await provisioner.createWorkspace(request);
        } else {
          await recovery.create(() => provisioner.createWorkspace(request));
        }
        if (!mounted || !current()) return;
        setState(() => _creationAccepted = true);
        operationId = await recovery?.pending();
      }
      final workspace =
          await (widget.resolver ?? WorkspaceResolver(auth: pilot?.auth))
              .resolve();
      if (!current()) return;
      if (operationId != null) {
        if (workspace.uid != recovery!.uid ||
            workspace.ownerUid != workspace.uid ||
            workspace.role != CafeRole.owner) {
          throw const WorkspaceResolutionException(
            WorkspaceFailure.inconsistentMembership,
          );
        }
        await recovery.confirmOwnerAccess(operationId);
      }
      if (!mounted || !current()) return;
      final session = WorkspaceSession.fromVerified(workspace);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => WorkspaceSessionBoundary(
            pilot: pilot,
            session: session,
            identities: widget.sessionIdentities,
            authority: widget.sessionAuthority,
            resolve: widget.resolver?.resolve,
            child:
                widget.homeBuilder?.call(context, session) ??
                HomePage(workspaceSession: session),
          ),
          settings: const RouteSettings(name: '/workspace-home'),
        ),
      );
    } on WorkspaceCreationPending {
      if (!current()) return;
      setState(() => _creationUncertain = true);
    } on WorkspaceProvisioningException catch (error) {
      if (!current()) return;
      setState(() {
        if (error.failure == WorkspaceProvisioningFailure.existingMembership &&
            !error.outcomeUncertain) {
          _existingMembership = true;
        }
        // A lost/invalid response does not establish that the transaction failed.
        _creationUncertain =
            error.outcomeUncertain &&
            (error is WorkspaceHttpsProvisioningException ||
                const {
                  WorkspaceProvisioningFailure.unavailable,
                  WorkspaceProvisioningFailure.timedOut,
                  WorkspaceProvisioningFailure.internal,
                }.contains(error.failure) ||
                (widget.provisioner == null &&
                    error.failure ==
                        WorkspaceProvisioningFailure.unauthenticated));
        _submissionError =
            _creationUncertain && error is WorkspaceHttpsProvisioningException
            ? 'The creation outcome is still unknown. Recheck access or contact support before submitting another creation request.'
            : error is WorkspaceHttpsProvisioningException &&
                  error.code == 'resource-exhausted'
            ? 'Workspace setup is busy. Wait a moment, then try again.'
            : !error.outcomeUncertain &&
                  const {
                    WorkspaceProvisioningFailure.unavailable,
                    WorkspaceProvisioningFailure.timedOut,
                    WorkspaceProvisioningFailure.internal,
                  }.contains(error.failure)
            ? 'Workspace creation was not started. Check your connection and try again.'
            : _existingMembership
            ? 'This account already belongs to a workspace. Recheck workspace access to continue.'
            : (error is WorkspaceHttpsProvisioningException
                      ? error.validationMessage
                      : null) ??
                  _provisioningMessage(error.failure);
        _needsVerification =
            error.failure == WorkspaceProvisioningFailure.emailUnverified;
      });
    } on OwnerVerificationException catch (error) {
      if (!mounted) return;
      setState(
        () => _submissionError =
            error.failure == OwnerVerificationFailure.signedOut ||
                error.failure == OwnerVerificationFailure.changed
            ? 'Your session could not be verified. Please sign in again.'
            : 'Email verification is unavailable. Check your connection and try again.',
      );
    } on WorkspaceResolutionException {
      if (!mounted) return;
      setState(() {
        _submissionError = _creationUncertain
            ? 'The creation outcome is still unknown. Recheck access or contact support before submitting another creation request.'
            : _creationAccepted
            ? 'Workspace creation was accepted, but secure access could not yet be verified. Recheck without creating another workspace.'
            : _existingMembership
            ? 'Workspace access could not be verified. Recheck access or sign in again.'
            : 'Workspace access could not be verified. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submissionError = _recoveryRequired
            ? _recoveryUnavailable
            : 'Secure workspace setup is temporarily unavailable. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openVerification() async {
    if (!mounted || !_canSetup) return;
    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => OwnerEmailVerificationPage(verification: _verification),
      ),
    );
    if (mounted && verified == true) {
      setState(() {
        _needsVerification = false;
        _submissionError = null;
      });
    }
  }

  String _provisioningMessage(
    WorkspaceProvisioningFailure failure,
  ) => switch (failure) {
    WorkspaceProvisioningFailure.callableNotFound =>
      'Workspace creation service was not found. Ask the administrator to verify createWorkspace in asia-southeast1 for velora-73222.',
    WorkspaceProvisioningFailure.permissionDenied =>
      'Workspace creation was denied. Check your account access or contact support.',
    WorkspaceProvisioningFailure.timedOut =>
      'The request timed out; creation may have completed. Recheck Workspace before another creation attempt.',

    WorkspaceProvisioningFailure.invalidProfile =>
      'Workspace setup requires a valid explicitly selected Firebase profile.',
    WorkspaceProvisioningFailure.emailUnverified =>
      'Verify your email, then sign in again before creating a workspace.',
    WorkspaceProvisioningFailure.unauthenticated =>
      'Your session could not be verified. Please sign in again.',
    WorkspaceProvisioningFailure.invalidInput =>
      'Some setup details were not accepted. Review them and try again.',
    WorkspaceProvisioningFailure.existingMembership =>
      'An existing workspace membership could not be safely confirmed. Recheck access or contact support.',
    WorkspaceProvisioningFailure.unavailable =>
      'The workspace service could not be reached. Creation may have completed. Recheck Workspace before another creation attempt.',
    WorkspaceProvisioningFailure.internal =>
      'The workspace service returned an unexpected result. Creation may have completed. Recheck Workspace or contact support.',
  };

  Widget _stepBody() => switch (_step) {
    0 => BusinessInformationStep(
      formKey: _form,
      name: _name,
      address: _address,
      draft: _draft,
      onTypeChanged: (value) => setState(() => _draft.businessType = value),
    ),
    1 => InventoryPreferencesStep(
      draft: _draft,
      onUnitChanged: (value) => setState(() => _draft.unit = value),
      onAlertsChanged: (value) => setState(() => _draft.lowStockAlerts = value),
      onRemindersChanged: (value) =>
          setState(() => _draft.expiryReminders = value),
      onTimingChanged: (value) => setState(() => _draft.reminderDays = value),
    ),
    _ => SetupCompleteStep(
      draft: _draft,
      onEditBusiness: _recheckOnly ? null : () => _goToStep(0),
      onEditPreferences: _recheckOnly ? null : () => _goToStep(1),
    ),
  };

  Widget _setupActionLabel(String label) => Row(
    children: [
      if (!_recheckOnly && !_checkingRecovery) const SizedBox(width: 26),
      Expanded(child: Text(label, textAlign: TextAlign.center)),
      if (!_recheckOnly && !_checkingRecovery) ...[
        const SizedBox(width: 8),
        const Icon(Icons.arrow_forward, size: 18),
      ],
    ],
  );

  Widget _footer() => switch (_step) {
    0 => FilledButton(
      key: const ValueKey('setup-next'),
      onPressed: _next,
      child: Row(
        children: [
          const SizedBox(width: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              setupLabel(context, 'Continue', 'Teruskan'),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward, size: 18),
        ],
      ),
    ),
    1 => Row(
      children: [
        Expanded(
          child: OutlinedButton(
            key: const ValueKey('setup-back'),
            onPressed: () => _goToStep(0),
            child: Text(setupLabel(context, 'Back', 'Kembali')),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            key: const ValueKey('setup-next'),
            onPressed: _next,
            child: Text(setupLabel(context, 'Continue', 'Teruskan')),
          ),
        ),
      ],
    ),
    _ => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: const ValueKey('setup-dashboard'),
          onPressed:
              _submitting ||
                  _checkingRecovery ||
                  _needsVerification ||
                  (_recoveryRequired && _recovery == null)
              ? null
              : _submit,
          child: _submitting
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : _setupActionLabel(
                  _checkingRecovery
                      ? setupLabel(
                          context,
                          'Checking workspace recovery…',
                          'Menyemak pemulihan ruang kerja…',
                        )
                      : _recheckOnly
                      ? setupLabel(
                          context,
                          'Recheck Workspace',
                          'Semak Semula Ruang Kerja',
                        )
                      : setupLabel(
                          context,
                          'Create Workspace',
                          'Cipta Ruang Kerja',
                        ),
                ),
        ),
        if (_submissionError != null) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              _submissionError!,
              key: const ValueKey('setup-submission-error'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w400,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppDarkColors.error
                    : AppColors.danger,
                fontSize: 12,
              ),
            ),
          ),
          if (_needsVerification)
            TextButton(
              onPressed: _submitting ? null : _openVerification,
              child: Text(setupLabel(context, 'Verify email', 'Sahkan e-mel')),
            ),
        ],
      ],
    ),
  };

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).brightness == Brightness.dark
        ? AppTheme.dark
        : AppTheme.light,
    child: Builder(builder: _buildLight),
  );

  Widget _buildLight(BuildContext context) =>
      !_canSetup || _recoveryIdentityChanged
      ? const PilotAccessBlockedPage()
      : PopScope(
          canPop:
              !_submitting &&
              !_leaving &&
              _step == 0 &&
              Navigator.canPop(context),
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _back();
          },
          child: Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, size) {
                  final fixed =
                      size.maxHeight >= 300 && _submissionError == null;
                  final inset = size.maxWidth < 360 ? 20.0 : 24.0;
                  final content = SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    controller: _scroll,
                    padding: EdgeInsets.all(size.maxWidth < 360 ? 20 : 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 480,
                          minHeight:
                              (size.maxHeight - (size.maxWidth < 360 ? 40 : 48))
                                  .clamp(0.0, double.infinity)
                                  .toDouble(),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: IconButton(
                                        key: const ValueKey(
                                          'setup-header-back',
                                        ),
                                        tooltip: 'Back',
                                        icon: const Icon(Icons.arrow_back),
                                        onPressed: _submitting || _leaving
                                            ? null
                                            : _back,
                                      ),
                                    ),
                                    Expanded(
                                      child: const Center(
                                        child: VeloraWordmark(height: 18),
                                      ),
                                    ),
                                    const SizedBox(width: 48),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SetupProgress(
                                  key: _progress,
                                  step: _step,
                                  guided: true,
                                ),
                                const SizedBox(height: 12),
                                if (_restoredHold)
                                  Text(
                                    _creationUncertain
                                        ? 'Recheck whether your Workspace is available before submitting another creation request.'
                                        : 'Workspace setup is unavailable.',
                                  )
                                else
                                  AppStepTransition(
                                    step: _step,
                                    child: _stepBody(),
                                  ),
                              ],
                            ),
                            if (!fixed)
                              Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: _footer(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                  if (!fixed) return content;
                  return Column(
                    children: [
                      Expanded(child: content),
                      Padding(
                        padding: EdgeInsets.fromLTRB(inset, 8, inset, 16),
                        child: Center(
                          heightFactor: 1,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: SizedBox(
                              width: double.infinity,
                              child: _footer(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
}
