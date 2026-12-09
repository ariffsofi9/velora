import 'package:flutter/material.dart';

class AddItemSaveButton extends StatelessWidget {
  final bool isSaving;
  final bool enabled;
  final String label;
  final VoidCallback onTap;

  const AddItemSaveButton({
    super.key,
    required this.isSaving,
    required this.onTap,
    this.enabled = true,
    this.label = 'Save Item',
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: isSaving || !enabled ? null : onTap,
        child: isSaving
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  semanticsLabel: 'Saving item',
                  strokeWidth: 2.4,
                ),
              )
            : Text(label),
      ),
    );
  }
}
