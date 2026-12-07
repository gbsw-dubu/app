const _youtubeHosts = {
  'youtube.com',
  'www.youtube.com',
  'm.youtube.com',
  'music.youtube.com',
};

final _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

Uri? parseYouTubeVideoLink(String text) {
  final uri = Uri.tryParse(text.trim());
  return uri != null && youTubeVideoId(uri) != null ? uri : null;
}

String? youTubeVideoId(Uri uri) {
  if (!(uri.isScheme('https') || uri.isScheme('http')) ||
      uri.authority.contains('@') ||
      uri.hasPort) {
    return null;
  }

  final segments = uri.pathSegments;
  final String? videoId;
  if (uri.host == 'youtu.be' && segments.length == 1) {
    videoId = segments.single;
  } else if (_youtubeHosts.contains(uri.host)) {
    videoId = switch (segments) {
      ['watch'] => uri.queryParameters['v'],
      ['shorts' || 'live' || 'embed', final id] => id,
      _ => null,
    };
  } else {
    return null;
  }

  if (videoId == null || !_videoIdPattern.hasMatch(videoId)) return null;
  return videoId;
}
