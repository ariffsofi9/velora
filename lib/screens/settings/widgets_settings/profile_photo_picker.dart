import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../services/profile_photo_processor.dart';

typedef PickProfilePhoto = Future<Uint8List?> Function();

Uint8List _processPhoto(Uint8List bytes) =>
    const ProfilePhotoProcessor().process(bytes);

Uint8List _processMenuPhoto(Uint8List bytes) =>
    const ProfilePhotoProcessor().process(bytes, menuThumbnail: true);

Future<Uint8List?> pickProfilePhoto({bool menuThumbnail = false}) async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    requestFullMetadata: false,
  );

  if (file == null) return null;

  if (await file.length() > ProfilePhotoProcessor.maxInputBytes) {
    throw const ProfilePhotoException('Choose an image smaller than 5 MB.');
  }

  final builder = BytesBuilder(copy: true);
  var length = 0;

  await for (final chunk in file.openRead()) {
    length += chunk.length;

    if (length > ProfilePhotoProcessor.maxInputBytes) {
      throw const ProfilePhotoException('Choose an image smaller than 5 MB.');
    }

    builder.add(chunk);
  }

  return compute(
    menuThumbnail ? _processMenuPhoto : _processPhoto,
    builder.takeBytes(),
  );
}

/// Edits a photo draft only. Never writes to Firebase.
class ProfilePhotoPicker extends StatefulWidget {
  final Uint8List? imageBytes;
  final String displayName;
  final bool enabled;
  final bool Function() isCurrent;
  final bool Function()? canStart;
  final ValueChanged<Uint8List?> onChanged;
  final ValueChanged<bool> onBusyChanged;
  final PickProfilePhoto? picker;

  const ProfilePhotoPicker({
    super.key,
    required this.imageBytes,
    required this.displayName,
    required this.enabled,
    required this.isCurrent,
    this.canStart,
    required this.onChanged,
    required this.onBusyChanged,
    this.picker,
  });

  @override
  State<ProfilePhotoPicker> createState() => _ProfilePhotoPickerState();
}

class _ProfilePhotoPickerState extends State<ProfilePhotoPicker> {
  bool _busy = false;
  String? _error;

  bool get _allowed => mounted && widget.enabled && widget.isCurrent();

  bool get _canStart => _allowed && (widget.canStart?.call() ?? true);

  Future<void> _choose() async {
    if (!_canStart || _busy) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    widget.onBusyChanged(true);

    try {
      final bytes = await (widget.picker ?? pickProfilePhoto)();

      if (!_allowed || bytes == null) return;

      widget.onChanged(bytes);
    } on ProfilePhotoException catch (error) {
      if (_allowed) {
        setState(() => _error = error.message);
      }
    } catch (_) {
      if (_allowed) {
        setState(() {
          _error = 'Could not open this photo. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusyChanged(false);
      }
    }
  }

  void _remove() {
    if (!_canStart || _busy) return;

    setState(() => _error = null);
    widget.onChanged(null);
  }

  String get _initials {
    final value = widget.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => String.fromCharCode(part.runes.first).toUpperCase())
        .join();

    return value.isEmpty ? 'V' : value;
  }

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final bytes = widget.imageBytes;
    final enabled = _canStart && !_busy;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: ms ? 'Pratonton foto profil' : 'Profile photo preview',
          child: ClipOval(
            child: SizedBox.square(
              dimension: 68,
              child: ColoredBox(
                color: colors.primaryContainer,
                child: bytes == null
                    ? Center(
                        child: Text(
                          _initials,
                          style: text.headlineMedium?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: false,
                        errorBuilder: (_, _, _) => Center(
                          child: Text(
                            _initials,
                            style: text.headlineMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: enabled ? _choose : null,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.camera_alt_outlined),
          label: Text(
            _busy
                ? (ms ? 'Memproses foto…' : 'Processing photo...')
                : (ms ? 'Tukar foto profil' : 'Change profile photo'),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          ms ? 'JPG, JPEG, PNG atau WebP' : 'JPG, JPEG, PNG or WebP',
          style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        Text(
          ms ? 'Maksimum 5 MB' : 'Maximum 5 MB',
          style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        if (bytes != null)
          TextButton(
            onPressed: enabled ? _remove : null,
            style: TextButton.styleFrom(
              foregroundColor: colors.error,
              minimumSize: const Size(0, 48),
            ),
            child: Text(ms ? 'Buang foto' : 'Remove photo'),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: colors.error),
              ),
            ),
          ),
      ],
    );
  }
}
