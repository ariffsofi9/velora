import 'package:flutter/material.dart';
import '../../core/localization/app_language.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/animation/app_motion.dart';

class SetupProgress extends StatelessWidget {
  final int step;
  final bool guided;

  const SetupProgress({super.key, required this.step, this.guided = false});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Step ${step + 1} of 3',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (guided)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      setupLabel(
                        context,
                        'BUSINESS SETUP',
                        'PENYEDIAAN PERNIAGAAN',
                      ),
                      style: Theme.of(
                        context,
                      ).textTheme.labelSmall?.copyWith(color: colors.primary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    fit: FlexFit.tight,
                    child: Text(
                      setupLabel(
                        context,
                        'Step ${step + 1} of 3',
                        'Langkah ${step + 1} daripada 3',
                      ),
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              )
            else
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  'Step ${step + 1} of 3',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      duration: AppMotion.duration(context, AppMotion.progress),
                      curve: AppMotion.curve,
                      height: 4,
                      decoration: BoxDecoration(
                        color: i <= step
                            ? colors.primary
                            : colors.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SetupHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool compact;
  const SetupHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.compact = false,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style:
            (compact
                    ? Theme.of(context).textTheme.titleLarge
                    : Theme.of(context).textTheme.headlineSmall)
                ?.copyWith(fontWeight: FontWeight.w700),
      ),
      SizedBox(height: compact ? 4 : 8),
      Text(
        subtitle,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w400,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

class SetupLabel extends StatelessWidget {
  final String text;
  const SetupLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

/// Adaptive choices with optional icons and accessible touch targets.
class SetupChoices extends StatelessWidget {
  final String group;
  final List<String> options;
  final String? selected;
  final int columns;
  final ValueChanged<String>? onSelected;
  final Map<String, String> labels;
  final Map<String, IconData> icons;
  final bool guided;
  const SetupChoices({
    super.key,
    required this.group,
    required this.options,
    required this.selected,
    required this.columns,
    required this.onSelected,
    this.labels = const {},
    this.icons = const {},
    this.guided = false,
  });

  Widget _choice(BuildContext context, String value) {
    final active = selected == value;
    final enabled = onSelected != null;
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        enabled: enabled,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.selection),
          curve: AppMotion.curve,
          decoration: BoxDecoration(
            color: active && enabled
                ? (guided
                      ? Color.alphaBlend(
                          colors.primary.withValues(alpha: .12),
                          colors.surface,
                        )
                      : colors.primary)
                : Theme.of(context).colorScheme.surface,
            border: Border.all(
              color: active && enabled
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.control),
            child: InkWell(
              key: ValueKey('$group-$value'),
              borderRadius: BorderRadius.circular(AppRadius.control),
              onTap: enabled ? () => onSelected!(value) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: guided
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.center,
                    children: [
                      if (icons.containsKey(value)) ...[
                        Icon(
                          icons[value],
                          size: 18,
                          color: active && enabled && !guided
                              ? Theme.of(context).colorScheme.onPrimary
                              : Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        fit: guided ? FlexFit.tight : FlexFit.loose,
                        child: Text(
                          labels[value] ?? value,
                          textAlign: icons.containsKey(value)
                              ? TextAlign.start
                              : TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: !enabled
                                    ? Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant
                                    : active && !guided
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                        ),
                      ),
                      if (guided) ...[
                        SizedBox(
                          width: 14,
                          child: active
                              ? Icon(
                                  Icons.check_circle,
                                  size: 14,
                                  color: colors.primary,
                                )
                              : null,
                        ),
                      ],
                    ],
                  ),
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
    children: [
      for (var start = 0; start < options.length; start += columns) ...[
        if (start > 0) const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (
                var i = start;
                i < start + columns && i < options.length;
                i++
              ) ...[
                if (i > start) const SizedBox(width: 8),
                _choice(context, options[i]),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}

String setupLabel(BuildContext context, String en, String ms) =>
    AppLanguage.label(context, en, ms);
