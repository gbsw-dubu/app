import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/youtube_link.dart';
import '../../../shared/widgets/adaptive_page.dart';
import '../../../shared/widgets/animated_mascot.dart';
import '../../../shared/widgets/inline_notice.dart';
import '../../../shared/widgets/spotify_button.dart';

import '../../leaderboard/models/leaderboard.dart';
import '../../leaderboard/providers/leaderboard_provider.dart';
import '../widgets/leaderboard_recommendation.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.onContinue,
    required this.onLeaderboard,
  });

  final void Function(BuildContext, Uri) onContinue;

  final VoidCallback onLeaderboard;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _missingLink = 'YouTube 영상 링크를 복사해 주세요.';
  static const _clipboardError = '링크를 읽지 못했어요. 다시 시도해 주세요.';
  static const _youtubeMotion = AssetImage('assets/home/dubu_youtube.webp');
  static const _youtubeDuration = Duration(milliseconds: 4400);
  static const _clipboardChannel = MethodChannel('dubu/clipboard');
  static const _showEmptyRecommendation = bool.fromEnvironment(
    'SHOW_EMPTY_LEADERBOARD_CARD',
    defaultValue: kDebugMode,
  );

  late final AppLifecycleListener _lifecycle;
  final _notice = InlineNoticeController();
  Object? _lastCopiedLink;
  Object? _youtubePlayback;
  Timer? _youtubeTimer;
  Timer? _clipboardRetry;
  bool _checkOnResume = true;
  bool _checkingClipboard = false;
  bool _continuing = false;
  bool _recommendationDismissed = false;
  bool _wasBackgrounded = false;

  bool get _usesIosClipboard =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  bool get _canCheckClipboard =>
      mounted &&
      !_continuing &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      ModalRoute.of(context)?.isCurrent == true;

  @override
  void initState() {
    super.initState();
    if (_usesIosClipboard) {
      _clipboardChannel.setMethodCallHandler((call) async {
        if (call.method == 'webLinkChanged') _requestClipboardCheck();
      });
    }
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused) {
          _checkOnResume = true;
          _wasBackgrounded = true;
        } else if (state == AppLifecycleState.resumed) {
          _checkClipboardAfterResume();
          if (_wasBackgrounded) {
            _wasBackgrounded = false;
            if (_recommendationDismissed) {
              setState(() => _recommendationDismissed = false);
            }
            ref.invalidate(leaderboardProvider(LeaderboardPeriod.day));
          }
        }
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkClipboardAfterResume();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_usesIosClipboard) _clipboardChannel.setMethodCallHandler(null);
    _clipboardRetry?.cancel();
    _youtubeTimer?.cancel();
    _notice.dispose();
    super.dispose();
  }

  Future<Object?> _copiedLink() async {
    if (kIsWeb) return null;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
        return parseYouTubeVideoLink(clipboard?.text ?? '');
      case TargetPlatform.iOS:
        final clipboard = await _clipboardChannel
            .invokeMapMethod<String, Object>('webLink');
        final url = clipboard?['url'];
        final revision = clipboard?['revision'];
        return url is String &&
                revision is int &&
                parseYouTubeVideoLink(url) != null
            ? revision
            : null;
      default:
        return null;
    }
  }

  void _checkClipboardAfterResume() {
    _requestClipboardCheck();
    // Android can resume before the foreground window can read its clipboard.
    _clipboardRetry?.cancel();
    if (_usesIosClipboard ||
        (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)) {
      _clipboardRetry = Timer(
        const Duration(milliseconds: 350),
        _requestClipboardCheck,
      );
    }
  }

  void _requestClipboardCheck() {
    _checkOnResume = true;
    unawaited(_checkClipboardForMotion());
  }

  Future<void> _checkClipboardForMotion() async {
    if (!_checkOnResume || _checkingClipboard || !_canCheckClipboard) return;
    _checkOnResume = false;
    _checkingClipboard = true;
    try {
      final link = await _copiedLink();
      if (!_canCheckClipboard || link == _lastCopiedLink) return;
      if (link == null) {
        _lastCopiedLink = null;
        return;
      }

      await _youtubeMotion.evict();
      if (!_canCheckClipboard) return;
      _lastCopiedLink = link;
      _youtubeTimer?.cancel();
      _youtubeTimer = null;
      setState(() => _youtubePlayback = link);
    } on PlatformException {
      // Keep the idle animation if the automatic clipboard check fails.
    } on MissingPluginException {
      // The conversion button still reads the clipboard on demand.
    } finally {
      _checkingClipboard = false;
      if (_checkOnResume && _canCheckClipboard) {
        unawaited(_checkClipboardForMotion());
      }
    }
  }

  Widget _mascot(double size) {
    final idle = Image.asset(
      'assets/home/dubu_idle.webp',
      width: size,
      height: size,
      semanticLabel: '두부 마스코트',
    );
    final playback = _youtubePlayback;
    // The looping mascot repaints every frame; isolate it so the surrounding
    // layout and text do not repaint with it.
    if (playback == null) return idle;

    // The reaction keeps more of the original canvas so the logo can appear
    // above the mascot at the same scale and center as the cropped idle asset.
    final canvasSize = size * 480 / 302;
    return SizedBox.square(
      dimension: size,
      child: Image(
        key: ValueKey(playback),
        image: _youtubeMotion,
        width: canvasSize,
        height: canvasSize,
        semanticLabel: '두부 마스코트',
        frameBuilder: (context, child, frame, _) {
          if (frame == null) return idle;
          _youtubeTimer ??= Timer(_youtubeDuration, () {
            _youtubeTimer = null;
            setState(() => _youtubePlayback = null);
          });
          return OverflowBox(
            minWidth: canvasSize,
            maxWidth: canvasSize,
            minHeight: canvasSize,
            maxHeight: canvasSize,
            child: child,
          );
        },
      ),
    );
  }

  Future<void> _continue() async {
    if (_continuing) return;
    _continuing = true;
    try {
      final ClipboardData? clipboard;
      try {
        clipboard = await Clipboard.getData(Clipboard.kTextPlain);
      } on PlatformException {
        if (mounted) _notice.show(_clipboardError);
        return;
      }

      if (!mounted) return;
      final link = parseYouTubeVideoLink(clipboard?.text ?? '');
      if (link == null) {
        _notice.show(_missingLink);
        return;
      }

      _notice.clear();
      widget.onContinue(context, link);
    } finally {
      _continuing = false;
    }
  }

  void _openLeaderboard() {
    final provider = leaderboardProvider(LeaderboardPeriod.day);
    final daily = ref.read(provider);
    if (!daily.isLoading) ref.invalidate(provider);
    widget.onLeaderboard();
  }

  @override
  Widget build(BuildContext context) {
    final daily = ref.watch(leaderboardProvider(LeaderboardPeriod.day));
    final first = daily.value?.where((entry) => entry.rank == 1).firstOrNull;
    final showCard =
        !_recommendationDismissed &&
        (first != null || _showEmptyRecommendation);

    return AdaptivePage(
      builder: (context, layout) => Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(
                    top: layout.height < 650
                        ? layout.topSpacing(120).clamp(56.0, 78.0)
                        : layout.topSpacing(177),
                    bottom: 12,
                  ),
                  child: Center(
                    child: SizedBox(
                      width: layout.contentWidth,
                      child: Column(
                        children: [
                          AnimatedMascot(child: _mascot(layout.artworkSize)),
                          SizedBox(
                            height: layout.short
                                ? 24
                                : layout.verticalSpacing(118, minimum: 24),
                          ),
                          SizedBox(
                            width: double.infinity,
                            child: SpotifyButton(
                              label: 'Spotify로 변환하기',
                              onPressed: _continue,
                            ),
                          ),
                          const SizedBox(height: 12),
                          InlineNotice(
                            controller: _notice,
                            messages: const [_missingLink, _clipboardError],
                            style: AppTheme.playlistSource.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (showCard)
                Padding(
                  padding: EdgeInsets.only(bottom: layout.short ? 8 : 24),
                  child: SizedBox(
                    width: layout.contentWidth.clamp(0.0, 300.0),
                    child: LeaderboardRecommendation(
                      playlist: first,
                      onOpen: _openLeaderboard,
                      onDismissed: () {
                        setState(() => _recommendationDismissed = true);
                      },
                    ),
                  ),
                ),
            ],
          ),
          Positioned(
            top: 8,
            left: 12,
            child: IconButton(
              onPressed: _openLeaderboard,
              tooltip: '리더보드',
              icon: const ImageIcon(
                AssetImage('assets/home/leader_board.png'),
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
