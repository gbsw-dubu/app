import 'package:dio/dio.dart';
import 'package:dubu/core/utils/youtube_link.dart';
import 'package:dubu/features/playlist/providers/youtube_video_preview_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'The oEmbed request sends a canonical YouTube URL without share parameters',
    () async {
      const id = 'qF2q5yP0uOk';
      final clip = Uri.parse(
        'https://youtu.be/$id?si=sharing-token&t=19#example',
      );
      final provider = youtubeVideoPreviewProvider(youTubeVideoId(clip)!);
      final container = _previewContainer(
        {
          'title': '  Original video title  ',
          'thumbnail_url': 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
        },
        check: (request) {
          expect(request.method, 'GET');
          expect(request.uri.host, 'www.youtube.com');
          expect(request.uri.path, '/oembed');
          expect(request.uri.queryParameters, {
            'url': 'https://www.youtube.com/watch?v=$id',
            'format': 'json',
          });
        },
      );
      container.listen(provider, (_, _) {});

      final preview = await container.read(provider.future);
      expect(preview.title, 'Original video title');
      expect(preview.thumbnailUrl?.host, 'i.ytimg.com');
    },
  );

  test(
    'A missing title and untrusted thumbnail produce a preview error',
    () async {
      final container = _previewContainer({
        'thumbnail_url': 'https://i.ytimg.com.example.org/untrusted.jpg',
      });
      final provider = youtubeVideoPreviewProvider('qF2q5yP0uOk');
      container.listen(provider, (_, _) {});

      await expectLater(container.read(provider.future), throwsFormatException);
    },
  );
}

ProviderContainer _previewContainer(
  Map<String, Object?> data, {
  void Function(RequestOptions)? check,
}) {
  final dio = Dio();
  addTearDown(() => dio.close(force: true));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        check?.call(options);
        handler.resolve(Response(requestOptions: options, data: data));
      },
    ),
  );
  return ProviderContainer.test(
    overrides: [youtubePreviewDioProvider.overrideWithValue(dio)],
  );
}
