import 'package:flutter/material.dart';

class InventoryFilterChips extends StatelessWidget {
  final String selectedFilter;
  final ValueChanged<String> onSelected;

  const InventoryFilterChips({
    super.key,
    required this.selectedFilter,
    required this.onSelected,
  });

  static const filters = [
    'All Items',
    'Low Stock',
    'Near Expiry',
    'Out of Stock',
    'Expired',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: filters.map((filter) {
        final isSelected = selectedFilter == filter;

        return ChoiceChip(
          labelPadding: const EdgeInsets.symmetric(horizontal: 8),
          padding: EdgeInsets.zero,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
          label: Text(
            Localizations.localeOf(context).languageCode == 'ms'
                ? (const <String, String>{
                        'All': 'Semua',
                        'Low Stock': 'Stok Rendah',
                        'Expiring Soon': 'Hampir Luput',
                        'Expired': 'Luput',
                        'Out of Stock': 'Kehabisan Stok',
                        'In Stock': 'Dalam Stok',
                      }[filter] ??
                      filter)
                : filter,
          ),
          selected: isSelected,
          onSelected: (_) => onSelected(filter),
          showCheckmark: false,
          selectedColor: colors.primary,
          backgroundColor: Color.alphaBlend(
            Theme.of(context).colorScheme.primary.withValues(alpha: .055),
            Theme.of(context).colorScheme.surface,
          ),
          labelStyle: theme.textTheme.labelMedium?.copyWith(
            color: isSelected ? colors.onPrimary : colors.onSurfaceVariant,
            fontWeight: FontWeight.w400,
          ),
          side: BorderSide.none,
          shape: const StadiumBorder(side: BorderSide.none),
        );
      }).toList(),
    );
  }
}
