import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';
import '../../services/workspace_provisioning_service.dart';
import 'business_setup_draft.dart';
import 'business_setup_widgets.dart';

class SetupCompleteStep extends StatelessWidget {
  final BusinessSetupDraft draft;
  final VoidCallback? onEditBusiness;
  final VoidCallback? onEditPreferences;

  const SetupCompleteStep({
    super.key,
    required this.draft,
    required this.onEditBusiness,
    required this.onEditPreferences,
  });

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    String? stableKey,
    bool stacked = false,
    bool? enabled,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labelWidget = Text(
      label,
      style: theme.textTheme.bodySmall?.copyWith(
        color: colors.onSurfaceVariant,
      ),
    );
    final valueWidget = Text(
      value,
      key: ValueKey(stableKey ?? 'summary-$label'),
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: enabled == true
            ? (theme.brightness == Brightness.dark
                  ? AppDarkColors.success
                  : AppColors.success)
            : enabled == false
            ? colors.onSurfaceVariant
            : colors.onSurface,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow =
              constraints.maxWidth <
              20 * MediaQuery.textScalerOf(context).scale(12);
          if (stacked || narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [labelWidget, const SizedBox(height: 3), valueWidget],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              const SizedBox(width: 12),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: valueWidget,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    String editKey,
    VoidCallback? onEdit,
    List<Widget> children,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: Color.alphaBlend(
              colors.primary.withValues(alpha: .06),
              colors.surface,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    key: ValueKey(editKey),
                    onPressed: onEdit,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    child: Semantics(
                      label: title,
                      child: Text(setupLabel(context, 'Edit', 'Ubah')),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SetupHeading(
        compact: true,
        title: setupLabel(context, 'Review Your Setup', 'Semak Tetapan Anda'),
        subtitle: setupLabel(
          context,
          'Make sure everything looks right before creating your workspace.',
          'Pastikan semua maklumat betul sebelum mencipta ruang kerja.',
        ),
      ),
      const SizedBox(height: 20),
      _section(
        context,
        setupLabel(context, 'Business Details', 'Maklumat Perniagaan'),
        'setup-edit-business',
        onEditBusiness,
        [
          _row(
            context,
            setupLabel(context, 'Business Name', 'Nama Perniagaan'),
            draft.businessName,
            stableKey: 'summary-Business Name',
            stacked: true,
          ),
          if (draft.address.isNotEmpty)
            _row(
              context,
              setupLabel(context, 'Business Address', 'Alamat Perniagaan'),
              draft.address,
              stableKey: 'summary-Business Address',
              stacked: true,
            ),
          _row(
            context,
            setupLabel(context, 'Business Category', 'Kategori Perniagaan'),
            WorkspaceCreationRequest.businessTypeLabels[draft.businessType]!,
            stableKey: 'summary-Workspace',
            stacked: true,
          ),
        ],
      ),
      const SizedBox(height: 12),
      _section(
        context,
        setupLabel(
          context,
          'Notification Preferences',
          'Tetapan Pemberitahuan',
        ),
        'setup-edit-preferences',
        onEditPreferences,
        [
          _row(
            context,
            setupLabel(context, 'Low Stock Alerts', 'Amaran Stok Rendah'),
            draft.lowStockAlerts
                ? setupLabel(context, 'Enabled', 'Diaktifkan')
                : setupLabel(context, 'Disabled', 'Dimatikan'),
            stableKey: 'summary-Low Stock Alerts',
            enabled: draft.lowStockAlerts,
          ),
          _row(
            context,
            setupLabel(context, 'Expiry Reminders', 'Peringatan Tarikh Luput'),
            draft.expiryReminders
                ? setupLabel(context, 'Enabled', 'Diaktifkan')
                : setupLabel(context, 'Disabled', 'Dimatikan'),
            stableKey: 'summary-Expiry Reminders',
            enabled: draft.expiryReminders,
          ),
          if (draft.expiryReminders)
            _row(
              context,
              setupLabel(context, 'Reminder Timing', 'Masa Peringatan'),
              setupLabel(
                context,
                '${draft.reminderDays} ${draft.reminderDays == 1 ? 'day' : 'days'} before',
                '${draft.reminderDays} hari sebelum',
              ),
              stableKey: 'summary-Reminder Timing',
            ),
        ],
      ),
    ],
  );
}
