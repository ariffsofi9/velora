import 'package:flutter/material.dart';

class InventoryFilterChips extends StatelessWidget {
  final String selectedFilter;
  final ValueChanged<String> onSelected;

  const InventoryFilterChips({
    super.key,
    required this.selectedFilter,
    required this.onSelected,
  });

  static const filters = ['All Items', 'Low Stock', 'Near Expiry'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: filters.map((filter) {
        final isSelected = selectedFilter == filter;

        return ChoiceChip(
          label: Text(filter),
          selected: isSelected,
          onSelected: (_) => onSelected(filter),
          showCheckmark: false,
          selectedColor: colors.primary,
          backgroundColor: colors.surfaceContainerLow,
          labelStyle: theme.textTheme.labelMedium?.copyWith(
            color: isSelected ? colors.onPrimary : colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
          side: BorderSide(
            color: isSelected ? colors.primary : colors.outlineVariant,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        );
      }).toList(),
    );
  }
}
