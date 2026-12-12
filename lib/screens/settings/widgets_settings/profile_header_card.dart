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
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final dark = colors.brightness == Brightness.dark;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : user == null
        ? (ms ? 'Profil tidak tersedia' : 'Profile unavailable')
        : (ms ? 'Tiada nama paparan' : 'No display name');

    final email =
        user?.email ?? (ms ? 'Tiada e-mel dipautkan' : 'No email connected');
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
        .map((part) => part.characters.first.toUpperCase())
        .join();

    return Material(
      color: dark ? colors.surfaceContainer : const Color(0xFFF5F5F5),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              avatar ??
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: colors.primaryContainer,
                    foregroundImage: photo,
                    onForegroundImageError: photo == null ? null : (_, _) {},
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: FittedBox(
                        child: Text(
                          initials.isEmpty ? 'V' : initials,
                          style: TextStyle(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text(
                      email,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (user != null) ...[
                      const SizedBox(height: 3),
                      if (user!.emailVerified)
                        Text(
                          ms ? 'Disahkan' : 'Verified',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: dark
                                    ? AppDarkColors.information
                                    : AppColors.verified,
                              ),
                        )
                      else
                        Text(ms ? 'E-mel belum disahkan' : 'Email unverified'),
                    ],
                  ],
                ),
              ),
              if (onEdit != null) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: ms ? 'Sunting Profil' : 'Edit Profile',
                  child: Icon(
                    Icons.edit_outlined,
                    color: colors.onSurfaceVariant,
                    size: 20,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
