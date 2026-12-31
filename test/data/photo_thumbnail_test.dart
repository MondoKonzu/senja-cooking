import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:senja/data/photo_thumbnail.dart';

void main() {
  Uint8List jpeg(int w, int h) =>
      img.encodeJpg(img.Image(width: w, height: h));

  test('photos shrink to their longer side', () async {
    for (final (w, h, sw, sh) in [
      (1000, 800, 400, 320),
      (600, 1200, 200, 400),
      (300, 200, 300, 200), // already small: kept
    ]) {
      final small = img.decodeJpg((await shrinkPhoto(jpeg(w, h)))!)!;
      expect((small.width, small.height), (sw, sh), reason: '$w×$h');
    }
  });

  test('other bytes are not a photo', () async {
    expect(await shrinkPhoto(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
