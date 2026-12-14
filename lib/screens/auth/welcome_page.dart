import 'package:flutter/material.dart';
import '../../core/localization/app_language.dart';

import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/brand_intro.dart';
import '../../services/android_pilot_policy.dart';
import '../../services/firebase_startup_config.dart';
import 'account_selection_page.dart';
import 'signup_page.dart';
import 'login_page.dart';
import 'workspace_gate.dart';

class WelcomePage extends StatelessWidget {
  final AndroidPilotAuthDependencies? pilot;

  const WelcomePage({super.key, this.pilot});

  @override
  Widget build(BuildContext context) => Theme(
    data: authLightTheme,
    child: Builder(builder: _buildLight),
  );

  Widget _buildLight(BuildContext context) {
    final dependencies = pilot ?? AndroidPilotAuthScope.read(context);

    if (dependencies?.policy.isValid == false) {
      return const PilotAccessBlockedPage();
    }

    final theme = Theme.of(context);
    final ms = Localizations.localeOf(context).languageCode == 'ms';

    void openLogin() {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => LoginPage(pilot: dependencies)),
      );
    }

    bool allows(AndroidPilotCapability capability) =>
        dependencies?.allows(capability) ?? true;

    bool canRegister() => allows(AndroidPilotCapability.registration);

    bool canJoin() =>
        canRegister() &&
        allows(AndroidPilotCapability.teamCallables) &&
        FirebaseStartupProfile.read(context)?.projectId ==
            AndroidPilotPolicy.approvedProject;

    void openSignUp({required bool joining}) {
      if (!context.mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          !canRegister() ||
          (joining && !canJoin())) {
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              SignUpPage(pilot: dependencies, joiningWithInvitation: joining),
        ),
      );
    }

    void openAccountSelection() {
      if (!canRegister()) return;

      showAccountSelectionPage(
        context,
        onOwner: () => openSignUp(joining: false),
        onStaff: canJoin() ? () => openSignUp(joining: true) : null,
        onLogin: openLogin,
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 650;

                return CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          compact ? 20 : 40,
                          24,
                          24,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Align(
                              alignment: Alignment.centerRight,
                              child: AppLanguageSelector(),
                            ),
                            const SizedBox(height: 8),
                            Center(
                              child: VeloraBrandSymbol(
                                size: compact ? 96 : 150,
                              ),
                            ),

                            const SizedBox(height: 4),

                            Center(
                              child: VeloraWordmark(height: compact ? 26 : 34),
                            ),

                            SizedBox(height: compact ? 24 : 40),

                            Text(
                              ms
                                  ? 'Inventori Pintar untuk Perniagaan Anda'
                                  : 'Smarter Inventory for Your Business',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontSize: compact ? 26 : 30,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                letterSpacing: -0.5,
                              ),
                            ),

                            const SizedBox(height: 16),

                            Text(
                              ms
                                  ? 'Urus stok, kurangkan pembaziran dan dapatkan cadangan resipi AI.'
                                  : 'Manage stock, reduce waste and get AI-powered recipe recommendations.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                height: 1.6,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),

                            const Spacer(),

                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: _WelcomeInventoryMotion(
                                  width: (constraints.maxWidth - 48)
                                      .clamp(0.0, compact ? 240.0 : 360.0)
                                      .toDouble(),
                                ),
                              ),
                            ),

                            const Spacer(),

                            FilledButton(
                              onPressed: canRegister()
                                  ? openAccountSelection
                                  : null,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 56),
                                textStyle: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                ms ? 'Mula Sekarang' : 'Get Started',
                                textAlign: TextAlign.center,
                              ),
                            ),

                            const SizedBox(height: 16),

                            AuthAccountLink(
                              prompt: ms
                                  ? 'Sudah mempunyai akaun?'
                                  : 'Already have an account?',
                              label: ms ? 'Log Masuk' : 'Log In',
                              onPressed: openLogin,
                            ),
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

class _WelcomeInventoryMotion extends StatelessWidget {
  final double width;

  const _WelcomeInventoryMotion({required this.width});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - value)),
            child: child,
          ),
        ),
        child: SizedBox(
          width: width,
          child: const AspectRatio(
            aspectRatio: 240 / 150,
            child: CustomPaint(painter: _CoffeeIllustration()),
          ),
        ),
      ),
    );
  }
}

class _CoffeeIllustration extends CustomPainter {
  const _CoffeeIllustration();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 150);

    final paint = Paint()..isAntiAlias = true;

    void oval(double x, double y, double width, double height, int color) {
      canvas.drawOval(
        Rect.fromLTWH(x, y, width, height),
        paint
          ..color = Color(color)
          ..style = PaintingStyle.fill,
      );
    }

    oval(22, 120, 196, 17, 0xFFEADCCD);

    oval(38, 109, 153, 23, 0xFFC6AA8D);
    oval(42, 106, 145, 20, 0xFFF0E1CE);

    canvas.drawOval(
      const Rect.fromLTWH(145, 56, 43, 43),
      paint
        ..color = const Color(0xFFB99B7C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );

    final cup = Path()
      ..moveTo(52, 54)
      ..cubicTo(52, 99, 68, 118, 106, 118)
      ..cubicTo(144, 118, 160, 99, 160, 54)
      ..close();

    canvas.drawPath(
      cup,
      paint
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFE3C9AA),
    );

    oval(52, 39, 108, 31, 0xFFBD946C);
    oval(58, 44, 96, 21, 0xFF9D6C46);

    final heart = Path()
      ..moveTo(106, 62)
      ..cubicTo(74, 49, 96, 43, 106, 53)
      ..cubicTo(117, 43, 139, 49, 106, 62);

    canvas.drawPath(heart, paint..color = const Color(0xFFF9EAD4));

    final stem = Path()
      ..moveTo(178, 123)
      ..quadraticBezierTo(183, 65, 217, 25);

    canvas.drawPath(
      stem,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF9E9874),
    );

    for (final leaf in [
      const Offset(184, 96),
      const Offset(195, 71),
      const Offset(207, 47),
    ]) {
      canvas.save();
      canvas.translate(leaf.dx, leaf.dy);
      canvas.rotate(-0.8);

      oval(-2, -7, 29, 14, 0xFFADA17E);

      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CoffeeIllustration oldDelegate) => false;
}
