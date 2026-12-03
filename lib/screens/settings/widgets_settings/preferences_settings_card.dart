import 'package:flutter/material.dart';

import 'settings_section_card.dart';

class PreferencesSettingsCard extends StatelessWidget {
  final bool? darkModePrep;
  final VoidCallback onOpenAppearance;

  const PreferencesSettingsCard({
    super.key,
    required this.darkModePrep,
    required this.onOpenAppearance,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final themeLabel = darkModePrep == null
        ? 'System'
        : darkModePrep!
        ? 'Dark'
        : 'Light';

    return SettingsSectionCard(
      title: 'Appearance',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: onOpenAppearance,
          leading: Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.palette_outlined,
              color: colors.onSecondaryContainer,
            ),
          ),
          title: Text(
            'App Appearance',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          subtitle: Text(
            '$themeLabel \u00B7 Theme controls',
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
