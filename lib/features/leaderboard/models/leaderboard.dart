import 'dart:convert';

enum LeaderboardPeriod {
  day('오늘'),
  week('이번 주'),
  month('이번 달');

  const LeaderboardPeriod(this.label);

  final String label;
}

class RankedPlaylist {
  const RankedPlaylist({
    required this.rank,
    required this.name,
    this.videoId,
    this.channel,
    this.thumbnail,
  });

  factory RankedPlaylist.fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('Expected a leaderboard entry.');
    }
    final rank = json['rank'];
    final video = json['video'];
    final playlist = json['playlist'];
    if (rank is! int ||
        rank < 1 ||
        rank > 20 ||
        video is! Map ||
        playlist is! Map) {
      throw const FormatException('Invalid leaderboard entry.');
    }

    final rawThumbnail = _text(video['thumbnailUrl']);
    final thumbnail = rawThumbnail == null ? null : Uri.tryParse(rawThumbnail);
    return RankedPlaylist(
      rank: rank,
      videoId: _text(video['videoId']),
      name: _text(playlist['name']) ?? _text(video['title']) ?? '플레이리스트',
      channel: _text(video['channelTitle']),
      thumbnail:
          thumbnail != null &&
              thumbnail.isScheme('https') &&
              thumbnail.host.isNotEmpty &&
              !thumbnail.authority.contains('@')
          ? thumbnail
          : null,
    );
  }

  final int rank;
  final String? videoId;
  final String name;
  final String? channel;
  final Uri? thumbnail;

  static String? _text(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }
}

String leaderboardRevision(List<RankedPlaylist> entries) => jsonEncode([
  for (final entry in entries)
    [
      entry.rank,
      entry.videoId,
      entry.name,
      entry.channel,
      entry.thumbnail?.toString(),
    ],
]);
