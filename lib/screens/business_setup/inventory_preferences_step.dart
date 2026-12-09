import 'package:flutter/material.dart';
import '../../core/animation/app_motion.dart';
import 'business_setup_draft.dart';
import 'business_setup_widgets.dart';

class InventoryPreferencesStep extends StatelessWidget {
  final BusinessSetupDraft draft;
  final ValueChanged<String> onUnitChanged;
  final ValueChanged<bool> onAlertsChanged;
  final ValueChanged<bool> onRemindersChanged;
  final ValueChanged<int> onTimingChanged;

  const InventoryPreferencesStep({
    super.key,
    required this.draft,
    required this.onUnitChanged,
    required this.onAlertsChanged,
    required this.onRemindersChanged,
    required this.onTimingChanged,
  });

  Widget _toggle(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    String key,
    bool value,
    ValueChanged<bool> change,
  ) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: .4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 21, color: colors.primary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: title,
            child: Switch(key: ValueKey(key), value: value, onChanged: change),
          ),
        ],
      ),
    );
  }

  Widget _timing(BuildContext context, int days) {
    final selected = draft.reminderDays == days;
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.selection),
          curve: AppMotion.curve,
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(
                    colors.primary.withValues(alpha: .12),
                    colors.surface,
                  )
                : colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.primary : colors.outlineVariant,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: ValueKey('timing-$days'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => onTimingChanged(days),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    ExcludeSemantics(
                      child: Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 22,
                        color: selected
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        setupLabel(
                          context,
                          '$days ${days == 1 ? 'day' : 'days'} before',
                          '$days hari sebelum',
                        ),
                      ),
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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SetupHeading(
        compact: true,
        title: setupLabel(
          context,
          'Notification Preferences',
          'Tetapan Pemberitahuan',
        ),
        subtitle: setupLabel(
          context,
          'Choose the inventory reminders that work for you.',
          'Pilih peringatan inventori yang sesuai untuk anda.',
        ),
      ),
      const SizedBox(height: 16),
      _toggle(
        context,
        Icons.inventory_2_outlined,
        setupLabel(context, 'Low Stock Alerts', 'Amaran Stok Rendah'),
        setupLabel(
          context,
          'Get notified when ingredients are running low.',
          'Terima pemberitahuan apabila stok bahan semakin berkurang.',
        ),
        'low-stock-alerts',
        draft.lowStockAlerts,
        onAlertsChanged,
      ),
      const Divider(height: 1),
      _toggle(
        context,
        Icons.event_outlined,
        setupLabel(context, 'Expiry Reminders', 'Peringatan Tarikh Luput'),
        setupLabel(
          context,
          'Get reminded before ingredients expire.',
          'Terima peringatan sebelum bahan tamat tempoh.',
        ),
        'expiry-reminders',
        draft.expiryReminders,
        onRemindersChanged,
      ),
      AnimatedSize(
        duration: AppMotion.duration(context, AppMotion.progress),
        curve: AppMotion.curve,
        alignment: Alignment.topCenter,
        child: draft.expiryReminders
            ? Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SetupLabel(
                      setupLabel(context, 'Remind me', 'Ingatkan saya'),
                    ),
                    for (final days in const [1, 3, 7]) _timing(context, days),
                  ],
                ),
              )
            : const SizedBox.shrink(),
      ),
      const SizedBox(height: 20),
      Text(
        setupLabel(
          context,
          'Choose the alerts that suit your business.',
          'Pilih amaran yang sesuai untuk perniagaan anda.',
        ),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}
