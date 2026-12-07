class PlaylistConversionResult {
  const PlaylistConversionResult({
    required this.title,
    required this.tracks,
    this.coverUrl,
    this.spotifyUrl,
  });

  final String title;
  final List<PlaylistTrack> tracks;
  final Uri? coverUrl;
  final Uri? spotifyUrl;
}

class PlaylistTrack {
  const PlaylistTrack({
    required this.title,
    required this.artist,
    this.coverUrl,
  });

  final String title;
  final String artist;
  final Uri? coverUrl;
}
