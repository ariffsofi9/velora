import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';
import '../../widgets/auth/brand_intro.dart';

import 'login_page.dart';
import 'workspace_gate.dart';

class WelcomePage extends StatelessWidget {
  final AndroidPilotAuthDependencies? pilot;
  const WelcomePage({super.key, this.pilot});

  @override
  Widget build(BuildContext context) {
    final dependencies = pilot ?? AndroidPilotAuthScope.read(context);
    if (dependencies?.policy.isValid == false) {
      return const PilotAccessBlockedPage();
    }
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    return BrandIntro(
      maxWidth: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const VeloraBrandSymbol(size: 60),
          const SizedBox(height: AppSpacing.sm),
          const VeloraWordmark(height: 27),
          const SizedBox(height: AppSpacing.md),
          Text(
            'AI Smart Inventory for F&B',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            'Smarter Inventory for Your Business',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => LoginPage(pilot: dependencies),
                ),
              ),
              style: light
                  ? FilledButton.styleFrom(
                      backgroundColor: AppBrandColors.cinnamon,
                      foregroundColor: AppBrandColors.cream,
                    )
                  : null,
              child: const Text('Get Started', textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}
