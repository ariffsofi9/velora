import '../../core/layout/app_responsive.dart';
import 'package:flutter/material.dart';

import 'brand_intro.dart';
import '../../core/theme/app_theme.dart';

// Presentation-only palette; never changes the stored workspace theme.
final authLightTheme = AppTheme.light.copyWith(
  scaffoldBackgroundColor: Colors.white,
  colorScheme: AppTheme.light.colorScheme.copyWith(
    primary: const Color(0xFF734627),
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: const Color(0xFF302018),
    onSurfaceVariant: const Color(0xFF59483D),
  ),
  appBarTheme: AppTheme.light.appBarTheme.copyWith(
    backgroundColor: Colors.white,
    foregroundColor: const Color(0xFF302018),
  ),
  inputDecorationTheme: AppTheme.light.inputDecorationTheme.copyWith(
    filled: false,
    floatingLabelBehavior: FloatingLabelBehavior.auto,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF734627), width: 1.5),
    ),
    prefixIconColor: const Color(0xFF302018),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: const Color(0xFF734627),
      foregroundColor: Colors.white,
      minimumSize: const Size(48, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  ),
);

class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  final VoidCallback? onBack;

  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final horizontalPadding = AppResponsive.horizontalPadding(
      MediaQuery.sizeOf(context).width,
    );

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: onBack == null
          ? null
          : AppBar(leading: BackButton(onPressed: onBack)),
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                24,
                horizontalPadding,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: VeloraBrandSymbol(size: 68)),
                        const SizedBox(height: 4),
                        const Center(child: VeloraWordmark(height: 22)),
                        const SizedBox(height: 24),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 32),
                        ...children.take(
                          children.isEmpty ? 0 : children.length - 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (children.isNotEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    16,
                    horizontalPadding,
                    24,
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: SizedBox(
                        width: double.infinity,
                        child: children.last,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AuthSubmit extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback onPressed;
  const AuthSubmit({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    child: busy
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
              semanticsLabel: 'Please wait',
            ),
          )
        : Text(label),
  );
}

/// Keeps the account link inline at normal sizes and wraps at larger text sizes.
class AuthAccountLink extends StatelessWidget {
  final String prompt;
  final String label;
  final VoidCallback? onPressed;
  const AuthAccountLink({
    super.key,
    required this.prompt,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 4,
    children: [
      Text(
        prompt,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w400),
      ),
      TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          minimumSize: const Size(48, 48),
          textStyle: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
        child: Text(label),
      ),
    ],
  );
}
