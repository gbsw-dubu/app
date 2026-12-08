import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dubu/features/playlist/models/conversion_job.dart';
import 'package:dubu/features/playlist/providers/playlist_conversion_result_provider.dart';
import 'package:dubu/features/playlist/services/playlist_conversion_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serves canned responses without touching the network.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

PlaylistConversionService _service(_FakeAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid/'));
  dio.httpClientAdapter = adapter;
  return PlaylistConversionService(dio);
}

/// The backend's completed response, copied field-for-field from a real run.
Map<String, Object?> _completedBody() => {
  'conversionId': '194c6bfc-dc20-45a1-8950-a4b5a1db2788',
  'status': 'COMPLETED',
  'video': {
    'videoId': 'dQw4w9WgXcQ',
    'title': '새벽 감성 플레이리스트',
    'channelTitle': 'playlist channel',
    'thumbnailUrl': 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
  },
  'source': 'DESCRIPTION',
  'progress': null,
  'playlist': {
    'spotifyPlaylistId': 'b6e9a376ffc07eafe5bc8c',
    'url': 'https://open.spotify.com/playlist/b6e9a376ffc07eafe5bc8c',
    'name': '새벽 감성 플레이리스트',
    'trackCount': 7,
  },
  'stats': {'totalTracks': 8, 'matchedTracks': 7, 'unmatchedTracks': 1},
  'tracks': [
    {
      'position': 1,
      'startSec': 0,
      'rawText': '00:00 아이유 - 밤편지',
      'title': '밤편지',
      'artist': '아이유',
      'matchStatus': 'MATCHED',
      'spotify': {
        'trackId': '0d52c97c0c8b68d0bcbf8e',
        'uri': 'spotify:track:0d52c97c0c8b68d0bcbf8e',
        'title': '밤편지',
        'artists': ['아이유'],
        'url': 'https://open.spotify.com/track/0d52c97c0c8b68d0bcbf8e',
      },
    },
    {
      'position': 2,
      'startSec': 1215,
      'rawText': '20:15 미발매 - 아무도 모르는 노래',
      'title': '아무도 모르는 노래',
      'artist': '미발매',
      'matchStatus': 'NOT_FOUND',
      'spotify': null,
    },
  ],
  'error': null,
  'pollAfterMs': null,
  'createdAt': '2026-12-07T08:52:51Z',
  'updatedAt': '2026-12-07T08:52:55Z',
  'completedAt': '2026-12-07T08:52:55Z',
};

