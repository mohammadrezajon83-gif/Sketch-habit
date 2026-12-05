import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/strings/app_strings.dart';
import '../../../services/image_storage_service.dart';

/// Shows a stored image. If the file is missing, a placeholder is shown
/// instead of crashing the app.
class DrawingImage extends StatelessWidget {
  const DrawingImage({
    super.key,
    required this.relativePath,
    this.cacheWidth,
    this.fit = BoxFit.cover,
    this.semanticLabel,
  });

  final String relativePath;
  final int? cacheWidth;
  final BoxFit fit;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ImageStorageService storage = context.read<ImageStorageService>();
    final String path = storage.resolve(relativePath);
    return Image.file(
      File(path),
      fit: fit,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      semanticLabel: semanticLabel,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
        final ColorScheme scheme = Theme.of(context).colorScheme;
        return Container(
          color: scheme.onSurface.withAlpha(20),
          alignment: Alignment.center,
          child: Semantics(
            label: AppStrings.missingImage,
            child: Icon(
              Icons.broken_image_outlined,
              color: scheme.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }
}
