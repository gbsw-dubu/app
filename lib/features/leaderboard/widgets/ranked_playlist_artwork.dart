import 'package:flutter/material.dart';

import '../../../shared/widgets/playlist_artwork_placeholder.dart';

class RankedPlaylistArtwork extends StatelessWidget {
  const RankedPlaylistArtwork({
    super.key,
    required this.thumbnail,
    required this.size,
  });

  final Uri? thumbnail;
  final double size;

  @override
  Widget build(BuildContext context) {
    const placeholder = PlaylistArtworkPlaceholder();
    final image = thumbnail;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: size,
        child: image == null
            ? placeholder
            : Image.network(
                image.toString(),
                fit: BoxFit.cover,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                frameBuilder: (context, child, frame, sync) =>
                    frame == null && !sync ? placeholder : child,
                errorBuilder: (_, _, _) => placeholder,
                excludeFromSemantics: true,
              ),
      ),
    );
  }
}
