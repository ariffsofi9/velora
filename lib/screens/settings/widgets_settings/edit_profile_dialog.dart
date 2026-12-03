import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../auth/workspace_gate.dart';
import '../../../services/android_pilot_policy.dart';

class EditProfileDialog extends StatefulWidget {
  final AndroidPilotAuthDependencies? pilot;
  final User user;
  final bool Function()? isSessionCurrent;

  const EditProfileDialog({
    super.key,
    required this.user,
    this.pilot,
    this.isSessionCurrent,
  });

  @override
  State<EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<EditProfileDialog> {
  AndroidPilotAuthDependencies? get _pilot =>
      widget.pilot ?? AndroidPilotAuthScope.read(context);
  bool get _editable =>
      (_pilot?.allows(AndroidPilotCapability.profileWrites) ?? true) &&
      (widget.isSessionCurrent?.call() ?? true);
  late final TextEditingController nameController;
  late final TextEditingController photoController;

  bool isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    nameController = TextEditingController(text: widget.user.displayName ?? '');

    photoController = TextEditingController(text: widget.user.photoURL ?? '');
  }

  @override
  void dispose() {
    nameController.dispose();
    photoController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!mounted || isSaving || !_editable) return;
    final pilot = _pilot;
    bool current() =>
        mounted &&
        _editable &&
        identical(pilot, _pilot) &&
        (pilot == null || pilot.auth.currentUser?.uid == widget.user.uid);
    if (!current()) return;
    final name = nameController.text.trim();
    final photoUrl = photoController.text.trim();
    final uri = Uri.tryParse(photoUrl);
    if (photoUrl.isNotEmpty &&
        (uri == null ||
            uri.scheme != 'https' ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty) &&
        photoUrl != widget.user.photoURL) {
      setState(() => _error = 'Enter an HTTPS photo URL.');
      return;
    }

    setState(() {
      isSaving = true;
      _error = null;
    });

    try {
      if (name != (widget.user.displayName ?? '')) {
        await widget.user.updateDisplayName(name.isEmpty ? null : name);
      }
      if (!current()) return;
      if (photoUrl != (widget.user.photoURL ?? '')) {
        await widget.user.updatePhotoURL(photoUrl.isEmpty ? null : photoUrl);
      }
      if (!current()) return;
      await widget.user.reload();

      if (!mounted || !current() || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      Navigator.pop(context, true);
    } catch (_) {
      if (!current()) return;

      setState(
        () => _error = 'Profile changes could not be confirmed. Please retry.',
      );
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_editable) {
      return AlertDialog(
        title: const Text('Profile editing unavailable'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
        ],
      );
    }
    return AlertDialog(
      scrollable: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        'Edit Profile',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _InputField(
            controller: nameController,
            label: 'Display name',
            icon: Icons.person_outline_rounded,
          ),
          const SizedBox(height: 12),
          _InputField(
            controller: photoController,
            label: 'Photo URL',
            icon: Icons.image_outlined,
          ),
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: isSaving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: isSaving ? null : _saveProfile,
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
          ),
          child: Text(isSaving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;

  const _InputField({
    required this.controller,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: Theme.of(context).colorScheme.primary),
        labelText: label,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
      ),
    );
  }
}
