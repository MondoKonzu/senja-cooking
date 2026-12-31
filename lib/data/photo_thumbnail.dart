import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A smaller copy of a photo for an animated QR code: at most [maxSide]
/// pixels on its longer side, as a JPEG at [quality], about 25 KB for the
/// defaults. Smaller photos are only re-encoded. Returns null when
/// [bytes] are not an image. Runs in an isolate, off the UI thread.
Future<Uint8List?> shrinkPhoto(Uint8List bytes,
        {int maxSide = 400, int quality = 70}) =>
    Isolate.run(() {
      final image = img.decodeImage(bytes);
      if (image == null) return null;
      final oriented = img.bakeOrientation(image);
      final landscape = oriented.width >= oriented.height;
      final small = (landscape ? oriented.width : oriented.height) <= maxSide
          ? oriented
          : img.copyResize(oriented,
              width: landscape ? maxSide : null,
              height: landscape ? null : maxSide,
              interpolation: img.Interpolation.average);
      return img.encodeJpg(small, quality: quality);
    });
