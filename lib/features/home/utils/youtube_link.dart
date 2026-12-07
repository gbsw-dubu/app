const _youtubeHosts = {
  'youtube.com',
  'www.youtube.com',
  'm.youtube.com',
  'music.youtube.com',
};

final _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]+$');

Uri? parseYouTubeVideoLink(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null ||
      !(uri.isScheme('https') || uri.isScheme('http')) ||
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
  return uri;
}
