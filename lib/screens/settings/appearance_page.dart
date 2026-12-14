import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

class AppearancePage extends StatefulWidget {
  final bool? initialDarkModePreference;
  final Future<bool> Function(bool?) onPreferenceChanged;

  const AppearancePage({
    super.key,
    required this.initialDarkModePreference,
    required this.onPreferenceChanged,
  });

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  late bool? _darkPreview;

  @override
  void initState() {
    super.initState();
    _darkPreview = widget.initialDarkModePreference;
  }

  bool _saving = false;
  String? _saveError;

  Future<void> _selectPreview(bool? dark) async {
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final ms = Localizations.localeOf(context).languageCode == 'ms';
      final inset = AppLayout.pageMargin(constraints.maxWidth);
      final gutter = (constraints.maxWidth - AppLayout.settingsMaxWidth) / 2;
      final hasBack = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
      return Scaffold(
        appBar: AppBar(
          titleSpacing: math.max(inset, gutter + inset - (hasBack ? 56 : 0)),
          title: Text(
            ms ? 'Penampilan' : 'Appearance',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.settingsMaxWidth,
              ),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  inset,
                  AppSpacing.md,
                  inset,
                  AppSpacing.xl,
                ),
                children: [
                  _SectionTitle(ms ? 'Tema' : 'Theme'),
                  const SizedBox(height: AppSpacing.md),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow =
                          constraints.maxWidth < 340 ||
                          MediaQuery.textScalerOf(context).scale(14) > 19;
                      final cards = [
                        _ThemeChoice(
                          key: const ValueKey('appearance-light'),
                          label: ms ? 'Cerah' : 'Light',
                          icon: Icons.light_mode_outlined,
                          selected: _darkPreview == false,
                          onTap: _saving ? null : () => _selectPreview(false),
                        ),
                        _ThemeChoice(
                          key: const ValueKey('appearance-dark'),
                          label: ms ? 'Gelap' : 'Dark',
                          icon: Icons.dark_mode_outlined,
                          selected: _darkPreview == true,
                          onTap: _saving ? null : () => _selectPreview(true),
                        ),
                        _ThemeChoice(
                          key: const ValueKey('appearance-system'),
                          label: ms ? 'Sistem' : 'System',
                          icon: Icons.devices_outlined,
                          selected: _darkPreview == null,
                          onTap: _saving ? null : () => _selectPreview(null),
                        ),
                      ];
                      if (narrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: cards
                              .map(
                                (card) => Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  child: card,
                                ),
                              )
                              .toList(),
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (
                            var index = 0;
                            index < cards.length;
                            index++
                          ) ...[
                            if (index > 0) const SizedBox(width: AppSpacing.sm),
                            Expanded(child: cards[index]),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    ms
                        ? 'Tema sistem mengikut penampilan peranti anda.'
                        : 'System follows your device appearance.',
                  ),
                  if (_saving) const LinearProgressIndicator(),
                  if (_saveError != null)
                    Semantics(liveRegion: true, child: Text(_saveError!)),
                  const SizedBox(height: AppSpacing.xl),
                  _SectionTitle(ms ? 'Warna Jenama' : 'Brand Colors'),
                  const SizedBox(height: AppSpacing.md),
                  const _ColorPreview(),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.titleMedium);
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected
            ? colors.primaryContainer
            : colors.brightness == Brightness.light
            ? AppColors.card
            : colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: selected ? colors.primary : colors.outlineVariant,
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              children: [
                Icon(
                  selected ? Icons.check_rounded : icon,
                  size: 20,
                  color: onTap == null
                      ? colors.onSurfaceVariant
                      : colors.primary,
                ),
                Text(
                  label,
                  style: TextStyle(
                    color: onTap == null
                        ? colors.onSurfaceVariant
                        : colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorPreview extends StatelessWidget {
  const _ColorPreview();

  @override
  Widget build(BuildContext context) => const Wrap(
    spacing: AppSpacing.lg,
    runSpacing: AppSpacing.sm,
    children: [
      _ColorSwatch(label: 'Primary', color: AppColors.primary),
      _ColorSwatch(label: 'Secondary', color: AppColors.nude),
    ],
  );
}

class _ColorSwatch extends StatelessWidget {
  final String label;
  final Color color;

  const _ColorSwatch({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
