import '../../widgets/auth/auth_layout.dart';
import 'dart:async';

import '../../services/auth_service.dart';
import '../../services/workspace_resolver.dart';
import 'package:flutter/material.dart';

import '../../widgets/auth/brand_intro.dart';

import 'welcome_page.dart';
import 'workspace_gate.dart';

class SplashPage extends StatefulWidget {
  final AndroidPilotAuthDependencies? pilot;
  final AuthService? authService;
  final WorkspaceResolver? workspaceResolver;
  const SplashPage({
    super.key,
    this.authService,
    this.workspaceResolver,
    this.pilot,
  });

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  bool _restoreFailed = false;
  bool _introFinished = false;
  VoidCallback? _pendingNavigation;

  AndroidPilotAuthDependencies? get _pilot =>
      widget.pilot ?? AndroidPilotAuthScope.read(context);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_restoreSession());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) == true && _pendingNavigation != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRestoredRoute();
      });
    }
  }

  Future<void> _restoreSession() async {
    if (_restoreFailed) setState(() => _restoreFailed = false);
    final pilot = _pilot;
    if (pilot?.policy.isValid == false) return;
    late final AuthService authService;
    late final bool restoreSession;
    try {
      authService = pilot?.authService ?? widget.authService ?? AuthService();
      restoreSession = await authService.canRestoreSession();
    } catch (_) {
      if (mounted) setState(() => _restoreFailed = true);
      return;
    }
    if (!mounted || !identical(pilot, _pilot)) return;
    _pendingNavigation = () {
      if (!identical(pilot, _pilot)) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => restoreSession
              ? WorkspaceGate(
                  pilot: pilot,
                  authService: authService,
                  resolver: widget.workspaceResolver,
                )
              : WelcomePage(pilot: pilot),
        ),
      );
    };
    _openRestoredRoute();
  }

  void _openRestoredRoute() {
    if (!_introFinished || ModalRoute.of(context)?.isCurrent != true) return;
    final navigate = _pendingNavigation;
    _pendingNavigation = null;
    navigate?.call();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: authLightTheme,
    child: Builder(builder: _buildLight),
  );

  Widget _buildLight(BuildContext context) => _pilot?.policy.isValid == false
      ? const PilotAccessBlockedPage()
      : BrandIntro(
          maxWidth: 360,
          child: _SplashBrand(
            retry: _restoreFailed ? _restoreSession : null,
            onIntroFinished: () {
              if (!mounted || _introFinished) return;
              _introFinished = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _openRestoredRoute();
              });
            },
          ),
        );
}

class _SplashBrand extends StatelessWidget {
  const _SplashBrand({this.retry, required this.onIntroFinished});

  final VoidCallback onIntroFinished;

  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 1400),
          builder: (context, value, child) {
            final t = Curves.easeInOutCubic.transform(value);
            final lift = value < 0.5 ? value * 2 : (1 - value) * 2;
            return Transform.translate(
              offset: Offset(0, -18 * lift),
              child: Transform.scale(
                scale: 1.45 - (0.45 * t),
                child: Opacity(
                  opacity: (value * 4).clamp(0.0, 1.0).toDouble(),
                  child: child,
                ),
              ),
            );
          },
          child: const VeloraBrandSymbol(size: 112),
        ),
        const SizedBox(height: 12),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 1800),
          builder: (context, value, child) {
            final reveal = ((value - 0.35) / 0.65).clamp(0.0, 1.0).toDouble();
            return ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: reveal,
                child: child,
              ),
            );
          },
          onEnd: onIntroFinished,
          child: const VeloraWordmark(height: 30),
        ),
        if (retry != null) ...[
          const SizedBox(height: 24),
          const Text(
            'Velora could not restore your session.',
            textAlign: TextAlign.center,
          ),
          TextButton(onPressed: retry, child: const Text('Try again')),
        ],
      ],
    );
  }
}
