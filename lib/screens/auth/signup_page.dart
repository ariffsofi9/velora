import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../widgets/auth/auth_layout.dart';

import 'login_page.dart';
import '../../services/auth_service.dart';
import '../../services/workspace_resolver.dart';
import 'workspace_gate.dart';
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

    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty ||
        (widget.joiningWithInvitation &&
            invitationController.text.trim().isEmpty)) {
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
      await (pilot?.authService ?? widget.authService ?? AuthService())
          .register(name: name, email: email, password: password);
      if (!mounted || !identical(pilot, _pilot)) return;
      final joining = widget.joiningWithInvitation;
      final code = joining ? invitationController.text.trim() : null;
      final authService = widget.authService;
      final resolver = widget.workspaceResolver;
      passwordController.clear();
      confirmPasswordController.clear();
      invitationController.clear();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => LoginPage(
            pilot: pilot,
            authService: authService,
            workspaceResolver: resolver,
            joiningWithInvitation: joining,
            invitedEmail: joining ? email : null,
            invitationCode: code,
            message:
                'Account created. Check your inbox for a verification email, '
                'then log in to check or resend it.',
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
      final authService = widget.authService;
      final resolver = widget.workspaceResolver;
      final email = emailController.text.trim();
      final enteredCode = invitationController.text.trim();
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LoginPage(
            pilot: pilot,
            authService: authService,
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
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    final pilot = _pilot;
    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            LoginPage(pilot: pilot, authService: widget.authService),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => !_canRegister
      ? const PilotAccessBlockedPage()
      : AuthLayout(
          title: widget.joiningWithInvitation
              ? 'Join with an Invitation'
              : 'Create an Owner Account',
          subtitle: widget.joiningWithInvitation
              ? 'Use the email address and code from your invitation.'
              : "Let's get started with Velora.",
          onBack: isLoading
              ? null
              : widget.joiningWithInvitation
              ? () => Navigator.of(context).maybePop()
              : _returnToLogin,
          children: [
            AuthField(
              label: 'Full name',
              controller: nameController,
              enabled: !isLoading,
            ),
            AuthField(
              label: widget.joiningWithInvitation
                  ? 'Invited email address'
                  : 'Email address',
              controller: emailController,
              enabled: !isLoading,
              keyboardType: TextInputType.emailAddress,
            ),
            if (widget.joiningWithInvitation)
              AuthField(
                label: 'Invitation code',
                controller: invitationController,
                enabled: !isLoading,
                obscure: true,
              ),
            AuthField(
              label: 'Password',
              controller: passwordController,
              enabled: !isLoading,
              obscure: hidePassword,
              suffix: _visibility(hidePassword, () {
                setState(() {
                  hidePassword = !hidePassword;
                });
              }, 'password'),
            ),
            AuthField(
              label: 'Confirm password',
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
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 16),
            AuthSubmit(
              label: 'Create Account',
              busy: isLoading,
              onPressed: createAccount,
            ),
            const SizedBox(height: 24),
            AuthAccountLink(
              prompt: 'Already have an account?',
              label: widget.joiningWithInvitation ? 'Log in to join' : 'Log in',
              onPressed: isLoading ? null : _returnToLogin,
            ),
          ],
        );
}
