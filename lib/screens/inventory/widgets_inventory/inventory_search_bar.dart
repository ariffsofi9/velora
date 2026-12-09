import 'package:flutter/material.dart';

class InventorySearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const InventorySearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    OutlineInputBorder outline(Color color) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: .8),
      );
    }

    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: colors.onSurface,
      ),
      decoration: InputDecoration(
        hintText: (Localizations.localeOf(context).languageCode == 'ms'
            ? 'Cari item...'
            : 'Search items...'),
        hintStyle: theme.textTheme.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: colors.onSurfaceVariant,
        ),
        isDense: true,
        filled: true,
        fillColor: colors.surface,
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 17,
          color: colors.onSurfaceVariant,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 34,
          minHeight: 40,
        ),
        constraints: const BoxConstraints(minHeight: 44),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: outline(colors.outlineVariant),
        enabledBorder: outline(colors.outlineVariant),
        focusedBorder: outline(colors.primary),
      ),
    );
  }
}
