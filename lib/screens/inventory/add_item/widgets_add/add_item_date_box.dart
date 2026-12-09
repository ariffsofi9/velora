import 'package:flutter/material.dart';

import 'add_item_text_field.dart';

class AddItemDateBox extends StatelessWidget {
  const AddItemDateBox({
    super.key,
    required this.label,
    this.date,
    this.onTap,
    this.error,
  });

  final String label;
  final DateTime? date;
  final VoidCallback? onTap;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = this.date;
    final value = date == null
        ? 'Select date'
        : MaterialLocalizations.of(context).formatCompactDate(date);
    final field = InputDecorator(
      decoration: InventoryFormField.decoration(context, error: error),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_outlined,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: date == null
                    ? theme.colorScheme.onSurfaceVariant
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (onTap != null) const Icon(Icons.expand_more_rounded, size: 18),
        ],
      ),
    );
    return InventoryFormField(
      label: label,
      child: onTap == null
          ? field
          : Semantics(
              button: true,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(24),
                child: field,
              ),
            ),
    );
  }
}
