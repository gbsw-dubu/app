import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class YouTubeVideoPreview {
  const YouTubeVideoPreview({this.title, this.thumbnailUrl});

  final String? title;
  final Uri? thumbnailUrl;
}

final youtubePreviewDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 4),
      followRedirects: false,
    ),
  );
  ref.onDispose(() => dio.close(force: true));
  return dio;
});

final youtubeVideoPreviewProvider = FutureProvider.autoDispose
    .family<YouTubeVideoPreview, String>((ref, videoId) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);

      final watchUrl = Uri.https('www.youtube.com', '/watch', {'v': videoId});
      final endpoint = Uri.https('www.youtube.com', '/oembed', {
        'url': watchUrl.toString(),
        'format': 'json',
      });
      final response = await ref
          .watch(youtubePreviewDioProvider)
          .getUri<Object?>(endpoint, cancelToken: cancelToken);
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Invalid YouTube preview response');
      }

      final title = switch (data['title']) {
        String value when value.trim().isNotEmpty => value.trim(),
        _ => null,
      };
      final thumbnailUrl = _thumbnailUrl(data['thumbnail_url']);
      if (title == null && thumbnailUrl == null) {
        throw const FormatException(
          'YouTube preview has no title or thumbnail',
        );
      }
      return YouTubeVideoPreview(title: title, thumbnailUrl: thumbnailUrl);
    }, retry: (_, _) => null);

Uri? _thumbnailUrl(Object? value) {
  if (value is! String) return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !uri.isScheme('https') ||
      uri.authority.contains('@') ||
      uri.hasPort ||
      !const {'i.ytimg.com', 'img.youtube.com'}.contains(uri.host)) {
    return null;
  }
  return uri;
}
