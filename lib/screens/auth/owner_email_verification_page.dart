import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/localization/app_language.dart';
import '../../core/layout/app_responsive.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/brand_intro.dart';
import '../../services/android_pilot_policy.dart';
import '../../services/owner_email_verification.dart';
import 'login_page.dart';
import 'workspace_gate.dart';

class OwnerEmailVerificationPage extends StatefulWidget {
  final OwnerEmailVerification verification;
  final bool autoSend;
  final WidgetBuilder? verifiedBuilder;
  final WidgetBuilder? loginBuilder;
  final Future<bool> Function()? checkAndContinue;
  const OwnerEmailVerificationPage({
    super.key,
    required this.verification,
    this.autoSend = true,
    this.verifiedBuilder,
    this.loginBuilder,
    this.checkAndContinue,
  });
  @override
  State<OwnerEmailVerificationPage> createState() =>
      _OwnerEmailVerificationPageState();
}

class _OwnerEmailVerificationPageState extends State<OwnerEmailVerificationPage>
    with WidgetsBindingObserver {
  bool _busy = false;
  bool _routed = false;
  bool get _canSend =>
      AndroidPilotAuthScope.read(
        context,
      )?.allows(AndroidPilotCapability.verificationEmail) ??
      true;
  String _message = 'Verify your email to continue.';
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    if (widget.checkAndContinue == null || !widget.autoSend) {
      _check();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _routed) return;
        if (widget.verification.resendRemaining == Duration.zero) {
          unawaited(_send());
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent != false) {
      _check();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy || _routed) return;
    setState(() => _busy = true);
    try {
      final checkAndContinue = widget.checkAndContinue;
      final verified =
          await (checkAndContinue?.call() ??
              widget.verification.refreshVerified());
      if (!mounted || _routed) return;
      if (verified) {
        _routed = true;
        if (checkAndContinue != null) return;
        if (widget.verifiedBuilder == null) {
          Navigator.of(context).pop(true);
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: widget.verifiedBuilder!),
          );
        }
      } else {
        setState(
          () => _message =
              'Verification is still pending. Open your email link, then check again.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Verification could not be checked. Check your connection or sign in again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    if (_busy || _routed || !_canSend) return;
    setState(() => _busy = true);
    try {
      await widget.verification.sendVerification();
      if (mounted) {
        setState(
          () => _message =
              'Verification email requested. Check your inbox and spam folder.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Verification email could not be confirmed. Check your inbox, wait before retrying or sign in again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    if (_busy || _routed) return;
    setState(() => _busy = true);
    try {
      await widget.verification.signOut();
      if (!mounted) return;
      _routed = true;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: widget.loginBuilder ?? (_) => const LoginPage(),
        ),
        (_) => false,
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Sign-out could not be confirmed. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: authLightTheme,
    child: Builder(builder: _buildLight),
  );

  Widget _buildLight(BuildContext context) {
    final wait = (widget.verification.resendRemaining.inMilliseconds / 1000)
        .ceil();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Sign out and return to Login',
            onPressed: _busy ? null : _leave,
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;
              final ultra = AppResponsive.ultraCompact(
                availableWidth: width,
                availableHeight: height,
              );
              final tight =
                  height < 700 || AppResponsive.keyboardVisible(context);
              final horizontal = AppResponsive.horizontalPadding(width);
              final vertical = tight ? 8.0 : 20.0;

              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.symmetric(
                  horizontal: horizontal,
                  vertical: vertical,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 400,
                      minHeight: (height - vertical * 2)
                          .clamp(0.0, double.infinity)
                          .toDouble(),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: VeloraBrandSymbol(
                            size: ultra ? 32 : (tight ? 40 : 64),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Center(child: VeloraWordmark(height: ultra ? 18 : 22)),
                        SizedBox(height: tight ? 12 : 24),
                        Semantics(
                          header: true,
                          child: Text(
                            AppLanguage.label(
                              context,
                              'Verify your email',
                              'Sahkan e-mel anda',
                            ),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: ultra ? 20 : 22,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppLanguage.label(
                            context,
                            'Open the verification link in your email, '
                                'then return here to continue.',
                            'Buka pautan pengesahan dalam e-mel anda, '
                                'kemudian kembali ke sini untuk meneruskan.',
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        SizedBox(height: tight ? 12 : 20),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(tight ? 10 : 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      size: 18,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        AppLanguage.label(
                                          context,
                                          'Verification status',
                                          'Status pengesahan',
                                        ),
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    _message,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 12,
                                      height: 1.45,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                if (_busy) ...[
                                  const SizedBox(height: 8),
                                  LinearProgressIndicator(
                                    semanticsLabel: AppLanguage.label(
                                      context,
                                      'Checking email verification',
                                      'Menyemak pengesahan e-mel',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: tight ? 12 : 20),
                        FilledButton(
                          key: const ValueKey('owner-check-verification'),
                          onPressed: _busy ? null : _check,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 52),
                            textStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          child: Text(
                            AppLanguage.label(
                              context,
                              'Check again',
                              'Semak semula',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          key: const ValueKey('owner-send-verification'),
                          onPressed: _busy || wait > 0 || !_canSend
                              ? null
                              : _send,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          child: Text(
                            wait > 0
                                ? AppLanguage.label(
                                    context,
                                    'Resend available in ${wait}s',
                                    'Hantar semula dalam ${wait}s',
                                  )
                                : AppLanguage.label(
                                    context,
                                    'Send / resend verification email',
                                    'Hantar / hantar semula e-mel pengesahan',
                                  ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        SizedBox(height: tight ? 4 : 16),
                        const Divider(height: 8),
                        SizedBox(height: tight ? 6 : 8),
                        Text(
                          AppLanguage.label(
                            context,
                            "Didn't receive the email?",
                            "Tidak menerima e-mel?",
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: tight ? 8 : 16),
                        _VerificationHelpRow(
                          icon: Icons.mail_outline,
                          title: AppLanguage.label(
                            context,
                            'Check your spam folder',
                            'Semak folder spam',
                          ),
                          description: AppLanguage.label(
                            context,
                            'The verification email might be there.',
                            'E-mel pengesahan mungkin berada di sana.',
                          ),
                        ),
                        SizedBox(height: tight ? 8 : 16),
                        _VerificationHelpRow(
                          icon: Icons.schedule_outlined,
                          title: AppLanguage.label(
                            context,
                            'Allow a little time',
                            'Tunggu sebentar',
                          ),
                          description: AppLanguage.label(
                            context,
                            'Email delivery may take a few minutes.',
                            'Penghantaran e-mel mungkin mengambil masa beberapa minit.',
                          ),
                        ),
                        SizedBox(height: tight ? 8 : 16),
                        _VerificationHelpRow(
                          icon: Icons.lock_outline,
                          title: AppLanguage.label(
                            context,
                            'Keep your account secure',
                            'Lindungi akaun anda',
                          ),
                          description: AppLanguage.label(
                            context,
                            'Never share your verification link.',
                            'Jangan kongsi pautan pengesahan anda.',
                          ),
                        ),
                        SizedBox(height: tight ? 4 : 12),
                        Center(
                          child: TextButton(
                            onPressed: _busy ? null : _leave,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              textStyle: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            child: Text(
                              AppLanguage.label(
                                context,
                                'Sign out',
                                'Log keluar',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _VerificationHelpRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _VerificationHelpRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 20, color: theme.colorScheme.primary),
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
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
