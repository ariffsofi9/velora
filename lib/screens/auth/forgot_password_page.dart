import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/brand_intro.dart';
import '../../core/layout/app_responsive.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/localization/app_language.dart';

import '../../services/auth_service.dart';
import '../../services/android_pilot_policy.dart';
import 'login_page.dart';
import 'workspace_gate.dart';

class ForgotPasswordPage extends StatefulWidget {
  static const confirmationMessage =
      'If an account exists for this email, a password reset link will be sent.';
  final String initialEmail;
  final AuthService? authService;

  const ForgotPasswordPage({
    super.key,
    this.initialEmail = '',
    this.authService,
  });

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static const _unavailable =
      'Password reset is unavailable in the restricted Android pilot.';
  AndroidPilotAuthDependencies? get _pilot =>
      AndroidPilotAuthScope.read(context);
  bool get _allowed =>
      _pilot?.allows(AndroidPilotCapability.passwordResetEmail) ?? true;
  AndroidPilotAuthDependencies? _boundPilot;
  int _revision = 0;
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email;
  bool _loading = false;
  bool _sent = false;
  bool _feedbackError = false;
  String? _feedback;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail.trim());
  }

  void _invalidateRequest() {
    _revision++;
    _loading = false;
    _sent = false;
    _feedback = null;
    _cooldown = 0;
    _timer?.cancel();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.dependOnInheritedWidgetOfExactType<AndroidPilotAuthScope>();
    if (!identical(_boundPilot, _pilot)) {
      _boundPilot = _pilot;
      _invalidateRequest();
    }
  }

  @override
  void didUpdateWidget(covariant ForgotPasswordPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.authService, widget.authService)) {
      _invalidateRequest();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    super.dispose();
  }

  void _showFeedback(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _feedback = message;
      _feedbackError = error;
    });
  }

  Future<void> _send() async {
    if (!mounted) return;
    // Check the inherited policy before selecting even an injected service.
    if (!_allowed) {
      _showFeedback(_unavailable);
      return;
    }
    if (_loading || _cooldown > 0 || !_form.currentState!.validate()) return;
    final revision = ++_revision;
    final pilot = _pilot;
    final injected = widget.authService;
    final auth = pilot?.auth;
    final uid = auth?.currentUser?.uid;
    var sawIdentity = false;
    var sessionChanged = false;
    final subscription = auth?.authStateChanges().listen(
      (user) {
        if (sawIdentity || user?.uid != uid) sessionChanged = true;
        sawIdentity = true;
      },
      onError: (Object _) => sessionChanged = true,
      onDone: () => sessionChanged = true,
    );
    bool current() =>
        mounted &&
        revision == _revision &&
        identical(pilot, _pilot) &&
        identical(injected, widget.authService) &&
        _allowed &&
        !sessionChanged &&
        auth?.currentUser?.uid == uid;
    final address = _email.text.trim();
    setState(() {
      _loading = true;
      _feedback = null;
    });
    try {
      await (pilot?.authService ?? injected ?? AuthService())
          .sendPasswordResetEmail(email: address);
      if (!current()) return;
      setState(() {
        _cooldown = 60;
        _sent = true;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() => _cooldown = (60 - timer.tick).clamp(0, 60));
        if (_cooldown == 0) timer.cancel();
      });
      _showFeedback(ForgotPasswordPage.confirmationMessage);
    } on FirebaseAuthException catch (error) {
      if (!current()) return;
      _showFeedback(switch (error.code) {
        'invalid-email' => 'Please enter a valid email address.',
        'network-request-failed' =>
          'Check your internet connection and try again.',
        'too-many-requests' =>
          'Too many requests. Please wait a while before trying again.',
        _ =>
          'Unable to request a reset link right now. Please try again later.',
      }, error: true);
    } catch (_) {
      if (!current()) return;
      _showFeedback(
        'Unable to request a reset link right now. Please try again later.',
        error: true,
      );
    } finally {
      unawaited(subscription?.cancel());
      if (mounted && revision == _revision) {
        setState(() => _loading = false);
      }
    }
  }

  void _backToLogin() {
    if (_loading) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => LoginPage(authService: widget.authService),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: authLightTheme,
    child: Builder(builder: _buildLight),
  );

  Widget _buildLight(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final countdown =
        '${(_cooldown ~/ 60).toString().padLeft(2, '0')}:'
        '${(_cooldown % 60).toString().padLeft(2, '0')}';

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        leading: IconButton(
          tooltip: AppLanguage.label(
            context,
            'Back to Login',
            'Kembali ke Log Masuk',
          ),
          onPressed: _loading ? null : _backToLogin,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final ultraCompact = AppResponsive.ultraCompact(
              availableWidth: width,
              availableHeight: height,
            );
            final compact = height < 650;
            final keyboard = AppResponsive.keyboardVisible(context);
            final tight = compact || keyboard;
            final recoveryGap = tight
                ? 12.0
                : (height * 0.025).clamp(16.0, 24.0).toDouble();

            final horizontal = AppResponsive.horizontalPadding(width);
            final top = tight ? 8.0 : 24.0;
            final bottom = tight ? 8.0 : 16.0;
            final minimumHeight = (height - top - bottom)
                .clamp(0.0, double.infinity)
                .toDouble();

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(horizontal, top, horizontal, bottom),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 400,
                    minHeight: minimumHeight,
                  ),
                  child: IntrinsicHeight(
                    child: Form(
                      key: _form,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: VeloraBrandSymbol(
                              size: ultraCompact ? 32 : (tight ? 48 : 64),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Center(
                            child: VeloraWordmark(
                              height: ultraCompact ? 18 : 22,
                            ),
                          ),
                          SizedBox(height: tight ? 20 : 32),

                          Semantics(
                            header: true,
                            child: Text(
                              _sent
                                  ? AppLanguage.label(
                                      context,
                                      'Check your email',
                                      'Semak e-mel anda',
                                    )
                                  : AppLanguage.label(
                                      context,
                                      'Forgot password?',
                                      'Lupa kata laluan?',
                                    ),
                              style: text.headlineSmall?.copyWith(
                                fontSize: ultraCompact ? 20 : 22,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          if (!_sent)
                            Text(
                              AppLanguage.label(
                                context,
                                'Enter your registered email address. '
                                    "We'll send you a password reset link.",
                                'Masukkan alamat e-mel berdaftar anda. '
                                    'Kami akan menghantar pautan tetapan semula kata laluan.',
                              ),
                              style: text.bodyMedium?.copyWith(
                                fontSize: 14,
                                color: colors.onSurfaceVariant,
                              ),
                            ),

                          if (!_allowed || _feedback != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  !_allowed
                                      ? _unavailable
                                      : _feedback ==
                                            ForgotPasswordPage
                                                .confirmationMessage
                                      ? AppLanguage.label(
                                          context,
                                          ForgotPasswordPage
                                              .confirmationMessage,
                                          'Jika akaun wujud untuk e-mel ini, pautan tetapan semula kata laluan akan dihantar.',
                                        )
                                      : _feedback!,
                                  style: text.bodyMedium?.copyWith(
                                    fontSize: 14,
                                    color: _feedbackError
                                        ? colors.error
                                        : colors.onSurface,
                                  ),
                                ),
                              ),
                            ),

                          if (_sent) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Check your inbox and spam folder.',
                              style: text.bodySmall?.copyWith(
                                fontSize: 13,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],

                          SizedBox(height: tight ? 16 : 24),

                          Visibility(
                            visible: !_sent,
                            maintainState: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ExcludeSemantics(
                                  child: Text(
                                    'Email address',
                                    style: text.bodyMedium?.copyWith(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                TextFormField(
                                  controller: _email,
                                  enabled: !_loading && _allowed,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.email],
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  validator: (value) =>
                                      AuthService.isValidResetEmail(value ?? '')
                                      ? null
                                      : 'Please enter a valid email address.',
                                  onFieldSubmitted: (_) => _send(),
                                  onChanged: (_) {
                                    if (_feedback != null) {
                                      setState(() => _feedback = null);
                                    }
                                  },
                                  style: const TextStyle(fontSize: 14),
                                  decoration: const InputDecoration(
                                    labelText: 'Email address',
                                    floatingLabelBehavior:
                                        FloatingLabelBehavior.always,
                                    floatingLabelStyle: TextStyle(
                                      fontSize: 0,
                                      height: 0,
                                    ),
                                    hintText: 'Enter your email',
                                    hintStyle: TextStyle(fontSize: 14),
                                    prefixIcon: Icon(
                                      Icons.mail_outline,
                                      size: 20,
                                      color: Color(0xFF734627),
                                    ),
                                    constraints: BoxConstraints(minHeight: 48),
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(height: tight ? 8 : 16),

                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              textStyle: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            onPressed: !_allowed || _loading || _cooldown > 0
                                ? null
                                : _send,
                            child: Text(
                              _loading
                                  ? 'Sending Reset Link'
                                  : _cooldown > 0
                                  ? 'Send again in $countdown'
                                  : _sent
                                  ? 'Resend Link'
                                  : 'Send Reset Link',
                              textAlign: TextAlign.center,
                            ),
                          ),

                          if (_sent)
                            TextButton(
                              onPressed: _loading || !_allowed
                                  ? null
                                  : () {
                                      setState(() {
                                        _sent = false;
                                        _feedback = null;
                                        _feedbackError = false;
                                      });
                                    },
                              child: const Text('Use another email'),
                            ),

                          if (!_sent) ...[
                            SizedBox(height: tight ? 8 : 16),
                            const Divider(height: 8),
                            SizedBox(height: tight ? 6 : 8),
                            Text(
                              'Having trouble?',
                              style: text.bodyMedium?.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: recoveryGap),
                            const _RecoveryInformationRow(
                              icon: Icons.mail_outline,
                              title: 'Check your inbox',
                              description:
                                  'Look in your spam or junk folder too.',
                            ),
                            SizedBox(height: recoveryGap),
                            const _RecoveryInformationRow(
                              icon: Icons.schedule_outlined,
                              title: 'Allow a little time',
                              description:
                                  'Email delivery may take a few minutes.',
                            ),
                            SizedBox(height: recoveryGap),
                            const _RecoveryInformationRow(
                              icon: Icons.lock_outline,
                              title: 'Keep your account secure',
                              description:
                                  'Never share your password reset link.',
                            ),
                          ],

                          SizedBox(height: tight ? 16 : 28),

                          AuthAccountLink(
                            prompt: 'Remember your password?',
                            label: 'Back to Login',
                            onPressed: _loading ? null : _backToLogin,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RecoveryInformationRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _RecoveryInformationRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 20, color: colors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  height: 1.45,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
