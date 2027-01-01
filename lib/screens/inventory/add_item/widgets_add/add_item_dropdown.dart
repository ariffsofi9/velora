import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import 'add_item_text_field.dart';

class AddItemDropdown extends StatelessWidget {
  const AddItemDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? value;
  final String? hint;
  final List<String> items;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    return InventoryFormField(
      label: label,
      child: InputDecorator(
        decoration: InventoryFormField.decoration(
          context,
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: value,
            hint: hint == null
                ? null
                : Text(
                    hint!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
            items: [
              for (final item in items)
                DropdownMenuItem(
                  value: item,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        item,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
            ],
            onChanged: change == null
                ? null
                : (value) {
                    if (value != null) change(value);
                  },
            isExpanded: true,
            itemHeight: null,
            icon: const Icon(Icons.expand_more_rounded, size: 18),
            style: Theme.of(context).textTheme.bodyMedium,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
        ),
      ),
    );
  }
}
