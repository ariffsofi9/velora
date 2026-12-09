import 'package:flutter/material.dart';

class DashboardHeader extends StatelessWidget {
  final Widget notificationBell;
  final String? firstName;
  final String? photoUrl;
  final Widget? avatar;
  final String? businessIdentity;

  const DashboardHeader({
    super.key,
    required this.notificationBell,
    this.firstName,
    this.photoUrl,
    this.avatar,
    this.businessIdentity,
  });

  String _greeting() {
    final hour = DateTime.now().hour;
    return hour < 12
        ? 'Good morning'
        : hour < 18
        ? 'Good afternoon'
        : 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final name = firstName?.trim() ?? '';
    final business = (businessIdentity ?? '').split(' · ').first.trim();

    final uri = Uri.tryParse(photoUrl?.trim() ?? '');
    final photo = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? NetworkImage(uri.toString())
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'VELORA',
                style: text.titleMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .8,
                ),
              ),
            ),
            notificationBell,
            const SizedBox(width: 8),
            Semantics(
              label: photo == null ? 'Profile' : 'Profile photo',
              child:
                  avatar ??
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: colors.primary.withValues(alpha: .10),
                    foregroundImage: photo,
                    onForegroundImageError: photo == null
                        ? null
                        : (error, stack) {},
                    child: name.isEmpty
                        ? Icon(
                            Icons.person_outline,
                            size: 17,
                            color: colors.primary,
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              String.fromCharCode(
                                name.runes.first,
                              ).toUpperCase(),
                              key: const ValueKey('profile-initial'),
                              style: text.labelMedium?.copyWith(
                                color: colors.primary,
                              ),
                            ),
                          ),
                  ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          MaterialLocalizations.of(context).formatFullDate(DateTime.now()),
          style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 5),
        Text(
          business.isEmpty ? 'Welcome back' : business,
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          name.isEmpty ? '${_greeting()}.' : '${_greeting()}, $name.',
          style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}
