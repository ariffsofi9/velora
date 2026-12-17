import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/localization/app_language.dart';

import '../../core/theme/app_tokens.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/brand_intro.dart';
import '../../services/auth_service.dart';
import '../../services/workspace_resolver.dart';
import '../../services/android_pilot_policy.dart';
import '../../services/firebase_startup_config.dart';

import 'account_selection_page.dart';
import 'signup_page.dart';
import 'forgot_password_page.dart';
import 'welcome_page.dart';
import 'workspace_gate.dart';

const workspaceAccessRemovedMessage = 'Workspace access removed';

class LoginPage extends StatefulWidget {
  final AndroidPilotAuthDependencies? pilot;
  final String? message;
  final AuthService? authService;
  final WorkspaceResolver? workspaceResolver;
  final bool joiningWithInvitation;
  final String? invitedEmail;
  final String? invitationCode;

  const LoginPage({
    super.key,
    this.pilot,
    this.message,
    this.authService,
    this.workspaceResolver,
    this.joiningWithInvitation = false,
    this.invitedEmail,
    this.invitationCode,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  AndroidPilotAuthDependencies? get _pilot =>
      widget.pilot ?? AndroidPilotAuthScope.read(context);

  bool _allows(AndroidPilotCapability capability) =>
      _pilot?.allows(capability) ?? true;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool hidePassword = true;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();

    emailController.text = widget.invitedEmail ?? '';

    if (widget.message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showMessage(widget.message!, false);
      });
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> loginUser() async {
    if (isLoading) return;

    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      showMessage('Please enter email and password.', true);
      return;
    }

    if (widget.joiningWithInvitation && !_canJoinWithInvitation) {
      return;
    }

    setState(() => isLoading = true);

    try {
      final pilot = _pilot;

      final authService =
          pilot?.authService ?? widget.authService ?? AuthService();

      await authService.signIn(email: email, password: password);

      if (!mounted || !identical(pilot, _pilot)) return;

      final joining = widget.joiningWithInvitation;

      final code =
          widget.invitationCode != null &&
              authService.firebaseAuth.currentUser?.email?.toLowerCase() ==
                  widget.invitedEmail?.toLowerCase()
          ? widget.invitationCode
          : null;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => WorkspaceGate(
            pilot: pilot,
            authService: authService,
            resolver: widget.workspaceResolver,
            joiningWithInvitation: joining,
            invitationCode: code,
            invitationEmail: code == null ? null : widget.invitedEmail,
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      String message = 'Login failed. Please try again.';

      if (e.code == 'user-not-found') {
        message = 'No account found for this email.';
      } else if (e.code == 'wrong-password') {
        message = 'Incorrect password.';
      } else if (e.code == 'invalid-email') {
        message = 'Invalid email address.';
      } else if (e.code == 'invalid-credential') {
        message = 'Invalid email or password.';
      }

      showMessage(message, true);
    } on AuthFlowException catch (error) {
      showMessage(error.message, true);
    } catch (_) {
      showMessage('Something went wrong. Please try again.', true);
    }

    if (mounted) {
      setState(() => isLoading = false);
    }
  }

  bool get _canJoinWithInvitation =>
      _allows(AndroidPilotCapability.teamCallables) &&
      FirebaseStartupProfile.read(context)?.projectId ==
          AndroidPilotPolicy.approvedProject;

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

  @override
  Widget build(BuildContext context) => Theme(
    data: authLightTheme,
    child: Builder(builder: _buildLight),
  );

  Widget _buildLight(BuildContext context) {
    if (_pilot?.policy.isValid == false) {
      return const PilotAccessBlockedPage();
    }

    bool canRegister() => _allows(AndroidPilotCapability.registration);

    void openSignUp({required bool joining}) {
      if (!mounted ||
          !context.mounted ||
          isLoading ||
          widget.joiningWithInvitation ||
          ModalRoute.of(context)?.isCurrent != true ||
          !canRegister() ||
          (joining && !_canJoinWithInvitation)) {
        return;
      }

      final pilot = _pilot;
      final email = emailController.text.trim();

      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SignUpPage(
            pilot: pilot,
            authService: widget.authService,
            workspaceResolver: widget.workspaceResolver,
            joiningWithInvitation: joining,
            invitedEmail: joining ? email : null,
          ),
        ),
      );
    }

