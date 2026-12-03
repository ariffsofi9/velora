import 'package:flutter/material.dart';

class AddItemDateBox extends StatelessWidget {
  final String expiryText;
  final DateTime? selectedDate;
  final VoidCallback onTap;
  final bool enabled;

  const AddItemDateBox({
    super.key,
    required this.expiryText,
    required this.selectedDate,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final isEmpty = selectedDate == null;

    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).inputDecorationTheme.fillColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: colors.brightness == Brightness.dark
                ? colors.outline
                : colors.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                expiryText,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isEmpty ? colors.onSurfaceVariant : colors.onSurface,
                ),
              ),
            ),
            Icon(
              Icons.calendar_month_outlined,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
