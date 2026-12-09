import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/animated_mascot.dart';
import '../../leaderboard/models/leaderboard.dart';
import '../../leaderboard/widgets/ranked_playlist_artwork.dart';

class LeaderboardRecommendation extends StatefulWidget {
  const LeaderboardRecommendation({
    super.key,
    required this.playlist,
    required this.onOpen,
    required this.onDismissed,
  });

  final RankedPlaylist? playlist;
  final VoidCallback onOpen;
  final VoidCallback onDismissed;

  @override
  State<LeaderboardRecommendation> createState() =>
      _LeaderboardRecommendationState();
}

class _LeaderboardRecommendationState extends State<LeaderboardRecommendation>
    with SingleTickerProviderStateMixin {
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 190),
  );
  Offset _drag = Offset.zero;
  Offset _exit = const Offset(0, 48);
  bool _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entrance.isAnimating || _entrance.isCompleted || _closing) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _dismiss(Offset direction) async {
    if (_closing) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onDismissed();
      return;
    }
    setState(() {
      _closing = true;
      _exit = direction;
    });
    await _entrance.reverse();
    if (mounted) widget.onDismissed();
  }

  void _endDrag(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond;
    if (_drag.dx.abs() > 38 || velocity.dx.abs() > 500) {
      final direction = _drag.dx == 0 ? velocity.dx.sign : _drag.dx.sign;
      _dismiss(Offset(direction * 76, 0));
    } else if (_drag.dy > 28 || velocity.dy > 500) {
      _dismiss(const Offset(0, 62));
    } else {
      setState(() => _drag = Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final playlist = widget.playlist;
    return AnimatedBuilder(
      animation: _entrance,
      child: Semantics(
        button: true,
        onDismiss: () => _dismiss(const Offset(0, 62)),
        child: GestureDetector(
          onPanUpdate: (details) {
            if (_closing) return;
            setState(() {
              final drag = _drag + details.delta;
              _drag = Offset(drag.dx, drag.dy.clamp(0.0, double.infinity));
            });
          },
          onPanEnd: _endDrag,
          onPanCancel: () => setState(() => _drag = Offset.zero),
          child: Material(
            color: AppTheme.playlistArtworkBackground,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onOpen,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    RankedPlaylistArtwork(
                      thumbnail: playlist?.thumbnail,
                      size: 50,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            playlist?.name ?? '아직 추천할 플레이리스트가 없어요',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.playlistTrackTitle,
                          ),
                          const Text(
                            '이런 느낌은 어때요?',
                            style: AppTheme.playlistSource,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedMascot(
                      child: Image.asset(
                        'assets/home/dubu_hop.webp',
                        width: 44,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      builder: (context, child) {
        final progress = Curves.easeOutCubic.transform(_entrance.value);
        return IgnorePointer(
          ignoring: _closing,
          child: Transform.translate(
            offset: _drag + _exit * (1 - progress),
            child: Opacity(opacity: progress, child: child),
          ),
        );
      },
    );
  }
}
