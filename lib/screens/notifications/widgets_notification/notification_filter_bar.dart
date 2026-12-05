import 'package:flutter/material.dart';


class NotificationFilterBar extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;
  final List<String> options;

  const NotificationFilterBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.options = filters,
  });

  static const filters = ['All', 'Low Stock', 'Near Expiry'];

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(
      children: options.map((filter) {
        final active = selected == filter;
        final colors = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(filter),
            selected: active,
            onSelected: (_) => onSelected(filter),
            selectedColor: colors.primary,
            backgroundColor: colors.surfaceContainer,
            side: BorderSide(
              color: active ? colors.primary : colors.outlineVariant,
            ),
            labelStyle: TextStyle(
              color: active ? colors.onPrimary : colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }).toList(),
    ),
  );
}
