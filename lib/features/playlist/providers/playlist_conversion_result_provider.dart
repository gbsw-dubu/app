import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../models/conversion_job.dart';
import '../models/playlist_conversion_result.dart';
import '../services/playlist_conversion_service.dart';

final playlistConversionServiceProvider = Provider<PlaylistConversionService>(
  (ref) => PlaylistConversionService(ref.watch(dioProvider)),
);

/// Creates one conversion job for the video and polls it until it finishes.
///
/// Each value is the job as the backend reported it, so the progress screen can
/// show the real status text. `pollAfterMs` comes from the server: no interval
/// is invented locally.
///
/// Retries are disabled: without this Riverpod 3 silently retries a failed
/// stream in the background, so the user would sit on a loading screen instead
/// of seeing the backend's error message.
final playlistConversionJobProvider = StreamProvider.autoDispose
    .family<ConversionJob, Uri>((ref, videoUrl) async* {
      final service = ref.watch(playlistConversionServiceProvider);
      var disposed = false;
      ref.onDispose(() => disposed = true);

      var job = await service.createConversion(videoUrl);
      yield _requireRealJob(job);

      while (!job.isTerminal && job.status != ConversionStatus.unknown) {
        final delay = Duration(milliseconds: job.pollAfterMs ?? 2000);
        await Future<void>.delayed(delay);
        if (disposed) return;

        job = await service.fetchConversion(job.conversionId);
        if (disposed) return;
        yield _requireRealJob(job);
      }
    }, retry: (_, _) => null);

/// The completed result for the active video.
///
/// Completes only when the backend reports `COMPLETED`, so the progress screen
/// never navigates to a partial result. A failed job throws
/// [PlaylistConversionException] carrying the backend error message.
final playlistConversionResultProvider = FutureProvider.autoDispose
    .family<PlaylistConversionResult?, Uri>((ref, videoUrl) async {
      final job = await ref.watch(
        playlistConversionJobProvider(videoUrl).future,
      );

      if (job.status == ConversionStatus.completed) return job.toResult();

      throw PlaylistConversionException(
        code: job.error?.code ?? 'INTERNAL_ERROR',
        message: job.error?.message ?? '변환을 끝내지 못했어요. 다시 시도해 주세요.',
        retryable: job.error?.retryable ?? true,
      );
    }, retry: (_, _) => null);

ConversionJob _requireRealJob(ConversionJob job) {
  if (job.isMock) {
    throw const PlaylistConversionException(
      code: 'MOCK_BACKEND',
      message: '서버에서 실제 YouTube·Spotify 변환을 사용할 수 없어요.',
    );
  }
  return job;
}
