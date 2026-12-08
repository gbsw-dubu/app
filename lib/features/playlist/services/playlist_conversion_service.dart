import 'package:dio/dio.dart';

import '../models/conversion_job.dart';

/// Failure raised while talking to the conversion API.
///
/// Carries the API error code when the backend answered with a JSON error body,
/// and a message that is safe to show to the user.
class PlaylistConversionException implements Exception {
  const PlaylistConversionException({
    required this.code,
    required this.message,
    this.retryable = false,
    this.retryAfter,
  });

  final String code;
  final String message;
  final bool retryable;
  final Duration? retryAfter;

  @override
  String toString() => 'PlaylistConversionException($code): $message';
}

/// Talks to the dubu backend (`/api/v1/conversions`).
///
/// The backend owns YouTube analysis, track parsing, Spotify matching and
/// playlist creation. This service only creates a job and polls its state.
class PlaylistConversionService {
  PlaylistConversionService(this._dio);

  static const createPath = 'api/v1/conversions';

  final Dio _dio;

  /// Requests a conversion. The backend answers 202 for a new job and 200 when
  /// an existing completed job is returned.
  Future<ConversionJob> createConversion(Uri videoUrl) async {
    return _execute(() async {
      final response = await _dio.post<Object?>(
        createPath,
        data: {'youtubeUrl': videoUrl.toString()},
      );
      return _parseJob(response.data);
    });
  }

  Future<ConversionJob> fetchConversion(String conversionId) async {
    return _execute(() async {
      final response = await _dio.get<Object?>('$createPath/$conversionId');
      return _parseJob(response.data);
    });
  }

  Future<ConversionJob> _execute(
    Future<ConversionJob> Function() request,
  ) async {
    try {
      return await request();
    } on DioException catch (error) {
      throw _toException(error);
    } on FormatException {
      throw const PlaylistConversionException(
        code: 'INVALID_RESPONSE',
        message: '서버 응답을 이해하지 못했어요. 잠시 후 다시 시도해 주세요.',
        retryable: true,
      );
    }
  }

  PlaylistConversionException _toException(DioException error) {
    final status = error.response?.statusCode;
    final body = error.response?.data;

    if (body is Map) {
      final errorBody = body['error'];
      if (errorBody is Map) {
        final code = _string(errorBody['code']) ?? 'UNKNOWN';
        final message = _string(errorBody['message']);
        final retryAfterSec = _int(
          (errorBody['details'] as Map?)?['retryAfterSec'],
        );
        if (message != null) {
          return PlaylistConversionException(
            code: code,
            message: message,
            retryable: code != 'INVALID_REQUEST',
            retryAfter: retryAfterSec == null
                ? null
                : Duration(seconds: retryAfterSec),
          );
        }
      }
    }

    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => const PlaylistConversionException(
        code: 'TIMEOUT',
        message: '서버 응답이 느려요. 잠시 후 다시 시도해 주세요.',
        retryable: true,
      ),
      DioExceptionType.connectionError => const PlaylistConversionException(
        code: 'NETWORK_ERROR',
        message: '네트워크에 연결할 수 없어요. 연결을 확인해 주세요.',
        retryable: true,
      ),
      _ when status == 404 => const PlaylistConversionException(
        code: 'CONVERSION_NOT_FOUND',
        message: '변환 작업을 찾을 수 없습니다.',
      ),
      _ when status != null && status >= 500 =>
        const PlaylistConversionException(
          code: 'SERVER_ERROR',
          message: '서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요.',
          retryable: true,
        ),
      _ => const PlaylistConversionException(
        code: 'NETWORK_ERROR',
        message: '변환 요청을 보내지 못했어요. 다시 시도해 주세요.',
        retryable: true,
      ),
    };
  }

  static ConversionJob _parseJob(Object? data) {
    final map = _map(data);
    if (map == null) {
      throw const FormatException('Conversion response is not an object');
    }

    final conversionId = _string(map['conversionId']);
    if (conversionId == null) {
      throw const FormatException('Conversion response has no conversionId');
    }

    final video = _map(map['video']);
    final playlist = _map(map['playlist']);
    final progress = _map(map['progress']);
    final error = _map(map['error']);
    final tracks = _list(map['tracks']);

    final totalTracks = _int(progress?['totalTracks']);
    final processedTracks = _int(progress?['processedTracks']);

    return ConversionJob(
      conversionId: conversionId,
      status: ConversionStatus.fromWire(map['status']),
      isMock: map['mock'] == true,
      videoTitle: _string(video?['title']),
      channelTitle: _string(video?['channelTitle']),
      thumbnailUrl: _httpsUri(video?['thumbnailUrl']),
      playlistName: _string(playlist?['name']),
      playlistUrl: _spotifyPlaylistUri(playlist?['url']),
      playlistTrackCount: _int(playlist?['trackCount']),
      processedTracks: processedTracks,
      totalTracks: totalTracks,
      tracks: [for (final track in tracks) _parseTrack(track)],
      error: error == null
          ? null
          : ConversionError(
              code: _string(error['code']) ?? 'INTERNAL_ERROR',
              message: _string(error['message']) ?? '변환에 실패했어요.',
              retryable: error['retryable'] == true,
            ),
      pollAfterMs: _int(map['pollAfterMs']),
    );
  }

  static ConversionTrack _parseTrack(Object? data) {
    final map = _map(data);
    if (map == null) {
      throw const FormatException('Track is not an object');
    }
    final title = _string(map['title']);
    if (title == null) {
      throw const FormatException('Track has no title');
    }
    final spotify = _map(map['spotify']);

    return ConversionTrack(
      position: _int(map['position']) ?? 0,
      rawText: _string(map['rawText']) ?? title,
      title: title,
      artist: _string(map['artist']),
      startSec: _int(map['startSec']),
      matchStatus: TrackMatchStatus.fromWire(map['matchStatus']),
      spotify: spotify == null
          ? null
          : SpotifyTrack(
              trackId: _string(spotify['trackId']) ?? '',
              uri: _string(spotify['uri']) ?? '',
              title: _string(spotify['title']) ?? title,
              artists: [
                for (final artist in _list(spotify['artists']))
                  if (artist is String && artist.trim().isNotEmpty) artist,
              ],
              url: _httpsUri(spotify['url']),
            ),
    );
  }

  static Map<Object?, Object?>? _map(Object? value) {
    return value is Map ? value : null;
  }

  static List<Object?> _list(Object? value) {
    return value is List ? value : const [];
  }

  static String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _int(Object? value) {
    return switch (value) {
      int number => number,
      num number => number.round(),
      String text => int.tryParse(text),
      _ => null,
    };
  }

  /// Accepts an absolute HTTPS URL without embedded credentials.
  static Uri? _httpsUri(Object? value) {
    final text = _string(value);
    final uri = text == null ? null : Uri.tryParse(text);
    if (uri == null ||
        !uri.isScheme('https') ||
        uri.authority.contains('@') ||
        uri.hasFragment) {
      return null;
    }
    return uri.host.isEmpty ? null : uri;
  }

  /// The result screen only opens real Spotify playlist links.
  static Uri? _spotifyPlaylistUri(Object? value) {
    final uri = _httpsUri(value);
    if (uri == null ||
        uri.host != 'open.spotify.com' ||
        uri.pathSegments.length != 2 ||
        uri.pathSegments.first != 'playlist' ||
        uri.pathSegments.last.isEmpty) {
      return null;
    }
    return uri;
  }
}
