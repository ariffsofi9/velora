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
        final colors = Theme.of(context).colorScheme;
        final ms = Localizations.localeOf(context).languageCode == 'ms';
        final category = _field(
          context,
          label: ms ? 'Kategori' : 'Category',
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
                              ? (ms ? 'Semua' : 'All')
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
                  borderRadius: BorderRadius.circular(14),
                  dropdownColor: colors.surface,
                  elevation: 2,
                  menuMaxHeight: 320,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w400,
                  ),
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: colors.onSurfaceVariant,
                    size: 18,
                  ),
                  decoration: InputDecoration(
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colors.outlineVariant),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colors.outlineVariant),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colors.primary),
                    ),
                  ),
                  items: categories
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(
                            ms && value == InventorySortHelper.allCategories
                                ? 'Semua kategori'
                                : value,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null) onCategoryChanged(value);
                  },
                ),
        );
        final sort = _field(
          context,
          label: ms ? 'Susun mengikut' : 'Sort by',
          child: DropdownButtonFormField<InventorySortOption>(
            key: const ValueKey('inventory-sort-order'),
            initialValue: selectedSort,
            isExpanded: true,
            borderRadius: BorderRadius.circular(14),
            dropdownColor: colors.surface,
            elevation: 2,
            menuMaxHeight: 320,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w400,
            ),
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: colors.onSurfaceVariant,
              size: 18,
            ),
            decoration: InputDecoration(
              filled: false,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: colors.outlineVariant),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: colors.outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: colors.primary),
              ),
            ),
            items: InventorySortOption.values
                .map(
                  (value) => DropdownMenuItem(
                    value: value,
                    child: Text(
                      ms
                          ? switch (value) {
                              InventorySortOption.name => 'Nama A–Z',
                              InventorySortOption.quantity =>
                                'Kuantiti rendah ke tinggi',
                              InventorySortOption.expiry =>
                                'Tarikh luput terdekat',
                            }
                          : value.label,
                    ),
                  ),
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
