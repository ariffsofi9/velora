import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import 'widgets_settings/profile_photo_picker.dart';
import '../../repositories/profile_avatar_repository.dart'
    show ProfileSaveUnconfirmed;

typedef SaveProfileChanges =
    Future<void> Function(
      String displayName,
      bool photoChanged,
      Uint8List? imageBytes,
    );

/// Presentation only. The caller owns authentication,
/// server authorization and confirmed mutation results.
class EditProfilePage extends StatefulWidget {
  final String displayName;
  final String email;
  final bool emailVerified;
  final Uint8List? imageBytes;
  final bool Function() isCurrent;
  final Listenable? authorityChanges;
  final bool Function()? canSaveChanges;
  final SaveProfileChanges onSave;
  final PickProfilePhoto? picker;

  const EditProfilePage({
    super.key,
    required this.displayName,
    required this.email,
    required this.emailVerified,
    required this.imageBytes,
    required this.isCurrent,
    this.authorityChanges,
    this.canSaveChanges,
    required this.onSave,
    this.picker,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final TextEditingController _name;
  Uint8List? _originalPhoto;
  Uint8List? _draftPhoto;

  bool _saving = false;
  bool _picking = false;
  bool _unconfirmed = false;
  String? _error;

  bool get _current => mounted && widget.isCurrent();

  bool get _photoChanged => !listEquals(_originalPhoto, _draftPhoto);

  bool get _dirty =>
      _name.text.trim() != widget.displayName.trim() || _photoChanged;

  bool get _authorityReady => widget.canSaveChanges?.call() ?? true;

  bool get _draftEditable => _current && !_saving && !_unconfirmed;

  bool get _editable => _draftEditable && _authorityReady;

  bool get _canSave => _editable && !_picking && _dirty;

  @override
  void initState() {
    super.initState();
    widget.authorityChanges?.addListener(_authorityChanged);

    _name = TextEditingController(text: widget.displayName);

    final photo = widget.imageBytes;

    if (photo != null) {
      _originalPhoto = Uint8List.fromList(photo);
      _draftPhoto = Uint8List.fromList(photo);
    }
  }

  void _authorityChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant EditProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!identical(oldWidget.authorityChanges, widget.authorityChanges)) {
      oldWidget.authorityChanges?.removeListener(_authorityChanged);
      widget.authorityChanges?.addListener(_authorityChanged);
    }
  }

  @override
  void dispose() {
    widget.authorityChanges?.removeListener(_authorityChanged);
    _name.dispose();
    super.dispose();
  }

  bool _discardDialogOpen = false;

  Future<void> _cancel() async {
    if (!mounted ||
        _saving ||
        _picking ||
        _discardDialogOpen ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    if (_dirty && !_unconfirmed && _current) {
      _discardDialogOpen = true;

      bool? discard;

      try {
        discard = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Discard changes?'),
            content: const Text('Your unsaved profile changes will be lost.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Keep editing'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
      } finally {
        _discardDialogOpen = false;
      }

      if (!mounted ||
          discard != true ||
          !_current ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
    }

    if (!mounted) return;

    Navigator.of(context).pop(false);
  }

  Future<void> _save() async {
    if (!_canSave) return;

    final name = _name.text.trim();

    if (name.isEmpty || name.length > 80) {
      setState(() {
        _error = 'Enter a name between 1 and 80 characters.';
      });
      return;
    }

    final changed = _photoChanged;
    final draft = _draftPhoto;
    final bytes = draft == null ? null : Uint8List.fromList(draft);

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.onSave(name, changed, bytes);

      if (!mounted) return;

      if (!_current || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      setState(() => _saving = false);

      Navigator.of(context).pop(true);
    } on ProfileSaveUnconfirmed catch (error) {
      if (!_current) return;

      setState(() {
        _unconfirmed = true;
        _error = error.message;
      });
    } catch (_) {
      if (!_current) return;

      // Do not automatically replay an uncertain write.
      setState(() {
        _unconfirmed = true;
        _error =
            'Profile changes could not be confirmed. '
            'Close this page and check your saved profile.';
      });
    } finally {
      if (mounted && _saving) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = colors.brightness == Brightness.dark;

    if (!_current) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Profile')),
        body: const Center(child: Text('Profile editing unavailable')),
      );
    }

    return PopScope<bool>(
      canPop: !_saving && !_picking && (!_dirty || _unconfirmed),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _cancel();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit Profile'),
          centerTitle: false,
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _saving || _picking ? null : _cancel,
            icon: const BackButtonIcon(),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ProfilePhotoPicker(
                      imageBytes: _draftPhoto,
                      displayName: _name.text,
                      enabled: _draftEditable,
                      canStart: () => _editable,
                      isCurrent: () => _current && !_unconfirmed,
                      picker: widget.picker,
                      onBusyChanged: (busy) {
                        if (!mounted) return;

                        setState(() => _picking = busy);
                      },
                      onChanged: (bytes) {
                        if (!_draftEditable) return;

                        setState(() {
                          _draftPhoto = bytes == null
                              ? null
                              : Uint8List.fromList(bytes);
                          _error = null;
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),
                    Text('Personal information', style: text.titleMedium),
                    const SizedBox(height: 16),
                    Text('Display name', style: text.labelLarge),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _name,
                      enabled: _editable && !_picking,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.name],
                      onChanged: (_) {
                        setState(() => _error = null);
                      },
                      decoration: const InputDecoration(
                        hintText: 'Enter your name',
                        constraints: BoxConstraints(minHeight: 48),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text('Email address', style: text.labelLarge),
                        Text(
                          widget.emailVerified
                              ? 'Verified'
                              : 'Email unverified',
                          style: text.labelMedium?.copyWith(
                            color: widget.emailVerified
                                ? dark
                                      ? AppDarkColors.information
                                      : AppColors.verified
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.email,
                              style: text.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your account email cannot be edited here.',
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (!_authorityReady) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Waiting for workspace verification. '
                          'Your unsaved changes are kept.',
                          style: text.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: text.bodySmall?.copyWith(color: colors.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: _canSave ? _save : null,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                      ),
                      child: Text(_saving ? 'Saving...' : 'Save Changes'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _saving || _picking ? null : _cancel,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
