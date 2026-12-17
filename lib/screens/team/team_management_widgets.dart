import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../models/cafe_workspace.dart';

class WorkspaceSummaryCard extends StatelessWidget {
  const WorkspaceSummaryCard({
    super.key,
    required this.businessName,
    required this.role,
  });

  final String? businessName;
  final CafeRole role;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    return Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.brightness == Brightness.light
            ? AppColors.card
            : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      foregroundDecoration: colors.brightness == Brightness.light
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.cardBorder),
            )
          : null,
      child: Row(
        children: [
          Icon(Icons.storefront_outlined, size: 22, color: colors.primary),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  businessName ??
                      (ms ? 'Nama tidak tersedia' : 'Name unavailable'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  ms ? 'Ruang Kerja' : 'Workspace',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(child: TeamRoleBadge(role: role)),
        ],
      ),
    );
  }
}

class WorkspaceSummary extends StatelessWidget {
  const WorkspaceSummary({
    super.key,
    required this.businessName,
    required this.role,
    required this.memberCount,
    required this.paginated,
    this.action,
  });

  final String? businessName;
  final CafeRole role;
  final int memberCount;
  final bool paginated;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final count = ms
        ? (paginated ? '$memberCount ahli di halaman ini' : '$memberCount ahli')
        : (paginated
              ? '$memberCount on this page'
              : '$memberCount ${memberCount == 1 ? 'member' : 'members'}');
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                businessName ??
                    (ms ? 'Nama tidak tersedia' : 'Name unavailable'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                count,
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: action ?? TeamRoleBadge(role: role),
          ),
        ),
      ],
    );
  }
}

class TeamRoleBadge extends StatelessWidget {
  final CafeRole role;

  const TeamRoleBadge({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final colors = Theme.of(context).colorScheme;
    return Text(
      role == CafeRole.owner
          ? (ms ? 'Pemilik' : 'Owner')
          : (ms ? 'Kakitangan' : 'Staff'),
      style: TextStyle(
        color: role == CafeRole.owner
            ? colors.primary
            : colors.onSurfaceVariant,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
    );
  }
}

class PendingInvitationRow extends StatelessWidget {
  const PendingInvitationRow({
    super.key,
    required this.email,
    this.expiry,
    this.action,
  });

  final String email;
  final String? expiry;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final status = ms ? 'Menunggu penerimaan' : 'Awaiting acceptance';
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(Icons.mail_outline, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                ),
                Text(
                  expiry == null ? status : '$status ? $expiry',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class TeamBackendNotice extends StatelessWidget {
  final String message;

  const TeamBackendNotice({super.key, required this.message});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: 20,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(message, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    ),
  );
}
