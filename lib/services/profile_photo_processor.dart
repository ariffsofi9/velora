import 'dart:typed_data';

import 'package:image/image.dart' as img;

class ProfilePhotoException implements Exception {
  final String message;

  const ProfilePhotoException(this.message);

  @override
  String toString() => message;
}

class ProfilePhotoProcessor {
  static const int maxInputBytes = 5 * 1024 * 1024;
  static const int maxOutputBytes = 100 * 1024;
  static const int maxMenuPhotoBytes = 32 * 1024;
  static const int outputSize = 256;
  static const int maxPixels = 16000000;
  static const int maxDimension = 8192;

  const ProfilePhotoProcessor();

  Uint8List process(Uint8List bytes, {bool menuThumbnail = false}) {
    if (bytes.isEmpty) {
      throw const ProfilePhotoException('Choose a valid image.');
    }

    if (bytes.length > maxInputBytes) {
      throw const ProfilePhotoException('Choose an image smaller than 5 MB.');
    }

    try {
      final decoder = img.findDecoderForData(bytes);

      if (decoder is! img.JpegDecoder &&
          decoder is! img.PngDecoder &&
          decoder is! img.WebPDecoder) {
        throw const ProfilePhotoException(
          'Choose a JPG, JPEG, PNG or WebP image.',
        );
      }

      final info = decoder!.startDecode(bytes);

      if (info == null) {
        throw const ProfilePhotoException('This image could not be opened.');
      }

      if (info.width <= 0 ||
          info.height <= 0 ||
          info.width > maxDimension ||
          info.height > maxDimension ||
          info.width * info.height > maxPixels) {
        throw const ProfilePhotoException('Image dimensions are too large.');
      }

      final isAnimated = info is img.WebPInfo
          ? info.hasAnimation || decoder.numFrames() > 1
          : decoder.numFrames() != 1;

      if (isAnimated) {
        throw const ProfilePhotoException('Animated images are not supported.');
      }

      final decoded = decoder.decodeFrame(0);

      if (decoded == null) {
        throw const ProfilePhotoException('This image could not be opened.');
      }

      final oriented = img.bakeOrientation(decoded);

      final square = img
          .copyResizeCropSquare(
            oriented,
            size: outputSize,
            interpolation: img.Interpolation.linear,
          )
          .convert(format: img.Format.uint8, numChannels: 4);

      // Copy pixels into a new image without source metadata.
      final clean = img.Image(
        width: outputSize,
        height: outputSize,
        numChannels: 3,
      );

      // Flatten transparent areas onto a neutral white background.
      for (var y = 0; y < outputSize; y++) {
        for (var x = 0; x < outputSize; x++) {
          final pixel = square.getPixel(x, y);
          final alpha = pixel.a / 255.0;

          int flatten(num channel) =>
              (channel * alpha + 255 * (1 - alpha)).round();

          clean.setPixelRgb(
            x,
            y,
            flatten(pixel.r),
            flatten(pixel.g),
            flatten(pixel.b),
          );
        }
      }

      final limit = menuThumbnail ? maxMenuPhotoBytes : maxOutputBytes;
      for (final quality in [
        85,
        75,
        65,
        55,
        45,
        if (menuThumbnail) ...[35, 25, 15],
      ]) {
        final encoded = img.encodeJpg(clean, quality: quality);

        if (encoded.length <= limit) {
          return Uint8List.fromList(encoded);
        }
      }

      throw const ProfilePhotoException(
        'Could not compress this image. Choose another photo.',
      );
    } on ProfilePhotoException {
      rethrow;
    } catch (_) {
      throw const ProfilePhotoException('Invalid or unsupported image.');
    }
  }
}
