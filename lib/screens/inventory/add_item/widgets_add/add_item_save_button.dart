import 'package:flutter/material.dart';

class AddItemSaveButton extends StatelessWidget {
  final bool isSaving;
  final bool enabled;
  final VoidCallback onTap;

  const AddItemSaveButton({
    super.key,
    required this.isSaving,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 54)),
        onPressed: isSaving || !enabled ? null : onTap,
        child: isSaving
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  semanticsLabel: 'Saving item',
                  strokeWidth: 2.4,
                ),
              )
            : const Text('Save Item'),
      ),
    );
  }
}
