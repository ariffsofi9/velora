import 'package:flutter/material.dart';

class InventorySearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool compact;

  const InventorySearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.compact = false,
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

    final fill = theme.brightness == Brightness.dark
        ? const Color(0xFF303032)
        : const Color(0xFFEBEBED);
    final field = TextField(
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
        filled: !compact,
        fillColor: fill,
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 18,
          color: colors.onSurfaceVariant,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 34,
          minHeight: 48,
        ),
        constraints: const BoxConstraints(minHeight: 48),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: compact ? 5 : 10,
        ),
        border: outline(Colors.transparent),
        enabledBorder: outline(Colors.transparent),
        focusedBorder: outline(compact ? Colors.transparent : colors.primary),
      ),
    );
    if (!compact) return field;
    return Stack(
      children: [
        Positioned.fill(
          top: 5,
          bottom: 5,
          child: DecoratedBox(
            key: const ValueKey('inventory-search-surface'),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        field,
      ],
    );
  }
}
