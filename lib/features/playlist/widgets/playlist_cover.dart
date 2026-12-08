import 'dart:ui' show ImageFilter, TileMode;

import 'package:flutter/material.dart';

class PlaylistCover extends StatelessWidget {
  const PlaylistCover({
    super.key,
    required this.url,
    required this.onError,
    this.cacheWidth,
  });

  final Uri url;
  final ImageErrorWidgetBuilder onError;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    final provider = ResizeImage.resizeIfNeeded(
      cacheWidth,
      null,
      NetworkImage(url.toString()),
    );
    return Image(
      image: provider,
      fit: BoxFit.contain,
      semanticLabel: '원본 영상 썸네일',
      frameBuilder: (context, child, frame, _) {
        if (frame == null) return child;

        final artwork = url.path.endsWith('/hqdefault.jpg')
            ? Center(
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(width: 480, height: 360, child: child),
                  ),
                ),
              )
            : child;

        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 14,
                  sigmaY: 14,
                  tileMode: TileMode.clamp,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(image: provider, fit: BoxFit.cover),
                  ),
                ),
              ),
            ),
            artwork,
          ],
        );
      },
      errorBuilder: onError,
    );
  }
}
