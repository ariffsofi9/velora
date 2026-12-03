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

  Widget _item(
    ColorScheme colors,
    int index,
    String label,
    IconData icon,
    IconData selectedIcon,
  ) {
    final selected = index == currentIndex;
    final color = selected ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => onTap(index),
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.sm,
              horizontal: 2,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.secondaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SizedBox(
                    width: 44,
                    height: 30,
                    child: Icon(
                      selected ? selectedIcon : icon,
                      color: color,
                      size: AppIconSize.standard,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: color,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _add(ColorScheme colors) => Center(
    heightFactor: 1,
    child: SizedBox(
      width: AppSpacing.minTouchTarget,
      height: AppSpacing.minTouchTarget,
      child: Material(
        color: colors.primary,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => onTap(2),
          child: Semantics(
            button: true,
            label: 'Add Item',
            child: Tooltip(
              message: 'Add Item',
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
    final surface = colors.brightness == Brightness.dark
        ? colors.surfaceContainer
        : colors.surface;
    final destinations = [
      _item(colors, 0, 'Home', Icons.home_outlined, Icons.home),
      _item(
        colors,
        1,
        'Inventory',
        Icons.inventory_2_outlined,
        Icons.inventory_2,
      ),
      _add(colors),
      _item(colors, 3, 'Discover', Icons.explore_outlined, Icons.explore),
      _item(colors, 4, 'Profile', Icons.person_outline, Icons.person),
    ];
    return Material(
      color: surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: surface,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Row(
                  children: [
                    for (final destination in destinations)
                      Expanded(child: destination),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
