import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';

class LogoutCard extends StatelessWidget {
  const LogoutCard({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final dark = colors.brightness == Brightness.dark;
    return OutlinedButton.icon(
      onPressed: onLogout,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
        foregroundColor: colors.error,
        backgroundColor: dark
            ? AppDarkColors.errorSurface
            : const Color(0xFFFFF6F5),
        side: BorderSide(color: colors.error.withValues(alpha: .55)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      icon: const Icon(Icons.logout, size: 17),
      label: Text(ms ? 'Log Keluar' : 'Sign Out'),
    );
  }
}
