import '../../core/layout/app_responsive.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/localization/app_language.dart';

import '../../core/theme/app_tokens.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/brand_intro.dart';

import 'login_page.dart';
import '../../services/auth_service.dart';
import '../../services/workspace_resolver.dart';
import 'workspace_gate.dart'
    show
        AndroidPilotAuthDependencies,
        AndroidPilotAuthScope,
        PilotAccessBlockedPage,
        WorkspaceGate;
import '../../services/android_pilot_policy.dart';

class SignUpPage extends StatefulWidget {
  final AndroidPilotAuthDependencies? pilot;
  final AuthService? authService;
  final WorkspaceResolver? workspaceResolver;
  final bool joiningWithInvitation;
  final String? invitedEmail;
  const SignUpPage({
    super.key,
    this.authService,
    this.pilot,
    this.workspaceResolver,
    this.joiningWithInvitation = false,
    this.invitedEmail,
  });

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  AndroidPilotAuthDependencies? get _pilot =>
      widget.pilot ?? AndroidPilotAuthScope.read(context);
  bool get _canRegister =>
      _pilot?.allows(AndroidPilotCapability.registration) ?? true;
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final invitationController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool hidePassword = true;
  bool hideConfirmPassword = true;
  bool agreeTerms = true;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    emailController.text = widget.invitedEmail ?? '';
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    invitationController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> createAccount() async {
    if (isLoading || !_canRegister) return;
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();
    final joining = widget.joiningWithInvitation;
    final code = joining ? invitationController.text.trim() : null;

    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty ||
        (code != null && code.isEmpty)) {
      showMessage('Please complete all fields.', true);
      return;
    }

    if (!email.contains('@')) {
      showMessage('Please enter a valid email address.', true);
      return;
    }

    if (password.length < 6) {
      showMessage('Password must be at least 6 characters.', true);
      return;
    }

    if (password != confirmPassword) {
      showMessage('Password and confirm password do not match.', true);
      return;
    }

    if (!agreeTerms) {
      showMessage('Please agree to the Terms & Conditions.', true);
      return;
    }

    if (name.length > 80) {
      showMessage('Full name must be 80 characters or fewer.', true);
      return;
    }

    setState(() => isLoading = true);

