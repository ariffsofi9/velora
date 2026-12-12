import 'package:flutter/material.dart';

class DashboardHeader extends StatelessWidget {
  final Widget notificationBell;
  final String? photoUrl;
  final Widget? avatar;

  const DashboardHeader({
    super.key,
    required this.notificationBell,
    this.photoUrl,
    this.avatar,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;

    final uri = Uri.tryParse(photoUrl?.trim() ?? '');
    final photo = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? NetworkImage(uri.toString())
        : null;

    final ms = Localizations.localeOf(context).languageCode == 'ms';
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'V',
                  style: text.titleLarge?.copyWith(
                    color: colors.onPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'VELORA',
                  style: text.titleLarge?.copyWith(
                    color: colors.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .8,
                  ),
                ),
              ),
            ],
          ),
        ),
        notificationBell,
        const SizedBox(width: 6),
        Semantics(
          label: photo == null
              ? (ms ? 'Profil' : 'Profile')
              : (ms ? 'Foto profil' : 'Profile photo'),
          child:
              avatar ??
              CircleAvatar(
                radius: 15,
                backgroundColor: theme.brightness == Brightness.dark
                    ? const Color(0xFF303032)
                    : const Color(0xFFEBEBED),
                foregroundImage: photo,
                onForegroundImageError: photo == null
                    ? null
                    : (error, stack) {},
                child: Icon(
                  Icons.person_outline,
                  size: 17,
                  color: theme.brightness == Brightness.dark
                      ? const Color(0xFFC9C9CC)
                      : const Color(0xFF55555A),
                ),
              ),
        ),
      ],
    );
  }
}

class DashboardGreeting extends StatelessWidget {
  final String? firstName;
  final String? businessIdentity;

  const DashboardGreeting({super.key, this.firstName, this.businessIdentity});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final name = firstName?.trim() ?? '';
    final business = businessIdentity?.trim() ?? '';
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? (ms ? 'Selamat pagi' : 'Good morning')
        : hour < 18
        ? (ms
              ? (hour < 14 ? 'Selamat tengah hari' : 'Selamat petang')
              : 'Good afternoon')
        : (ms ? 'Selamat malam' : 'Good evening');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          MaterialLocalizations.of(context).formatFullDate(DateTime.now()),
          style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 3),
        Text(
          business.isEmpty
              ? (ms ? 'Selamat kembali' : 'Welcome back')
              : business,
          style: text.titleLarge?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          name.isEmpty ? '$greeting.' : '$greeting, $name.',
          style: text.bodySmall?.copyWith(
            fontSize: 12,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
