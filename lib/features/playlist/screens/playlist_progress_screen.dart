import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_theme.dart';

class PlaylistProgressScreen extends StatelessWidget {
  const PlaylistProgressScreen({
    super.key,
    required this.onBack,
    this.progress,
    this.status = '변환을 준비하고 있어요.',
  });

  /// Fraction of the job completed, or null until progress is available.
  final double? progress;

  final VoidCallback onBack;
  final String status;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final progress = this.progress;
    final percent = progress == null ? null : '${(progress * 100).round()}%';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.screenBackground,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final scale =
                math.min(402, constraints.maxWidth - insets.horizontal) / 402;
            final top = math.max(
              insets.top + 16,
              constraints.maxHeight * 178 / 874,
            );

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                insets.left,
                top,
                insets.right,
                insets.bottom + 24,
              ),
              child: Center(
                child: SizedBox(
                  width: 340 * scale,
                  child: Column(
                    children: [
                      Image.asset(
                        reduceMotion
                            ? 'assets/playlist/dubu_youtube_spotify_still.webp'
                            : 'assets/playlist/dubu_youtube_spotify.webp',
                        width: 240 * scale,
                        height: 240 * scale,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(height: 28),
                      Semantics(
                        header: true,
                        child: Text(
                          percent ?? '변환 대기 중',
                          style: AppTheme.playlistProgressLabel,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 25),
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
                      const SizedBox(height: 26),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          status,
                          style: AppTheme.playlistQuestion,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 16),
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
            );
          },
        ),
      ),
    );
  }
}
