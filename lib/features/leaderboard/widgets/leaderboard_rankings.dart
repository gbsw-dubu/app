import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/animated_mascot.dart';
import '../models/leaderboard.dart';
import 'ranked_playlist_artwork.dart';

const _surprise = AssetImage('assets/home/dubu_surprise.webp');
const _idle = AssetImage('assets/home/dubu_idle.webp');
const _climbFrames = AssetImage('assets/home/dubu_climb.webp');
const _secondDropStart = 1320;
const _dropStarts = [540, _secondDropStart, 1950];
const _dropDuration = 330;
const _reactionDuration = 1080;
const _retreatStart = 610;
const _retreatDuration = 500;
const _secondImpact = _secondDropStart + _dropDuration;
const _crushDuration = 85;
const _climbStart = 2480;
const _climbDuration = 5720;
const _listStart = 3820;
const _rowInterval = 55;
const _rowDuration = 320;
const _introDuration = _climbStart + _climbDuration;
const _periodListStart = 140;
const _periodRowInterval = 40;
const _periodRevealDuration =
    _periodListStart + 16 * _periodRowInterval + _rowDuration;

final _impact = TweenSequence<double>([
  TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 14),
  TweenSequenceItem(tween: Tween(begin: 1.0, end: -.20), weight: 38),
  TweenSequenceItem(tween: Tween(begin: -.20, end: 0.0), weight: 48),
]);

double _progress(double time, int start, int duration) =>
    ((time - start) / duration).clamp(0.0, 1.0);

class LeaderboardRankings extends StatefulWidget {
  const LeaderboardRankings({
    super.key,
    required this.entries,
    required this.playIntro,
  });

  final List<RankedPlaylist> entries;
  final bool playIntro;

  @override
  State<LeaderboardRankings> createState() => _LeaderboardRankingsState();
}

