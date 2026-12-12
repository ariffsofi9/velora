import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';

class VeloraBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const VeloraBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _curve = Curves.easeInOutCubic;
  static const _indicatorWidth = 40.0;
  static const _indicatorHeight = 28.0;
  static const _tabTopPadding = 6.0;

  Widget _item(
    BuildContext context,
    int index,
    String label,
    IconData icon,
    Color accent,
    Duration duration,
  ) {
    final selected = index == currentIndex;
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => onTap(index),
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(1, _tabTopPadding, 1, 6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: selected ? 1 : 0),
              duration: duration,
              curve: _curve,
              builder: (context, progress, _) {
                final color = Color.lerp(
                  theme.colorScheme.onSurfaceVariant,
                  accent,
                  progress,
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: _indicatorHeight,
                      child: Center(
                        child: Transform.scale(
                          scale: 1 + .08 * progress,
                          child: Icon(
                            icon,
                            color: color,
                            size: AppIconSize.standard,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _add(ColorScheme colors, Color accent, String label) => Center(
    child: SizedBox.square(
      dimension: AppSpacing.minTouchTarget,
      child: Material(
        color: accent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => onTap(2),
          child: Semantics(
            button: true,
            label: label,
            child: Tooltip(
              message: label,
              excludeFromSemantics: true,
              child: Icon(
                Icons.add,
                color: colors.onPrimary,
                size: AppIconSize.standard,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final accent = dark ? colors.primary : AppBrandColors.cinnamon;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    final destinations = [
      _item(
        context,
        0,
        ms ? 'Utama' : 'Home',
        Icons.home_outlined,
        accent,
        duration,
      ),
      _item(
        context,
        1,
        ms ? 'Inventori' : 'Inventory',
        Icons.inventory_2_outlined,
        accent,
        duration,
      ),
      _add(colors, accent, ms ? 'Tambah Item' : 'Add Item'),
      _item(
        context,
        3,
        ms ? 'Teroka' : 'Discover',
        Icons.explore_outlined,
        accent,
        duration,
      ),
      _item(
        context,
        4,
        ms ? 'Profil' : 'Profile',
        Icons.person_outline,
        accent,
        duration,
      ),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Material(
              color: dark ? colors.surfaceContainer : colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
                side: BorderSide(color: colors.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final tabWidth = constraints.maxWidth / destinations.length;
                    return Stack(
                      children: [
                        if (currentIndex != 2)
                          TweenAnimationBuilder<double>(
                            tween: Tween(end: currentIndex.toDouble()),
                            duration: duration,
                            curve: _curve,
                            builder: (context, index, _) =>
                                PositionedDirectional(
                                  start:
                                      tabWidth * (index + .5) -
                                      _indicatorWidth / 2,
                                  top: _tabTopPadding,
                                  child: DecoratedBox(
                                    key: const ValueKey(
                                      'navigation-selected-pill',
                                    ),
                                    decoration: BoxDecoration(
                                      color: dark
                                          ? AppDarkColors.selected
                                          : accent.withValues(alpha: .12),
                                      borderRadius: BorderRadius.circular(
                                        _indicatorHeight / 2,
                                      ),
                                    ),
                                    child: const SizedBox(
                                      width: _indicatorWidth,
                                      height: _indicatorHeight,
                                    ),
                                  ),
                                ),
                          ),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final destination in destinations)
                                Expanded(child: destination),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
