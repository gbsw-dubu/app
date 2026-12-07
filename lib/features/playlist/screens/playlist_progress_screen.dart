import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/adaptive_page.dart';
import '../models/playlist_conversion_result.dart';
import '../providers/playlist_conversion_result_provider.dart';

class PlaylistProgressScreen extends ConsumerWidget {
  const PlaylistProgressScreen({
    super.key,
    required this.videoUrl,
    required this.onBack,
    required this.onComplete,
    this.onPreviewResult,
    this.progress,
    this.status = '변환을 준비하고 있어요.',
  });

  /// Fraction of the job completed, or null until progress is available.
  final double? progress;

  final Uri? videoUrl;
  final VoidCallback onBack;
  final ValueChanged<PlaylistConversionResult> onComplete;
  final VoidCallback? onPreviewResult;
  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (videoUrl case final url?) {
      ref.listen(playlistConversionResultProvider(url), (_, next) {
        if (ModalRoute.isCurrentOf(context) != true) return;
        if (next case AsyncData(:final value?)) onComplete(value);
      });
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final progress = this.progress;
    final percent = progress == null ? null : '${(progress * 100).round()}%';

    return AdaptivePage(
      builder: (context, layout) => SingleChildScrollView(
        padding: EdgeInsets.only(top: layout.topSpacing(178), bottom: 24),
        child: Center(
          child: SizedBox(
            width: layout.contentWidth,
            child: Column(
              children: [
                Image.asset(
                  reduceMotion
                      ? 'assets/playlist/dubu_youtube_spotify_still.webp'
                      : 'assets/playlist/dubu_youtube_spotify.webp',
                  width: layout.artworkSize,
                  height: layout.artworkSize,
                  excludeFromSemantics: true,
                ),
                SizedBox(height: layout.short ? 16 : 28),
                Semantics(
                  header: true,
                  child: Text(
                    percent ?? '변환 대기 중',
                    style: AppTheme.playlistProgressLabel,
                    textAlign: TextAlign.center,
                  ),
                ),
                SizedBox(height: layout.short ? 16 : 25),
                ExcludeSemantics(
                  excluding: progress == null,
                  child: LinearProgressIndicator(
                    value: progress ?? (reduceMotion ? 0 : null),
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
                    status,
                    style: AppTheme.playlistQuestion,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                if (onPreviewResult case final preview?)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: AppTheme.playlistConfirmBlue,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: preview,
                      child: const Text('결과 화면 테스트'),
                    ),
                  ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: onBack,
                  child: const Text('뒤로가기'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