    final pilot = _pilot;
    try {
      final authService =
          pilot?.authService ?? widget.authService ?? AuthService();
      if (joining) {
        await authService.register(
          name: name,
          email: email,
          password: password,
        );
      } else {
        await authService.registerOwner(
          name: name,
          email: email,
          password: password,
        );
      }
      if (!mounted || !identical(pilot, _pilot)) return;
      final resolver = widget.workspaceResolver;
      passwordController.clear();
      confirmPasswordController.clear();
      invitationController.clear();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => !joining
              ? WorkspaceGate(
                  pilot: pilot,
                  authService: authService,
                  resolver: resolver,
                )
              : LoginPage(
                  pilot: pilot,
                  authService: authService,
                  workspaceResolver: resolver,
                  joiningWithInvitation: joining,
                  invitedEmail: joining ? email : null,
                  invitationCode: code,
                  message: joining
                      ? 'Account created. Check your inbox for a verification email, '
                            'then log in to check or resend it.'
                      : null,
                ),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      String message = 'Sign up failed. Please try again.';

      if (e.code == 'email-already-in-use') {
        message = 'This email is already registered.';
      } else if (e.code == 'invalid-email') {
        message = 'Invalid email address.';
      } else if (e.code == 'weak-password') {
        message = 'Password is too weak.';
      }

      showMessage(message, true);
    } on AuthFlowException catch (error) {
      showMessage(error.message, true);
    } catch (_) {
      showMessage('Something went wrong. Please try again.', true);
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void showMessage(String message, bool isError) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? AppColors.danger : AppColors.success,
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _visibility(bool hidden, VoidCallback toggle, String tooltip) =>
      IconButton(
        tooltip: hidden ? 'Show $tooltip' : 'Hide $tooltip',
        icon: Icon(
          hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
        onPressed: toggle,
      );

  void _returnToLogin() {
    if (isLoading || ModalRoute.of(context)?.isCurrent != true) return;
    final navigator = Navigator.of(context);
    if (widget.joiningWithInvitation) {
      final pilot = _pilot;
      final resolver = widget.workspaceResolver;
      final email = emailController.text.trim();
      final enteredCode = invitationController.text.trim();
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LoginPage(
            pilot: pilot,
            authService: widget.authService,
            workspaceResolver: resolver,
            joiningWithInvitation: true,
            invitedEmail: email,
            invitationCode: email.isEmpty || enteredCode.isEmpty
                ? null
                : enteredCode,
          ),
        ),
      );
      return;
    }
    final pilot = _pilot;
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => LoginPage(
          pilot: pilot,
          authService: widget.authService,
          workspaceResolver: widget.workspaceResolver,
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: authLightTheme,
    child: Builder(builder: _buildLight),
  );

  Widget _registrationField({
    required String label,
    required TextEditingController controller,
    required bool enabled,
    bool obscure = false,
    Widget? suffix,
    TextInputType? keyboardType,
  }) {
    final (hint, icon) = switch (label) {
      'Email address' => ('Enter your email', Icons.mail_outline),
      'Full name' => ('Enter your full name', Icons.person_outline),
      'Invited email address' => (
        'Enter your invited email',
        Icons.mail_outline,
      ),
      'Invitation code' => ('Enter your invitation code', Icons.key_outlined),
      'Password' => ('Create your password', Icons.lock_outline),
      _ => ('Confirm your password', Icons.lock_outline),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF302018),
              ),
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            enabled: enabled,
            obscureText: obscure,
            keyboardType: keyboardType,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              labelText: label,
              floatingLabelBehavior: FloatingLabelBehavior.always,
              floatingLabelStyle: const TextStyle(fontSize: 0, height: 0),
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 14),
              prefixIcon: Icon(icon, size: 20, color: const Color(0xFF734627)),
              suffixIcon: suffix,
              constraints: const BoxConstraints(minHeight: 48),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLight(BuildContext context) => !_canRegister
      ? const PilotAccessBlockedPage()
      : _RegistrationLayout(
          title: widget.joiningWithInvitation
              ? 'Join with an Invitation'
              : 'Create Account',
          subtitle: widget.joiningWithInvitation
              ? 'Join your team using the invitation shared by your business owner.'
              : 'Start managing your business with VELORA',
          onBack: isLoading
              ? null
              : () {
                  final navigator = Navigator.of(context);
                  if (navigator.canPop()) {
                    navigator.maybePop();
                  } else {
                    _returnToLogin();
                  }
                },
          children: [
            _registrationField(
              label: AppLanguage.label(context, 'Full name', 'Nama penuh'),
              controller: nameController,
              enabled: !isLoading,
            ),
            _registrationField(
              label: widget.joiningWithInvitation
                  ? 'Invited email address'
                  : 'Email address',
              controller: emailController,
              enabled: !isLoading,
              keyboardType: TextInputType.emailAddress,
            ),
            if (widget.joiningWithInvitation)
              _registrationField(
                label: AppLanguage.label(
                  context,
                  'Invitation code',
                  'Kod jemputan',
                ),
                controller: invitationController,
                enabled: !isLoading,
                obscure: true,
              ),
            _registrationField(
              label: AppLanguage.label(context, 'Password', 'Kata laluan'),
              controller: passwordController,
              enabled: !isLoading,
              obscure: hidePassword,
              suffix: _visibility(hidePassword, () {
                setState(() {
                  hidePassword = !hidePassword;
                });
              }, 'password'),
            ),
            _registrationField(
              label: AppLanguage.label(
                context,
                'Confirm password',
                'Sahkan kata laluan',
              ),
              controller: confirmPasswordController,
              enabled: !isLoading,
              obscure: hideConfirmPassword,
              suffix: _visibility(hideConfirmPassword, () {
                setState(() {
                  hideConfirmPassword = !hideConfirmPassword;
                });
              }, 'confirm password'),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: agreeTerms,
              onChanged: isLoading
                  ? null
                  : (value) {
                      setState(() {
                        agreeTerms = value ?? false;
                      });
                    },
              title: const Text(
                'I agree to the Terms & Conditions.',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 4),
            AuthSubmit(
              label: AppLanguage.label(
                context,
                'Create Account',
                'Cipta Akaun',
              ),
              busy: isLoading,
              onPressed: createAccount,
            ),
            const SizedBox(height: 4),
            AuthAccountLink(
              prompt: AppLanguage.label(
                context,
                'Already have an account?',
                'Sudah mempunyai akaun?',
              ),
              label: AppLanguage.label(context, 'Log In', 'Log Masuk'),
              onPressed: isLoading ? null : _returnToLogin,
            ),
          ],
        );
}

class _RegistrationLayout extends StatelessWidget {
  const _RegistrationLayout({
    required this.title,
    required this.subtitle,
    required this.children,
    this.onBack,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: onBack == null
          ? null
          : AppBar(leading: BackButton(onPressed: onBack)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = AppResponsive.compactHeight(constraints.maxHeight);
            final ultraCompact = AppResponsive.ultraCompact(
              availableWidth: constraints.maxWidth,
              availableHeight: constraints.maxHeight,
            );
            final horizontalPadding = AppResponsive.horizontalPadding(
              constraints.maxWidth,
            );

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                ultraCompact ? 0 : (compact ? 4 : 24),
                horizontalPadding,
                ultraCompact ? 8 : 12,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: VeloraBrandSymbol(
                          size: ultraCompact ? 32 : (compact ? 48 : 68),
                        ),
                      ),
                      SizedBox(height: ultraCompact ? 2 : 4),
                      Center(
                        child: VeloraWordmark(height: ultraCompact ? 18 : 22),
                      ),
                      SizedBox(height: ultraCompact ? 6 : (compact ? 12 : 24)),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontSize: ultraCompact ? 22 : 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: ultraCompact ? 4 : 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: ultraCompact ? 8 : (compact ? 16 : 28)),
                      ...children,
                    ],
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
