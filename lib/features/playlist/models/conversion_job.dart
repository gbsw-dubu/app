import 'playlist_conversion_result.dart';

/// Conversion status values the backend reports (`GET /api/v1/conversions/{id}`).
enum ConversionStatus {
  queued('QUEUED'),
  fetchingYoutube('FETCHING_YOUTUBE'),
  parsing('PARSING'),
  recognizing('RECOGNIZING'),
  matching('MATCHING'),
  creatingPlaylist('CREATING_PLAYLIST'),
  completed('COMPLETED'),
  failed('FAILED'),
  unknown('UNKNOWN');

  const ConversionStatus(this.wireValue);

  final String wireValue;

  bool get isTerminal => this == completed || this == failed;

  static ConversionStatus fromWire(Object? value) {
    return values.firstWhere(
      (status) => status.wireValue == value,
      orElse: () => unknown,
    );
  }
}

/// Whether a parsed track was matched to Spotify.
enum TrackMatchStatus {
  pending,
  matched,
  notFound,
  unknown;

  static TrackMatchStatus fromWire(Object? value) => switch (value) {
    'MATCHED' => matched,
    'NOT_FOUND' => notFound,
    'PENDING' => pending,
    _ => unknown,
  };
}

/// A Spotify track the backend matched to a parsed track.
class SpotifyTrack {
  const SpotifyTrack({
    required this.trackId,
    required this.uri,
    required this.title,
    required this.artists,
    this.url,
  });

  final String trackId;
  final String uri;
  final String title;
  final List<String> artists;
  final Uri? url;
}

/// One track of the source video and its Spotify match, if any.
class ConversionTrack {
  const ConversionTrack({
    required this.position,
    required this.rawText,
    required this.title,
    this.artist,
    this.startSec,
    this.matchStatus = TrackMatchStatus.unknown,
    this.spotify,
  });

  final int position;
  final String rawText;
  final String title;
  final String? artist;
  final int? startSec;
  final TrackMatchStatus matchStatus;
  final SpotifyTrack? spotify;
}

/// Error body from the API (`{ "error": { code, message, retryable? } }`).
class ConversionError {
  const ConversionError({
    required this.code,
    required this.message,
    this.retryable = false,
  });

  final String code;
  final String message;
  final bool retryable;
}

/// A single conversion job as returned by the backend.
class ConversionJob {
  const ConversionJob({
    required this.conversionId,
    required this.status,
    this.isMock = false,
    this.videoTitle,
    this.channelTitle,
    this.thumbnailUrl,
    this.playlistName,
    this.playlistUrl,
    this.playlistTrackCount,
    this.processedTracks,
    this.totalTracks,
    this.tracks = const [],
    this.error,
    this.pollAfterMs,
  });

  final String conversionId;
  final ConversionStatus status;
  final bool isMock;
  final String? videoTitle;
  final String? channelTitle;
  final Uri? thumbnailUrl;
  final String? playlistName;
  final Uri? playlistUrl;
  final int? playlistTrackCount;

  /// Only present while the backend reports real matching progress.
  final int? processedTracks;
  final int? totalTracks;

  final List<ConversionTrack> tracks;
  final ConversionError? error;

  /// How long to wait before polling again. Null when the job is terminal.
  final int? pollAfterMs;

  bool get isTerminal => status.isTerminal;

  /// Progress fraction in 0..1, only when the backend reported real counts.
  double? get progress {
    final processed = processedTracks;
    final total = totalTracks;
    if (processed == null || total == null || total <= 0) return null;
    return (processed / total).clamp(0.0, 1.0);
  }

  /// Maps the completed job to the result the UI renders.
  ///
  /// Only tracks that made it into the Spotify playlist are listed, so the
  /// count shown in the app matches the playlist the user opens. Parsed tracks
  /// that matched nothing are left out rather than presented as playlist items.
  PlaylistConversionResult toResult() {
    final playable = [
      for (final track in tracks)
        if (track.spotify != null) track,
    ];
    final visible = playable.isEmpty ? tracks : playable;

    return PlaylistConversionResult(
      title: playlistName ?? videoTitle ?? '플레이리스트',
      coverUrl: thumbnailUrl,
      spotifyUrl: playlistUrl,
      tracks: [
        for (final track in visible)
          PlaylistTrack(
            title: track.title,
            artist: _artistsOf(track),
            coverUrl: null,
          ),
      ],
    );
  }

  static String _artistsOf(ConversionTrack track) {
    final artists = track.spotify?.artists;
    if (artists != null && artists.isNotEmpty) return artists.join(', ');
    final artist = track.artist;
    if (artist != null && artist.trim().isNotEmpty) return artist;
    return '아티스트 정보 없음';
  }
}