class _LeaderboardRankingsState extends State<LeaderboardRankings>
    with SingleTickerProviderStateMixin {
  late final _duration = widget.playIntro
      ? _introDuration
      : _periodRevealDuration;
  late final _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _duration),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_intro.isAnimating || _intro.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
      return;
    }
    if (widget.playIntro) {
      unawaited(_surprise.evict());
      unawaited(precacheImage(_climbFrames, context));
    }
    _intro.forward();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final podium = {
      for (final entry in widget.entries)
        if (entry.rank <= 3) entry.rank: entry,
    };
    final other = [
      for (final entry in widget.entries)
        if (entry.rank > 3) entry,
    ];
    final revealStart = podium.isEmpty
        ? 0
        : widget.playIntro
        ? _listStart
        : _periodListStart;
    final rowInterval = widget.playIntro ? _rowInterval : _periodRowInterval;
    return LayoutBuilder(
      builder: (context, bounds) => Column(
        children: [
          if (podium.isNotEmpty)
            _Podium(
              entries: podium,
              intro: _intro,
              playIntro: widget.playIntro,
              heightScale: (bounds.maxHeight / 400).clamp(.2, 1.0),
            ),
          Expanded(
            child: AnimatedBuilder(
              animation: _intro,
              builder: (context, child) => IgnorePointer(
                ignoring: _intro.value * _duration < revealStart,
                child: child,
              ),
              child: ListView.builder(
                primary: false,
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: other.length,
                itemBuilder: (context, index) => _RankingReveal(
                  intro: _intro,
                  start: revealStart + index * rowInterval,
                  duration: _duration,
                  child: _RankingRow(entry: other[index]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({
    required this.entries,
    required this.intro,
    required this.heightScale,
    required this.playIntro,
  });

  final Map<int, RankedPlaylist> entries;
  final Animation<double> intro;
  final double heightScale;
  final bool playIntro;

  @override
  Widget build(BuildContext context) {
    final startRank = entries.keys.reduce(math.min);
    final settledRank = entries.containsKey(2) ? 2 : startRank;
    final canRetreat = startRank != settledRank;
    final hasThird = entries.containsKey(3);

    return LayoutBuilder(
      builder: (context, bounds) {
        final width = bounds.maxWidth;
        final middleSize = math.min(100.0, width * .30) * heightScale;
        final sideSize = math.min(80.0, width * .24) * heightScale;
        final mascotWidth = math.min(48.0, sideSize * .66);
        final slots = {
          1: Rect.fromLTWH(
            (width - middleSize) / 2,
            52 * heightScale,
            middleSize,
            middleSize,
          ),
          2: Rect.fromLTWH(
            width / 6 - sideSize / 2,
            99 * heightScale,
            sideSize,
            sideSize,
          ),
          3: Rect.fromLTWH(
            width * 5 / 6 - sideSize / 2,
            99 * heightScale,
            sideSize,
            sideSize,
          ),
        };
        final start = slots[startRank]!;
        final landing = slots[settledRank]!;

        return AnimatedBuilder(
          animation: intro,
          builder: (context, _) {
            final time = playIntro
                ? intro.value * _introDuration
                : _introDuration.toDouble();
            final revealTime = intro.value * _periodRevealDuration;
            final retreat = canRetreat
                ? Curves.easeInOutCubic.transform(
                    _progress(time, _retreatStart, _retreatDuration),
                  )
                : 0.0;
            final x =
                start.center.dx +
                (landing.center.dx - start.center.dx) * retreat;

            final nameY =
                start.bottom +
                (landing.bottom - start.bottom) * retreat +
                23 * heightScale;
            final climbStart = hasThird ? _climbStart : 1870;
            final crushed = canRetreat && time >= _secondImpact;
            final crush = crushed
                ? Curves.easeOutCubic.transform(
                    _progress(time, _secondImpact, _crushDuration),
                  )
                : 0.0;
            final climbTime = time - climbStart;
            final climbing = climbTime >= 0;
            final showClimb = crushed && climbing && climbTime < _climbDuration;
            final behindCover = crushed && !climbing;
            // The idle asset has a little transparent padding beneath its feet.
            final seatedY = landing.top + 5 * heightScale;
            final feetY = nameY + 9 * heightScale * crush;
            final settle = crushed
                ? (climbing ? 1.0 : 0.0)
                : Curves.easeOutCubic.transform(
                    _progress(time, climbStart, 520),
                  );
            final y = feetY + (seatedY - feetY) * settle;
            final reacting =
                time >= _dropStarts.first &&
                time < _dropStarts.first + _reactionDuration;
            final mascot = Positioned(
              key: const ValueKey('podium-mascot'),
              left: x - mascotWidth / 2,
              top: y - mascotWidth,
              width: mascotWidth,
              height: mascotWidth,
              child: Opacity(
                opacity: playIntro
                    ? (climbing ? 1 : 1 - crush)
                    : _progress(revealTime, (settledRank - 1) * 40, 320),
                child: Transform.scale(
                  alignment: Alignment.bottomCenter,
                  scaleY: climbing ? 1 : 1 - .72 * crush,
                  child: AnimatedMascot(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Image(
                        image: reacting ? _surprise : _idle,
                        fit: BoxFit.contain,
                        semanticLabel: '두부 마스코트',
                      ),
                    ),
                  ),
                ),
              ),
            );

            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                if (behindCover) mascot,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final rank in const [2, 1, 3])
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: slots[rank]!.top,
                            bottom: 14 * heightScale,
                            left: 4,
                            right: 4,
                          ),
                          child: _PodiumEntry(
                            entry: entries[rank],
                            size: slots[rank]!.width,
                            time: time,
                            revealTime: playIntro ? null : revealTime,
                          ),
                        ),
                      ),
                  ],
                ),
                if (showClimb)
                  _ClimbingMascot(
                    center: Offset(
                      landing.center.dx,
                      seatedY - 2 * heightScale,
                    ),
                    width: mascotWidth * 1.59,
                    elapsed: climbTime,
                  )
                else if (!behindCover)
                  mascot,
              ],
            );
          },
        );
      },
    );
  }
}

class _ClimbingMascot extends StatelessWidget {
  const _ClimbingMascot({
    required this.center,
    required this.width,
    required this.elapsed,
  });

  final Offset center;
  final double width;
  final double elapsed;

  // dubu-climb.html is sampled every 40 ms into this frame sheet.
  static const _columns = 12;
  static const _rows = 12;
  static const _frameDuration = 40;
  static const _ledgeFraction = 219 / 320;

