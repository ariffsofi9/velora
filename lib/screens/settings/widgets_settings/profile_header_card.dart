import '../../../core/theme/app_tokens.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfileHeaderCard extends StatelessWidget {
  final User? user;
  final Widget? avatar;
  final bool allowLegacyPhoto;
  final VoidCallback? onEdit;

  const ProfileHeaderCard({
    super.key,
    required this.user,
    this.avatar,
    this.allowLegacyPhoto = true,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : user == null
        ? 'Profile unavailable'
        : 'No display name';

    final email = user?.email ?? 'No email connected';
    final photoUrl = allowLegacyPhoto ? user?.photoURL?.trim() : null;
    final uri = photoUrl == null ? null : Uri.tryParse(photoUrl);
    final photo =
        uri != null &&
            (uri.scheme == 'https' || uri.scheme == 'http') &&
            uri.host.isNotEmpty
        ? NetworkImage(photoUrl!)
        : null;
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Material(
      color: dark ? colors.surfaceContainer : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar ??
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: colors.primaryContainer,
                    foregroundImage: photo,
                    onForegroundImageError: photo == null ? null : (_, _) {},
                    child: Text(
                      initials.isEmpty ? 'V' : initials,
                      style: TextStyle(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 5),
                    Text(
                      email,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (user != null) ...[
                      const SizedBox(height: 5),
                      if (user!.emailVerified)
                        Text(
                          (Localizations.localeOf(context).languageCode == 'ms'
                              ? 'Disahkan'
                              : 'Verified'),
                          style: TextStyle(
                            color: dark
                                ? AppDarkColors.information
                                : AppColors.verified,
                          ),
                        )
                      else
                        const Text('Email unverified'),
                    ],
                    if (onEdit != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        Localizations.localeOf(context).languageCode == 'ms'
                            ? 'Edit profil'
                            : 'Edit profile',
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: colors.primary),
                      ),
                    ],
                  ],
                ),
              ),
              if (onEdit != null) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.edit_outlined,
                  color: colors.onSurfaceVariant,
                  size: 20,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
