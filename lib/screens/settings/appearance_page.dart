import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

class AppearancePage extends StatefulWidget {
  final bool initialDarkModePreference;
  final Future<bool> Function(bool) onPreferenceChanged;

  const AppearancePage({
    super.key,
    required this.initialDarkModePreference,
    required this.onPreferenceChanged,
  });

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  late bool _darkPreview;

  @override
  void initState() {
    super.initState();
    _darkPreview = widget.initialDarkModePreference;
  }

  bool _saving = false;
  String? _saveError;

  Future<void> _selectPreview(bool dark) async {
    if (_saving || _darkPreview == dark) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final saved = await widget.onPreferenceChanged(dark);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) {
        _darkPreview = dark;
      } else {
        _saveError = 'Preference could not be saved. Please retry.';
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      title: const Text(
        'Appearance',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              const _SectionTitle('Theme Preview'),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 360;
                  final cards = [
                    _ThemeChoice(
                      key: const ValueKey('appearance-light'),
                      label: 'Light',
                      icon: Icons.light_mode_outlined,
                      selected: !_darkPreview,
                      onTap: _saving ? null : () => _selectPreview(false),
                    ),
                    _ThemeChoice(
                      key: const ValueKey('appearance-dark'),
                      label: 'Dark',
                      icon: Icons.dark_mode_outlined,
                      selected: _darkPreview,
                      onTap: _saving ? null : () => _selectPreview(true),
                    ),
                  ];
                  if (narrow) {
                    return Column(
                      children: cards
                          .map(
                            (card) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: card,
                            ),
                          )
                          .toList(),
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: cards
                        .map(
                          (card) => Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: card,
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 12),
              _PreviewNotice(darkPreview: _darkPreview),
              if (_saving) const LinearProgressIndicator(),
              if (_saveError != null)
                Semantics(liveRegion: true, child: Text(_saveError!)),
              const SizedBox(height: 24),
              const _SectionTitle('Brand Colors'),
              const SizedBox(height: 10),
              const _ColorPreview(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: AppColors.textPrimary,
      fontSize: 17,
      fontWeight: FontWeight.w600,
    ),
  );
}

class _ThemeChoice extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  const _ThemeChoice({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.nude : AppColors.surface,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 92),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: onTap == null
                  ? AppColors.textSecondary
                  : AppColors.primary,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: onTap == null
                    ? AppColors.textSecondary
                    : AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PreviewNotice extends StatelessWidget {
  final bool darkPreview;

  const _PreviewNotice({required this.darkPreview});

  @override
  Widget build(BuildContext context) {
    final colors = darkPreview
        ? const ColorScheme.dark()
        : Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: colors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${darkPreview ? 'Dark' : 'Light'} preview is selected. Velora remains in Light mode.',
              style: TextStyle(
                color: colors.onSurface,
                height: 1.4,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorPreview extends StatelessWidget {
  const _ColorPreview();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: const Wrap(
      spacing: 20,
      runSpacing: 12,
      children: [
        _ColorSwatch(label: 'Primary', color: AppColors.primary),
        _ColorSwatch(label: 'Secondary', color: AppColors.nude),
      ],
    ),
  );
}

class _ColorSwatch extends StatelessWidget {
  final String label;
  final Color color;

  const _ColorSwatch({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 104,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