void main() {
  test('Mock API results cannot open the playlist result screen', () async {
    final adapter = _FakeAdapter(
      (_) => _json({..._completedBody(), 'mock': true}),
    );
    final container = ProviderContainer.test(
      overrides: [
        playlistConversionServiceProvider.overrideWithValue(_service(adapter)),
      ],
    );
    final url = Uri.parse('https://youtu.be/dQw4w9WgXcQ');
    final result = playlistConversionResultProvider(url);
    final listener = container.listen(result, (_, _) {});
    addTearDown(listener.close);
    await expectLater(
      container.read(result.future),
      throwsA(
        isA<PlaylistConversionException>().having(
          (exception) => exception.code,
          'code',
          'MOCK_BACKEND',
        ),
      ),
    );
    expect(adapter.requests.single.method, 'POST');
  });

  group('createConversion', () {
    test('posts the copied URL and parses the 202 response', () async {
      final adapter = _FakeAdapter(
        (_) => _json({
          'conversionId': 'abc',
          'status': 'QUEUED',
          'cached': false,
          'video': null,
          'source': null,
          'progress': null,
          'playlist': null,
          'stats': null,
          'tracks': <Object?>[],
          'error': null,
          'pollAfterMs': 2000,
          'createdAt': '2026-12-07T08:52:51Z',
          'updatedAt': '2026-12-07T08:52:51Z',
          'completedAt': null,
        }, status: 202),
      );

      final job = await _service(
        adapter,
      ).createConversion(Uri.parse('https://youtu.be/dQw4w9WgXcQ'));

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, 'api/v1/conversions');
      expect(
        (request.data as Map)['youtubeUrl'],
        'https://youtu.be/dQw4w9WgXcQ',
      );
      expect(job.status, ConversionStatus.queued);
      expect(job.pollAfterMs, 2000);
      expect(job.isTerminal, isFalse);
    });

    test('reports the backend error code and message', () async {
      final adapter = _FakeAdapter(
        (_) => _json({
          'error': {
            'code': 'INVALID_YOUTUBE_URL',
            'message': 'URL에서 YouTube 영상 ID를 찾을 수 없습니다.',
            'details': {'field': 'youtubeUrl'},
          },
        }, status: 400),
      );

      await expectLater(
        _service(
          adapter,
        ).createConversion(Uri.parse('https://example.com/video')),
        throwsA(
          isA<PlaylistConversionException>()
              .having((e) => e.code, 'code', 'INVALID_YOUTUBE_URL')
              .having(
                (e) => e.message,
                'message',
                'URL에서 YouTube 영상 ID를 찾을 수 없습니다.',
              ),
        ),
      );
    });

    test('maps a rate limit response to a retryable error', () async {
      final adapter = _FakeAdapter(
        (_) => _json({
          'error': {
            'code': 'RATE_LIMITED',
            'message': '요청이 너무 많습니다. 32초 뒤에 다시 시도해 주세요.',
            'details': {'retryAfterSec': 32},
          },
        }, status: 429),
      );

      await expectLater(
        _service(adapter).createConversion(Uri.parse('https://youtu.be/abc')),
        throwsA(
          isA<PlaylistConversionException>()
              .having((e) => e.code, 'code', 'RATE_LIMITED')
              .having((e) => e.retryable, 'retryable', isTrue)
              .having(
                (e) => e.retryAfter,
                'retryAfter',
                const Duration(seconds: 32),
              ),
        ),
      );
    });

    test('maps a server failure to a retryable error', () async {
      final adapter = _FakeAdapter((_) => ResponseBody.fromString('', 500));

      await expectLater(
        _service(adapter).createConversion(Uri.parse('https://youtu.be/abc')),
        throwsA(
          isA<PlaylistConversionException>()
              .having((e) => e.code, 'code', 'SERVER_ERROR')
              .having((e) => e.retryable, 'retryable', isTrue),
        ),
      );
    });

    test('maps a connection failure to a network error', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid/'));
      dio.httpClientAdapter = _ThrowingAdapter();
      final service = PlaylistConversionService(dio);

      await expectLater(
        service.createConversion(Uri.parse('https://youtu.be/abc')),
        throwsA(
          isA<PlaylistConversionException>().having(
            (e) => e.code,
            'code',
            'NETWORK_ERROR',
          ),
        ),
      );
    });

    test('rejects a malformed success body instead of crashing', () async {
      final adapter = _FakeAdapter((_) => _json({'unexpected': true}));

      await expectLater(
        _service(adapter).createConversion(Uri.parse('https://youtu.be/abc')),
        throwsA(
          isA<PlaylistConversionException>().having(
            (e) => e.code,
            'code',
            'INVALID_RESPONSE',
          ),
        ),
      );
    });
  });

  group('fetchConversion', () {
    test('parses the completed job into playlist data', () async {
      final adapter = _FakeAdapter((_) => _json(_completedBody()));

      final job = await _service(
        adapter,
      ).fetchConversion('194c6bfc-dc20-45a1-8950-a4b5a1db2788');

      expect(adapter.requests.single.path, contains('194c6bfc'));
      expect(job.status, ConversionStatus.completed);
      expect(job.isTerminal, isTrue);
      expect(job.playlistName, '새벽 감성 플레이리스트');
      expect(
        job.playlistUrl,
        Uri.parse('https://open.spotify.com/playlist/b6e9a376ffc07eafe5bc8c'),
      );
      expect(job.playlistTrackCount, 7);
      expect(
        job.progress,
        isNull,
        reason: 'progress is only sent while MATCHING',
      );
      expect(job.tracks, hasLength(2));
      expect(job.tracks.first.matchStatus, TrackMatchStatus.matched);
      expect(job.tracks.last.matchStatus, TrackMatchStatus.notFound);

      final result = job.toResult();
      expect(result.title, '새벽 감성 플레이리스트');
      expect(
        result.tracks,
        hasLength(1),
        reason: 'only tracks added to the Spotify playlist are listed',
      );
      expect(result.tracks.first.title, '밤편지');
      expect(result.tracks.first.artist, '아이유');
      expect(result.spotifyUrl, job.playlistUrl);
    });

    test('keeps parsed tracks when nothing matched Spotify', () async {
      final body = _completedBody();
      body['playlist'] = null;
      body['tracks'] = [
        {
          'position': 1,
          'startSec': 0,
          'rawText': '미발매 - 어떤 노래',
          'title': '어떤 노래',
          'artist': '미발매',
          'matchStatus': 'NOT_FOUND',
          'spotify': null,
        },
      ];

      final job = await _service(
        _FakeAdapter((_) => _json(body)),
      ).fetchConversion('abc');

      final result = job.toResult();
      expect(result.tracks, hasLength(1));
      expect(result.tracks.single.artist, '미발매');
      expect(result.spotifyUrl, isNull);
    });

    test('reads real matching progress when the backend sends it', () async {
      final body = _completedBody()
        ..['status'] = 'MATCHING'
        ..['progress'] = {'processedTracks': 3, 'totalTracks': 8}
        ..['playlist'] = null
        ..['pollAfterMs'] = 2000;
      final adapter = _FakeAdapter((_) => _json(body));

      final job = await _service(adapter).fetchConversion('abc');

      expect(job.status, ConversionStatus.matching);
      expect(job.progress, closeTo(3 / 8, 1e-9));
      expect(job.isTerminal, isFalse);
    });

    test('exposes a failed job error', () async {
      final adapter = _FakeAdapter(
        (_) => _json({
          'conversionId': 'e6f5d958-1982-426f-87a2-78144999d482',
          'status': 'FAILED',
          'video': null,
          'source': null,
          'progress': null,
          'playlist': null,
          'stats': null,
          'tracks': <Object?>[],
          'error': {
            'code': 'VIDEO_UNAVAILABLE',
            'message': '삭제되었거나 비공개인 영상입니다.',
            'retryable': false,
          },
          'pollAfterMs': null,
          'createdAt': '2026-12-07T08:53:20Z',
          'updatedAt': '2026-12-07T08:53:21Z',
          'completedAt': '2026-12-07T08:53:21Z',
        }),
      );

      final job = await _service(adapter).fetchConversion('abc');

      expect(job.status, ConversionStatus.failed);
      expect(job.error?.code, 'VIDEO_UNAVAILABLE');
      expect(job.error?.retryable, isFalse);
    });

    test('maps 404 to CONVERSION_NOT_FOUND', () async {
      final adapter = _FakeAdapter(
        (_) => _json({
          'error': {
            'code': 'CONVERSION_NOT_FOUND',
            'message': '변환 작업을 찾을 수 없습니다.',
          },
        }, status: 404),
      );

      await expectLater(
        _service(adapter).fetchConversion('missing'),
        throwsA(
          isA<PlaylistConversionException>().having(
            (e) => e.code,
            'code',
            'CONVERSION_NOT_FOUND',
          ),
        ),
      );
    });
  });

  group('parsing guards', () {
    test('drops untrusted or non-Spotify playlist URLs', () async {
      for (final url in [
        'http://open.spotify.com/playlist/abc',
        'https://evil.example.com/playlist/abc',
        'https://open.spotify.com/track/abc',
        'https://user@open.spotify.com/playlist/abc',
        'javascript:alert(1)',
      ]) {
        final body = _completedBody();
        body['playlist'] = {
          'spotifyPlaylistId': 'abc',
          'url': url,
          'name': 'x',
          'trackCount': 1,
        };
        final job = await _service(
          _FakeAdapter((_) => _json(body)),
        ).fetchConversion('abc');
        expect(job.playlistUrl, isNull, reason: 'must reject $url');
      }
    });

    test('keeps a job readable when optional fields are missing', () async {
      final job = await _service(
        _FakeAdapter((_) => _json({'conversionId': 'abc', 'status': 'QUEUED'})),
      ).fetchConversion('abc');

      expect(job.status, ConversionStatus.queued);
      expect(job.videoTitle, isNull);
      expect(job.tracks, isEmpty);
      expect(job.error, isNull);
    });
  });
}

class _ThrowingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'no network',
    );
  }

  @override
  void close({bool force = false}) {}
}