    void openAccountSelection() {
      if (isLoading ||
          widget.joiningWithInvitation ||
          !canRegister() ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      FocusScope.of(context).unfocus();

      showAccountSelectionPage(
        context,
        onOwner: () => openSignUp(joining: false),
        onStaff: _canJoinWithInvitation
            ? () => openSignUp(joining: true)
            : null,
      );
    }

    return _LoginLayout(
      onBack: isLoading
          ? null
          : () {
              final navigator = Navigator.of(context);

              if (navigator.canPop()) {
                navigator.maybePop();
              } else {
                final pilot = _pilot;

                navigator.pushReplacement(
                  MaterialPageRoute(builder: (_) => WelcomePage(pilot: pilot)),
                );
              }
            },

      footer: AuthAccountLink(
        prompt: AppLanguage.label(
          context,
          "Don't have an account?",
          "Belum mempunyai akaun?",
        ),
        label: AppLanguage.label(context, 'Sign Up', 'Daftar'),
        onPressed: isLoading || widget.joiningWithInvitation || !canRegister()
            ? null
            : openAccountSelection,
      ),

      children: [
        _LoginField(
          label: AppLanguage.label(context, 'Email address', 'Alamat e-mel'),
          hint: 'Enter your email',
          controller: emailController,
          icon: Icons.mail_outline,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          enabled: !isLoading && widget.invitationCode == null,
        ),

        const SizedBox(height: 16),

        _LoginField(
          label: AppLanguage.label(context, 'Password', 'Kata laluan'),
          hint: 'Enter your password',
          controller: passwordController,
          icon: Icons.lock_outline,
          autofillHints: const [AutofillHints.password],
          obscure: hidePassword,
          suffix: IconButton(
            tooltip: hidePassword ? 'Show password' : 'Hide password',
            icon: Icon(
              hidePassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
            ),
            onPressed: () {
              setState(() {
                hidePassword = !hidePassword;
              });
            },
          ),
        ),

        const SizedBox(height: 4),

        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 12),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            onPressed:
                isLoading || !_allows(AndroidPilotCapability.passwordResetEmail)
                ? null
                : () {
                    if (ModalRoute.of(context)?.isCurrent != true ||
                        !_allows(AndroidPilotCapability.passwordResetEmail)) {
                      return;
                    }

                    final pilot = _pilot;

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ForgotPasswordPage(
                          initialEmail: emailController.text.trim(),
                          authService: pilot?.authService ?? widget.authService,
                        ),
                      ),
                    );
                  },
            child: Text(
              AppLanguage.label(
                context,
                'Forgot Password?',
                'Lupa kata laluan?',
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Theme(
            data: Theme.of(context).copyWith(
              textTheme: Theme.of(context).textTheme.copyWith(
                labelLarge: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontSize: 14),
              ),
            ),
            child: AuthSubmit(
              label: AppLanguage.label(context, 'Log In', 'Log Masuk'),
              busy: isLoading,
              onPressed: loginUser,
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginLayout extends StatelessWidget {
  const _LoginLayout({
    required this.onBack,
    required this.children,
    required this.footer,
  });

  final VoidCallback? onBack;
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,

      appBar: onBack == null
          ? null
          : AppBar(
              leading: BackButton(onPressed: onBack),
              backgroundColor: theme.scaffoldBackgroundColor,
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
            ),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 650;

                return CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          compact ? 8 : 12,
                          24,
                          24,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: VeloraBrandSymbol(size: compact ? 60 : 90),
                            ),

                            const SizedBox(height: 4),

                            Center(
                              child: VeloraWordmark(height: compact ? 20 : 24),
                            ),

                            SizedBox(height: compact ? 12 : 18),

                            Text(
                              'Log In',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontSize: compact ? 22 : 24,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                                letterSpacing: -0.5,
                              ),
                            ),

                            const SizedBox(height: 8),

                            Text(
                              'Welcome back to VELORA',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),

                            SizedBox(height: compact ? 16 : 20),

                            ...children,

                            if (footer != null) ...[
                              const SizedBox(height: 16),
                              Theme(
                                data: theme.copyWith(
                                  textTheme: theme.textTheme.copyWith(
                                    bodySmall: theme.textTheme.bodySmall
                                        ?.copyWith(fontSize: 12),
                                    labelLarge: theme.textTheme.labelLarge
                                        ?.copyWith(fontSize: 12),
                                  ),
                                ),
                                child: footer!,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginField extends StatelessWidget {
  const _LoginField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.icon,
    this.obscure = false,
    this.enabled = true,
    this.suffix,
    this.keyboardType,
    this.autofillHints,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final IconData icon;
  final bool obscure;
  final bool enabled;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    InputBorder? compactBorder(InputBorder? border) {
      if (border is! OutlineInputBorder) return border;

      return border.copyWith(
        borderRadius: BorderRadius.circular(10),
        gapPadding: 0,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),

        const SizedBox(height: 6),

        TextField(
          controller: controller,
          obscureText: obscure,
          enabled: enabled,
          keyboardType: keyboardType,
          autofillHints: autofillHints,

          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400),

          decoration: InputDecoration(
            labelText: label,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            floatingLabelStyle: const TextStyle(fontSize: 0, height: 0),
            border: compactBorder(theme.inputDecorationTheme.border),
            enabledBorder: compactBorder(
              theme.inputDecorationTheme.enabledBorder,
            ),
            focusedBorder: compactBorder(
              theme.inputDecorationTheme.focusedBorder,
            ),
            disabledBorder: compactBorder(
              theme.inputDecorationTheme.disabledBorder,
            ),
            errorBorder: compactBorder(theme.inputDecorationTheme.errorBorder),
            focusedErrorBorder: compactBorder(
              theme.inputDecorationTheme.focusedErrorBorder,
            ),
            hintText: hint,
            hintStyle: theme.textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF79685A),
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            constraints: const BoxConstraints(minHeight: 48),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            prefixIcon: Icon(
              icon,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            suffixIcon: suffix,
          ),
        ),
      ],
    );
  }
}
