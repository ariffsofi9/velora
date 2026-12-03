import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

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

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = firstName?.trim() ?? '';
    final uri = Uri.tryParse(photoUrl?.trim() ?? '');
    final photo = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? NetworkImage(uri.toString())
        : null;
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(DateTime.now());
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: photo == null ? 'Profile' : 'Profile photo',
          child:
              avatar ??
              CircleAvatar(
                radius: 20,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: .10),
                foregroundImage: photo,
                onForegroundImageError: photo == null
                    ? null
                    : (error, stack) {},
                child: Icon(
                  Icons.person_outline,
                  color: Theme.of(context).colorScheme.primary,
                  size: 22,
                ),
              ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? 'Welcome back' : _greeting(),
                style: (name.isEmpty ? text.titleLarge : text.bodySmall)
                    ?.copyWith(
                      color: name.isEmpty
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: name.isEmpty
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
              ),
              if (name.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  name,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(
                date,
                style: text.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
              ),
              if (businessIdentity case final identity?) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  identity,
                  style: text.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        notificationBell,
      ],
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    return hour < 12
        ? 'Good morning,'
        : hour < 18
        ? 'Good afternoon,'
        : 'Good evening,';
  }
}
