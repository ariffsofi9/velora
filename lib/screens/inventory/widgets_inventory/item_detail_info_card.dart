import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';

class ItemDetailInfoCard extends StatelessWidget {
  final List<ItemDetailInfoRow> rows;

  const ItemDetailInfoCard({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainer : AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: dark ? colors.outlineVariant : AppColors.cardBorder,
        ),
      ),
      child: Column(children: rows),
    );
  }
}

class ItemDetailInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const ItemDetailInfoRow({
    super.key,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w400,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w400,
                color: colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
