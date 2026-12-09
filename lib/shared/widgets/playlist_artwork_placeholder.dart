import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

class PlaylistArtworkPlaceholder extends StatelessWidget {
  const PlaylistArtworkPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppTheme.playlistArtworkBackground,
      child: Center(child: Icon(Icons.music_note, color: Colors.white70)),
    );
  }
}
