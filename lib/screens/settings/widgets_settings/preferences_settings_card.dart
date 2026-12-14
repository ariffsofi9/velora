import 'package:flutter/material.dart';

import 'settings_section_card.dart';

class PreferencesSettingsCard extends StatelessWidget {
  final bool? darkModePrep;
  final VoidCallback onOpenAppearance;
  final ValueChanged<String>? onThemeChanged;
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
            onChanged: onThemeChanged!,
          )
        else
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.palette_outlined),
            title: Text(
              ms ? 'Penampilan' : 'App Appearance',
              style: TextStyle(
                fontSize: Theme.of(context).textTheme.bodyMedium?.fontSize,
              ),
            ),
            subtitle: Text(themeOptions[themeValue]!),
            trailing: const Icon(Icons.chevron_right_rounded, size: 20),
            minVerticalPadding: 8,
            onTap: onOpenAppearance,
          ),
        if (onLanguageChanged != null) ...[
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

class _PreferenceDropdown extends StatefulWidget {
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
  State<_PreferenceDropdown> createState() => _PreferenceDropdownState();
}

class _PreferenceDropdownState extends State<_PreferenceDropdown> {
  bool _opening = false;
  int _generation = 0;

  @override
  void didUpdateWidget(covariant _PreferenceDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.value != widget.value ||
        oldWidget.onChanged != widget.onChanged) {
      _generation++;
    }
  }

  Future<void> _open() async {
    if (_opening) return;

    _opening = true;

    final generation = _generation;
    final current = widget.value;

    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .75,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  for (final entry in widget.options.entries)
                    ListTile(
                      key: ValueKey('preference-option-${entry.key}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        entry.value,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      trailing: Icon(
                        entry.key == current
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 20,
                        color: entry.key == current
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                      onTap: () => Navigator.pop(sheetContext, entry.key),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );

    _opening = false;

    if (!mounted ||
        generation != _generation ||
        selected == null ||
        selected == widget.value ||
        !widget.options.containsKey(selected)) {
      return;
    }

    widget.onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return InkWell(
      key: ValueKey(
        widget.icon == Icons.brightness_6_outlined
            ? 'appearance-preference-row'
            : 'language-preference-row',
      ),
      borderRadius: BorderRadius.circular(8),
      onTap: _open,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(widget.icon, size: 20, color: colors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.label,
                style: TextStyle(
                  fontSize: theme.textTheme.bodyMedium?.fontSize,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  widget.options[widget.value] ?? widget.value,
                  key: ValueKey(
                    widget.icon == Icons.brightness_6_outlined
                        ? 'appearance-preference-value'
                        : 'language-preference-value',
                  ),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
