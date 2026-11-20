import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';

/// A stored recipe photo, decoded at roughly the size it is shown at.
class PhotoImage extends ConsumerWidget {
  const PhotoImage(
    this.path, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  /// Relative to photo storage.
  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(photoStorageProvider).file(path);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Image.file(
      file,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: width == null ? null : (width! * dpr).round(),
      errorBuilder: (context, _, _) => SizedBox(
        width: width,
        height: height,
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Icon(Icons.broken_image_outlined),
        ),
      ),
    );
  }
}
