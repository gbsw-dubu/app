@Tags(['backend'])
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dubu/features/playlist/models/conversion_job.dart';
import 'package:dubu/features/playlist/services/playlist_conversion_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// End-to-end checks against a locally running backend.
///
/// Start it with `cd ~/StudioProjects/dubu-backend && npm run dev`, then run
/// `flutter test test/backend_live_test.dart`. When nothing is listening the
/// suite skips instead of failing, so `flutter test` stays usable offline.
const _baseUrl = 'http://localhost:3000/';

void main() {
  // flutter_test installs an HTTP override that fakes every request; drop it so
  // these tests hit the real server.
  HttpOverrides.global = null;

  final dio = Dio(
    BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  final service = PlaylistConversionService(dio);

  late bool reachable;

  setUpAll(() async {
    try {
      final response = await dio.get<Object?>('api/v1/health');
      reachable = response.statusCode == 200;
    } on DioException {
      reachable = false;
    }
    if (!reachable) {
      // ignore: avoid_print
      print('backend not reachable at $_baseUrl — skipping live tests');
    }
  });

  tearDownAll(dio.close);

  test('health reports the database is up', () async {
    if (!reachable) return;
    final response = await dio.get<Object?>('api/v1/health');
    expect(response.statusCode, 200);
    expect(response.data, {'status': 'ok', 'database': 'up'});
  });

  test('a copied YouTube URL becomes a completed playlist', () async {
    if (!reachable) return;

    final created = await service.createConversion(
      Uri.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
    );
    expect(created.conversionId, isNotEmpty);
    expect(
      created.status,
      anyOf(ConversionStatus.queued, ConversionStatus.completed),
    );
    expect(created.isTerminal, created.status == ConversionStatus.completed);

    final job = await _poll(service, created.conversionId);
    expect(job.status, ConversionStatus.completed, reason: job.error?.message);
    expect(job.playlistUrl, isNotNull);
    expect(job.playlistUrl!.host, 'open.spotify.com');
    expect(job.playlistTrackCount, greaterThan(0));
    expect(job.tracks, isNotEmpty);

    final result = job.toResult();
    expect(result.title, isNotEmpty);
    expect(result.tracks, hasLength(job.playlistTrackCount));
    expect(result.spotifyUrl, job.playlistUrl);
    expect(
      job.tracks.where((track) => track.matchStatus == TrackMatchStatus.matched),
      isNotEmpty,
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('requesting the same video reuses the finished job', () async {
    if (!reachable) return;

    final first = await service.createConversion(
      Uri.parse('https://youtu.be/dQw4w9WgXcQ'),
    );
    final second = await service.createConversion(
      Uri.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=42'),
    );

    expect(second.conversionId, first.conversionId);
    if (first.isTerminal) expect(second.status, ConversionStatus.completed);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('an unsupported URL reports INVALID_YOUTUBE_URL', () async {
    if (!reachable) return;

    await expectLater(
      service.createConversion(Uri.parse('https://example.com/not-youtube')),
      throwsA(
        isA<PlaylistConversionException>()
            .having((e) => e.code, 'code', 'INVALID_YOUTUBE_URL')
            .having((e) => e.retryable, 'retryable', isTrue),
      ),
    );
  });

  test('a playlist URL reports UNSUPPORTED_URL', () async {
    if (!reachable) return;

    await expectLater(
      service.createConversion(
        Uri.parse('https://www.youtube.com/playlist?list=PL123'),
      ),
      throwsA(
        isA<PlaylistConversionException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_URL',
        ),
      ),
    );
  });

  test('an unavailable video ends in VIDEO_UNAVAILABLE', () async {
    if (!reachable) return;

    final created = await service.createConversion(
      Uri.parse('https://www.youtube.com/watch?v=gone0000001'),
    );
    final job = await _poll(service, created.conversionId);

    expect(job.status, ConversionStatus.failed);
    expect(job.error?.code, 'VIDEO_UNAVAILABLE');
    expect(job.error?.retryable, isFalse);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('an unknown conversion id reports CONVERSION_NOT_FOUND', () async {
    if (!reachable) return;

    await expectLater(
      service.fetchConversion('00000000-0000-4000-8000-000000000000'),
      throwsA(
        isA<PlaylistConversionException>().having(
          (e) => e.code,
          'code',
          'CONVERSION_NOT_FOUND',
        ),
      ),
    );
  });
}

Future<ConversionJob> _poll(
  PlaylistConversionService service,
  String conversionId,
) async {
  var job = await service.fetchConversion(conversionId);
  final deadline = DateTime.now().add(const Duration(seconds: 90));

  while (!job.isTerminal) {
    if (DateTime.now().isAfter(deadline)) {
      fail('conversion $conversionId did not finish: ${job.status.wireValue}');
    }
    await Future<void>.delayed(
      Duration(milliseconds: job.pollAfterMs ?? 2000),
    );
    job = await service.fetchConversion(conversionId);
  }
  return job;
}
