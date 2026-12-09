import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../utils_inventory/inventory_sort_helper.dart';

class InventoryListControls extends StatelessWidget {
  final List<String> categories;
  final String selectedCategory;
  final InventorySortOption selectedSort;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<InventorySortOption> onSortChanged;
  final bool showCategoryChips;

  const InventoryListControls({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.selectedSort,
    required this.onCategoryChanged,
    required this.onSortChanged,
    this.showCategoryChips = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final category = _field(
          context,
          label: 'Category',
          child: showCategoryChips
              ? Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final value in categories)
                      ChoiceChip(
                        shape: const StadiumBorder(),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                        padding: EdgeInsets.zero,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        visualDensity: const VisualDensity(
                          horizontal: -2,
                          vertical: -2,
                        ),
                        label: Text(
                          value == InventorySortHelper.allCategories
                              ? 'All'
                              : value,
                        ),
                        selected: value == selectedCategory,
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          color: value == selectedCategory
                              ? Theme.of(context).colorScheme.onPrimary
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                        onSelected: (_) => onCategoryChanged(value),
                      ),
                  ],
                )
              : DropdownButtonFormField<String>(
                  key: const ValueKey('inventory-category-filter'),
                  initialValue: selectedCategory,
                  isExpanded: true,
                  items: categories
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null) onCategoryChanged(value);
                  },
                ),
        );
        final sort = _field(
          context,
          label: 'Sort by',
          child: DropdownButtonFormField<InventorySortOption>(
            key: const ValueKey('inventory-sort-order'),
            initialValue: selectedSort,
            isExpanded: true,
            items: InventorySortOption.values
                .map(
                  (value) =>
                      DropdownMenuItem(value: value, child: Text(value.label)),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value != null) onSortChanged(value);
            },
          ),
        );

        if (constraints.maxWidth < 400 ||
            MediaQuery.textScalerOf(context).scale(14) > 19) {
          return Column(children: [category, const SizedBox(height: 12), sort]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: category),
            const SizedBox(width: 12),
            Expanded(child: sort),
          ],
        );
      },
    );
  }

  Widget _field(
    BuildContext context, {
    required String label,
    required Widget child,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      child,
    ],
  );
}
