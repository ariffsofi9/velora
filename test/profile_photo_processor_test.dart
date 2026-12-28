import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:velora/services/profile_photo_processor.dart';

void main() {
  const processor = ProfilePhotoProcessor();

  final source = img.Image(width: 640, height: 480);

  void expectValidThumbnail(Uint8List output) {
    expect(
      output.length,
      lessThanOrEqualTo(ProfilePhotoProcessor.maxOutputBytes),
    );

    final decoded = img.decodeJpg(output);

    expect(decoded, isNotNull);
    expect(decoded!.width, 256);
    expect(decoded.height, 256);
  }

  test('processes JPEG into bounded square thumbnail', () {
    final output = processor.process(img.encodeJpg(source));
    expectValidThumbnail(output);
  });

  test('processes PNG into bounded square thumbnail', () {
    final output = processor.process(img.encodePng(source));
    expectValidThumbnail(output);
  });

  test('Menu photo uses the private thumbnail limit and strips metadata', () {
    final detailed = img.Image(width: 256, height: 256);
    var sample = 1;
    for (final pixel in detailed) {
      sample = (sample * 1664525 + 1013904223) & 0xffffffff;
      pixel.setRgb(sample & 255, (sample >> 8) & 255, (sample >> 16) & 255);
    }
    final output = processor.process(
      img.encodePng(detailed),
      menuThumbnail: true,
    );
    expectValidThumbnail(output);
    expect(
      output.length,
      lessThanOrEqualTo(ProfilePhotoProcessor.maxMenuPhotoBytes),
    );
    expect(img.decodeJpg(output)!.exif.isEmpty, isTrue);
  });

  test('processes static WebP', () {
    final bytes = base64Decode(
      'UklGRh4AAABXRUJQVlA4TBEAAAAvC8ABAAdQqOJVpv+BiOh/AAA=',
    );

    expectValidThumbnail(processor.process(bytes));
  });

  test('rejects animated WebP', () {
    final bytes = base64Decode(
      'UklGRoQAAABXRUJQVlA4WAoAAAACAAAABwAABwAAQU5JTQYAAAAAAAAAAABBTk1GKAAAAAAAAAAAAAcAAAcAAGQAAAJWUDhMDwAAAC8HwAEABxD9j/4HIqL/AQBBTk1GKAAAAAAAAAAAAAcAAAcAAGQAAABWUDhMDwAAAC8HwAEABxDR//4HIqL/AQA=',
    );

    expect(
      () => processor.process(bytes),
      throwsA(
        isA<ProfilePhotoException>().having(
          (error) => error.message,
          'message',
          'Animated images are not supported.',
        ),
      ),
    );
  });

  test('rejects empty files', () {
    expect(
      () => processor.process(Uint8List(0)),
      throwsA(isA<ProfilePhotoException>()),
    );
  });

  test('rejects oversized files', () {
    expect(
      () =>
          processor.process(Uint8List(ProfilePhotoProcessor.maxInputBytes + 1)),
      throwsA(isA<ProfilePhotoException>()),
    );
  });

  test('rejects invalid image content', () {
    expect(
      () => processor.process(Uint8List.fromList([1, 2, 3, 4, 5])),
      throwsA(isA<ProfilePhotoException>()),
    );
  });

  test('rejects unsupported GIF format', () {
    expect(
      () => processor.process(img.encodeGif(source)),
      throwsA(isA<ProfilePhotoException>()),
    );
  });

  test('rejects excessive image dimensions', () {
    final oversized = img.Image(
      width: ProfilePhotoProcessor.maxDimension + 1,
      height: 1,
    );

    expect(
      () => processor.process(img.encodePng(oversized)),
      throwsA(isA<ProfilePhotoException>()),
    );
  });

  test('rejects SVG content', () {
    final bytes = Uint8List.fromList(
      utf8.encode('<svg xmlns="http://www.w3.org/2000/svg"/>'),
    );

    expect(
      () => processor.process(bytes),
      throwsA(isA<ProfilePhotoException>()),
    );
  });

  test('flattens transparent PNG onto white', () {
    final transparent = img.Image(width: 32, height: 32, numChannels: 4);

    final output = processor.process(img.encodePng(transparent));

    final decoded = img.decodeJpg(output)!;
    final pixel = decoded.getPixel(128, 128);

    expect(pixel.r, greaterThan(245));
    expect(pixel.g, greaterThan(245));
    expect(pixel.b, greaterThan(245));
  });
}
