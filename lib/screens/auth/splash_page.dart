import 'dart:async';

import '../../services/auth_service.dart';
import '../../services/workspace_resolver.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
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
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final navigate = _pendingNavigation;
    _pendingNavigation = null;
    navigate?.call();
  }

  @override
  Widget build(BuildContext context) => _pilot?.policy.isValid == false
      ? const PilotAccessBlockedPage()
      : BrandIntro(
          maxWidth: 360,
          child: _SplashBrand(retry: _restoreFailed ? _restoreSession : null),
        );
}

class _SplashBrand extends StatelessWidget {
  const _SplashBrand({this.retry});

  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const VeloraBrandSymbol(size: 64),
        const SizedBox(height: AppSpacing.sm),
        const VeloraWordmark(height: 28),
        const SizedBox(height: AppSpacing.md),
        Text(
          'AI Smart Inventory for F&B Businesses',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.xl),
        if (retry != null) ...[
          const Text(
            'Velora could not restore your session.',
            textAlign: TextAlign.center,
          ),
          TextButton(onPressed: retry, child: const Text('Try again')),
        ] else
          SizedBox(
            width: 48,
            child: LinearProgressIndicator(
              color: light
                  ? AppBrandColors.cinnamon
                  : theme.colorScheme.primary,
              backgroundColor: light
                  ? AppBrandColors.sand
                  : theme.colorScheme.surfaceContainerHighest,
              minHeight: 2,
              semanticsLabel: 'Loading Velora',
            ),
          ),
      ],
    );
  }
}