  @override
  Widget build(BuildContext context) {
    final frame = elapsed ~/ _frameDuration;
    final source = Offset(
      -(frame % _columns) * width,
      -(frame ~/ _columns) * width,
    );
    return Positioned(
      left: center.dx - width / 2,
      top: center.dy - width * _ledgeFraction,
      width: width,
      height: width,
      child: IgnorePointer(
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: width * _columns,
            maxWidth: width * _columns,
            minHeight: width * _rows,
            maxHeight: width * _rows,
            child: Transform.translate(
              offset: source,
              child: const Image(
                image: _climbFrames,
                fit: BoxFit.fill,
                semanticLabel: '표지 위로 올라가 아래를 살펴보는 두부',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PodiumEntry extends StatelessWidget {
  const _PodiumEntry({
    required this.entry,
    required this.size,
    required this.time,
    required this.revealTime,
  });

  final RankedPlaylist? entry;
  final double size;
  final double time;
  final double? revealTime;

  @override
  Widget build(BuildContext context) {
    final playlist = entry;
    if (playlist == null) return const SizedBox.shrink();

    final dropStart = _dropStarts[playlist.rank - 1];
    final contact = dropStart + _dropDuration;
    final fall = Curves.easeInCubic.transform(
      _progress(time, dropStart, _dropDuration),
    );
    final impact = _impact.transform(_progress(time, contact, 210));

    final contents = Column(
      children: [
        Visibility(
          visible: time > dropStart,
          maintainSize: true,
          maintainState: true,
          maintainAnimation: true,
          child: Transform.translate(
            offset: Offset(0, -190 * (1 - fall) + 6 * impact),
            child: Transform.scale(
              alignment: Alignment.bottomCenter,
              scaleX: 1 + .04 * impact,
              scaleY: 1 - .09 * impact,
              child: RankedPlaylistArtwork(
                thumbnail: playlist.thumbnail,
                size: size,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        _PodiumLabelReveal(
          progress: _progress(time, contact + 75, 300),
          child: Semantics(
            label: '${playlist.rank}위',
            child: Text(
              playlist.name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.playlistTrackTitle,
            ),
          ),
        ),
        if (playlist.channel case final channel?)
          _PodiumLabelReveal(
            progress: _progress(time, contact + 135, 300),
            child: Text(
              channel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.playlistSource,
            ),
          ),
      ],
    );
    final reveal = revealTime;
    return reveal == null
        ? contents
        : _PodiumLabelReveal(
            progress: _progress(reveal, (playlist.rank - 1) * 40, 320),
            child: contents,
          );
  }
}

class _PodiumLabelReveal extends StatelessWidget {
  const _PodiumLabelReveal({required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final eased = Curves.easeOutCubic.transform(progress);
    return Visibility(
      visible: progress > 0,
      maintainSize: true,
      maintainState: true,
      maintainAnimation: true,
      child: Transform.translate(
        offset: Offset(0, 7 * (1 - eased)),
        child: Opacity(opacity: eased, child: child),
      ),
    );
  }
}

class _RankingReveal extends StatelessWidget {
  const _RankingReveal({
    required this.intro,
    required this.start,
    required this.duration,
    required this.child,
  });

  final Animation<double> intro;
  final int start;
  final int duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: intro,
      child: child,
      builder: (context, child) {
        final progress = Curves.easeOutCubic.transform(
          _progress(intro.value * duration, start, _rowDuration),
        );
        return Visibility(
          visible: progress > 0,
          maintainSize: true,
          maintainState: true,
          maintainAnimation: true,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - progress)),
            child: Opacity(opacity: progress, child: child),
          ),
        );
      },
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({required this.entry});

  final RankedPlaylist entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          RankedPlaylistArtwork(thumbnail: entry.thumbnail, size: 50),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.playlistTrackTitle,
                ),
                if (entry.channel case final channel?)
                  Text(
                    channel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.playlistSource,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Text(
            entry.rank.toString().padLeft(2, '0'),
            semanticsLabel: '${entry.rank}위',
            style: AppTheme.playlistTitle,
          ),
        ],
      ),
    );
  }
}
