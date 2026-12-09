import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/adaptive_page.dart';
import '../models/leaderboard.dart';
import '../providers/leaderboard_provider.dart';
import '../widgets/leaderboard_rankings.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen>
    with SingleTickerProviderStateMixin {
  late final _swipeHint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );
  int _page = 0;
  int _direction = 1;
  double _dragDistance = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _swipeHint.reset();
    } else if (!_swipeHint.isAnimating) {
      _swipeHint.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _swipeHint.dispose();
    super.dispose();
  }

  void _changePeriod(int direction) {
    final target = _page + direction;
    if (target < 0 || target >= LeaderboardPeriod.values.length) return;
    setState(() {
      _page = target;
      _direction = direction;
    });
  }

  void _endSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final movement = _dragDistance.abs() >= 38 ? _dragDistance : velocity;
    if (_dragDistance.abs() >= 38 || velocity.abs() > 320) {
      _changePeriod(movement < 0 ? 1 : -1);
    }
  }

  Widget _title(LeaderboardPeriod period) {
    final key = ValueKey(period);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 16, 56, 4),
      child: ClipRect(
        child: AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, progress) {
            final offset = child.key == key ? _direction : -_direction;
            return FadeTransition(
              opacity: progress,
              child: SlideTransition(
                position: Tween(
                  begin: Offset(offset.toDouble(), 0),
                  end: Offset.zero,
                ).animate(progress),
                child: child,
              ),
            );
          },
          child: FittedBox(
            key: key,
            fit: BoxFit.scaleDown,
            child: Text(
              '${period.label}의 베스트 플레이리스트',
              maxLines: 1,
              softWrap: false,
              style: AppTheme.playlistTitle,
            ),
          ),
        ),
      ),
    );
  }

  bool get _isLastPage => _page == LeaderboardPeriod.values.length - 1;

  @override
  Widget build(BuildContext context) {
    final period = LeaderboardPeriod.values[_page];
    final provider = leaderboardProvider(period);
    final entries = ref.watch(provider);
    return AdaptivePage(
      builder: (context, layout) => Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => _dragDistance = 0,
            onHorizontalDragUpdate: (details) =>
                _dragDistance += details.delta.dx,
            onHorizontalDragEnd: _endSwipe,
            child: Column(
              children: [
                _title(period),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: layout.contentWidth,
                      height: double.infinity,
                      child: entries.when(
                        data: (data) {
                          if (period == LeaderboardPeriod.day) {
                            final revision = leaderboardRevision(data);
                            return _DailyRankings(
                              key: ValueKey(revision),
                              revision: revision,
                              entries: data,
                            );
                          }
                          return data.isEmpty
                              ? const _LeaderboardMessage('아직 집계된 플레이리스트가 없어요.')
                              : LeaderboardRankings(
                                  key: ValueKey(period),
                                  entries: data,
                                  playIntro: false,
                                );
                        },
                        loading: () =>
                            const _LeaderboardMessage('리더보드를 불러오고 있어요.'),
                        error: (_, _) => _LeaderboardMessage(
                          '리더보드를 불러오지 못했어요.',
                          retry: () => ref.invalidate(provider),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 4,
            left: 6,
            child: BackButton(color: Colors.white, onPressed: widget.onBack),
          ),
          Positioned(
            top: 4,
            right: 6,
            child: IconButton(
              onPressed: () => _changePeriod(_isLastPage ? -1 : 1),
              tooltip: _isLastPage ? '이전 기간' : '다음 기간',
              icon: AnimatedBuilder(
                animation: _swipeHint,
                child: Icon(
                  _isLastPage ? Icons.arrow_back : Icons.arrow_forward,
                  color: AppTheme.playlistConfirmBlue,
                ),
                builder: (context, child) => Transform.translate(
                  offset: Offset(
                    -8 * Curves.easeInOut.transform(_swipeHint.value),
                    0,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyRankings extends ConsumerStatefulWidget {
  const _DailyRankings({
    required super.key,
    required this.revision,
    required this.entries,
  });

  final String revision;
  final List<RankedPlaylist> entries;

  @override
  ConsumerState<_DailyRankings> createState() => _DailyRankingsState();
}

class _DailyRankingsState extends ConsumerState<_DailyRankings> {
  late final bool _isNewRevision;

  @override
  void initState() {
    super.initState();
    _isNewRevision = ref
        .read(leaderboardIntroHistoryProvider)
        .presentDaily(widget.revision);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) {
      return const _LeaderboardMessage('아직 집계된 플레이리스트가 없어요.');
    }
    return LeaderboardRankings(
      entries: widget.entries,
      playIntro:
          _isNewRevision && widget.entries.any((entry) => entry.rank <= 3),
    );
  }
}

class _LeaderboardMessage extends StatelessWidget {
  const _LeaderboardMessage(this.message, {this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTheme.playlistSource,
          ),
          if (retry != null)
            TextButton(
              onPressed: retry,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.spotifyGreen,
              ),
              child: const Text('다시 시도'),
            ),
        ],
      ),
    );
  }
}
