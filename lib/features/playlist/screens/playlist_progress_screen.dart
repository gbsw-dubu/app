import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/adaptive_page.dart';
import '../../../shared/widgets/animated_mascot.dart';
import '../models/conversion_job.dart';
import '../models/playlist_conversion_result.dart';
import '../providers/playlist_conversion_result_provider.dart';
import '../services/playlist_conversion_service.dart';

class PlaylistProgressScreen extends ConsumerWidget {
  const PlaylistProgressScreen({
    super.key,
    required this.videoUrl,
    required this.onBack,
    required this.onComplete,
    this.progress,
    this.status = '변환을 준비하고 있어요.',
  });

  /// Fraction of the job completed, or null until progress is available.
  final double? progress;

  final Uri? videoUrl;
  final VoidCallback onBack;
  final ValueChanged<PlaylistConversionResult> onComplete;
  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = videoUrl;
    ConversionJob? job;
    String? failure;

    if (url != null) {
      ref.listen(playlistConversionResultProvider(url), (_, next) {
        if (ModalRoute.isCurrentOf(context) != true) return;
        if (next case AsyncData(:final value?)) onComplete(value);
      });

      final state = ref.watch(playlistConversionJobProvider(url));
      job = state.value;
      if (state case AsyncError(:final error)) {
        failure = error is PlaylistConversionException
            ? error.message
            : '변환을 시작하지 못했어요. 다시 시도해 주세요.';
      }
      if (job?.error case final apiError?) failure = apiError.message;
    }

    // Only the fraction the backend actually reported is shown; otherwise the
    // bar stays indeterminate instead of inventing a percentage.
    final progress = this.progress ?? job?.progress;
    final gaugeValue = failure != null
        ? 0.0
        : progress != null && progress > 0
        ? progress
        : null;
    final percent = progress == null ? null : '${(progress * 100).round()}%';
    final statusText = failure ?? _statusText(job) ?? status;

    return AdaptivePage(
      builder: (context, layout) => SingleChildScrollView(
        padding: EdgeInsets.only(top: layout.topSpacing(178), bottom: 24),
        child: Center(
          child: SizedBox(
            width: layout.contentWidth,
            child: Column(
              children: [
                AnimatedMascot(
                  child: Image.asset(
                    'assets/playlist/dubu_youtube_spotify.webp',
                    width: layout.artworkSize,
                    height: layout.artworkSize,
                    excludeFromSemantics: true,
                  ),
                ),
                SizedBox(height: layout.short ? 16 : 28),
                Semantics(
                  header: true,
                  child: Text(
                    failure == null ? (percent ?? '변환 대기 중') : '변환 실패',
                    style: AppTheme.playlistProgressLabel,
                    textAlign: TextAlign.center,
                  ),
                ),
                SizedBox(height: layout.short ? 16 : 25),
                ExcludeSemantics(
                  excluding: gaugeValue == null || failure != null,
                  child: LinearProgressIndicator(
                    value: gaugeValue,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(5),
                    trackGap: 0,
                    stopIndicatorRadius: 0,
                    color: AppTheme.playlistConfirmBlue,
                    backgroundColor: AppTheme.playlistProgressTrack,
                    semanticsLabel: '플레이리스트 변환 진행률',
                  ),
                ),
                SizedBox(height: layout.short ? 16 : 26),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    statusText,
                    style: AppTheme.playlistQuestion,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                if (failure != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 48),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onBack,
                    child: const Text('홈으로 돌아가기'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Backend status → the wording the progress screen already uses.
  ///
  /// Returns null when there is no job yet, so the caller keeps its default.
  static String? _statusText(ConversionJob? job) {
    return switch (job?.status) {
      null => null,
      ConversionStatus.queued => '변환을 준비하고 있어요.',
      ConversionStatus.fetchingYoutube => 'YouTube 영상 정보를 확인하고 있어요.',
      ConversionStatus.parsing => '영상에서 곡 목록을 추출하고 있어요.',
      ConversionStatus.recognizing => '영상의 음원을 인식하고 있어요.',
      ConversionStatus.matching => 'Spotify에서 곡을 찾고 있어요.',
      ConversionStatus.creatingPlaylist => 'Spotify 플레이리스트를 만들고 있어요.',
      ConversionStatus.completed => '플레이리스트를 만들었어요.',
      ConversionStatus.failed => '변환에 실패했어요.',
      ConversionStatus.unknown => '변환을 준비하고 있어요.',
    };
  }
}
