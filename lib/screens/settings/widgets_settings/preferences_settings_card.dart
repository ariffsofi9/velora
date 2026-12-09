import 'package:flutter/material.dart';

import 'settings_section_card.dart';

class PreferencesSettingsCard extends StatelessWidget {
  final bool? darkModePrep;
  final VoidCallback onOpenAppearance;
  final ValueChanged<bool?>? onThemeChanged;
  final ValueChanged<String>? onLanguageChanged;

  const PreferencesSettingsCard({
    super.key,
    required this.darkModePrep,
    required this.onOpenAppearance,
    this.onThemeChanged,
    this.onLanguageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final themeValue = darkModePrep == null
        ? 'system'
        : darkModePrep!
        ? 'dark'
        : 'light';

    final themeOptions = <String, String>{
      'light': ms ? 'Cerah' : 'Light',
      'dark': ms ? 'Gelap' : 'Dark',
      'system': ms ? 'Sistem' : 'System',
    };

    return SettingsSectionCard(
      title: ms ? 'Keutamaan' : 'Preferences',
      children: [
        if (onThemeChanged != null)
          _PreferenceDropdown(
            icon: Icons.brightness_6_outlined,
            label: ms ? 'Penampilan' : 'Appearance',
            value: themeValue,
            options: themeOptions,
            onChanged: (value) {
              onThemeChanged!(value == 'system' ? null : value == 'dark');
            },
          )
        else
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.palette_outlined),
            title: Text(ms ? 'Penampilan' : 'App Appearance'),
            subtitle: Text(themeOptions[themeValue]!),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenAppearance,
          ),
        if (onLanguageChanged != null) ...[
          const Divider(height: 1),
          _PreferenceDropdown(
            icon: Icons.language_rounded,
            label: ms ? 'Bahasa' : 'Language',
            value: ms ? 'ms' : 'en',
            options: const {'en': 'English', 'ms': 'Bahasa Melayu'},
            onChanged: onLanguageChanged!,
          ),
        ],
      ],
    );
  }
}

class _PreferenceDropdown extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  const _PreferenceDropdown({
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final heading = Row(
      children: [
        Icon(icon, size: 22, color: colors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ],
    );

    final dropdown = Semantics(
      label: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.transparent),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: value,
            isExpanded: true,
            borderRadius: BorderRadius.circular(12),
            dropdownColor: colors.surface,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            style: theme.textTheme.bodyMedium,
            items: [
              for (final entry in options.entries)
                DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(entry.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (next) {
              if (next != null && next != value) {
                onChanged(next);
              }
            },
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

        if (constraints.maxWidth < 300 || scale > 1.3) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [heading, const SizedBox(height: 10), dropdown],
          );
        }

        return Row(
          children: [
            Expanded(child: heading),
            const SizedBox(width: 12),
            SizedBox(
              width: (constraints.maxWidth * .48)
                  .clamp(140.0, 200.0)
                  .toDouble(),
              child: dropdown,
            ),
          ],
        );
      },
    );
  }
}
