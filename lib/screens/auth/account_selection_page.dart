import 'package:flutter/material.dart';

import '../../core/localization/app_language.dart';
import '../../core/theme/app_tokens.dart';

Future<void> showAccountSelectionPage(
  BuildContext context, {
  required VoidCallback? onOwner,
  required VoidCallback? onStaff,
  VoidCallback? onLogin,
}) async {
  final reducedMotion = MediaQuery.disableAnimationsOf(context);

  final choice = await Navigator.of(context).push<String>(
    PageRouteBuilder<String>(
      transitionDuration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 280),
      reverseTransitionDuration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      pageBuilder: (_, animation, secondaryAnimation) => AccountSelectionPage(
        ownerEnabled: onOwner != null,
        staffEnabled: onStaff != null,
        showLogin: onLogin != null,
      ),
      transitionsBuilder: (_, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    ),
  );

  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
    return;
  }

  switch (choice) {
    case 'owner':
      onOwner?.call();
      break;
    case 'staff':
      onStaff?.call();
      break;
    case 'login':
      onLogin?.call();
      break;
  }
}

class AccountSelectionPage extends StatefulWidget {
  const AccountSelectionPage({
    super.key,
    required this.ownerEnabled,
    required this.staffEnabled,
    required this.showLogin,
  });

  final bool ownerEnabled;
  final bool staffEnabled;
  final bool showLogin;

  @override
  State<AccountSelectionPage> createState() => _AccountSelectionPageState();
}

class _AccountSelectionPageState extends State<AccountSelectionPage> {
  String? _selected;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.ownerEnabled
        ? 'owner'
        : widget.staffEnabled
        ? 'staff'
        : null;
  }

  bool get _canContinue =>
      !_leaving &&
      ((_selected == 'owner' && widget.ownerEnabled) ||
          (_selected == 'staff' && widget.staffEnabled));

  void _finish(String choice) {
    if (_leaving) return;
    setState(() => _leaving = true);
    Navigator.of(context).pop(choice);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final accent = theme.colorScheme.primary;
    final foreground = theme.colorScheme.onSurface;
    final muted = dark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xFF666B67);
    final horizontal = MediaQuery.sizeOf(context).width < 360 ? 16.0 : 24.0;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontal,
                      12,
                      horizontal,
                      24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            BackButton(color: foreground),
                            const Spacer(),
                            const AppLanguageSelector(),
                          ],
                        ),
                        const SizedBox(height: 32),
                        Text(
                          ms ? 'Pilih akaun anda' : 'Choose your account',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            color: foreground,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          ms
                              ? 'Bagaimana anda akan menggunakan VELORA?'
                              : 'How will you use VELORA?',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 32),
                        _RoleOption(
                          key: const ValueKey('account-owner'),
                          icon: Icons.storefront_outlined,
                          title: ms ? 'Pemilik' : 'Owner',
                          subtitle: ms
                              ? 'Urus perniagaan dan inventori anda'
                              : 'Manage your business and inventory',
                          selected: _selected == 'owner',
                          enabled: widget.ownerEnabled && !_leaving,
                          accent: accent,
                          onTap: () => setState(() => _selected = 'owner'),
                        ),
                        const SizedBox(height: 16),
                        _RoleOption(
                          key: const ValueKey('account-staff'),
                          icon: Icons.people_outline_rounded,
                          title: ms ? 'Staf' : 'Staff',
                          subtitle: ms
                              ? 'Sertai ruang kerja sedia ada'
                              : 'Join an existing workspace',
                          selected: _selected == 'staff',
                          enabled: widget.staffEnabled && !_leaving,
                          accent: accent,
                          onTap: () => setState(() => _selected = 'staff'),
                        ),
                        const SizedBox(height: 32),
                        const Spacer(),
                        FilledButton(
                          key: const ValueKey('account-continue'),
                          onPressed: _canContinue
                              ? () => _finish(_selected!)
                              : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: dark ? Colors.white : accent,
                            foregroundColor: dark ? Colors.black : Colors.white,
                            minimumSize: const Size.fromHeight(52),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            shape: const StadiumBorder(),
                            textStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          child: Text(ms ? 'Teruskan' : 'Continue'),
                        ),
                        if (widget.showLogin) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _leaving ? null : () => _finish('login'),
                            child: Text(ms ? 'Log Masuk' : 'Log In'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleOption extends StatelessWidget {
  const _RoleOption({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final border = selected
        ? accent
        : dark
        ? theme.colorScheme.outlineVariant
        : const Color(0xFFD6D8D6);

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            border: Border.all(color: border, width: selected ? 1.5 : 1),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Material(
            color: dark ? Colors.transparent : AppColors.card,
            borderRadius: BorderRadius.circular(AppRadius.card),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onTap : null,
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Icon(icon, color: accent, size: AppIconSize.compact),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.4,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: selected ? accent : border,
                      size: AppIconSize.compact,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
