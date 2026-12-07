import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/youtube_link.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onContinue});

  final void Function(BuildContext, Uri) onContinue;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _designWidth = 402.0;
  static const _designHeight = 874.0;
  static const _mascotSize = 240.0;
  static const _youtubeMotion = AssetImage('assets/home/dubu_youtube.webp');
  static const _youtubeDuration = Duration(milliseconds: 4400);
  static const _clipboardChannel = MethodChannel('dubu/clipboard');

  late final AppLifecycleListener _lifecycle;
  String? _clipboardMessage;
  Object? _lastCopiedLink;
  Object? _youtubePlayback;
  Timer? _youtubeTimer;
  Timer? _clipboardRetry;
  bool _checkOnResume = true;
  bool _checkingClipboard = false;
  bool _continuing = false;

  bool get _usesIosClipboard =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  bool get _canCheckClipboard =>
      mounted &&
      !_continuing &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      ModalRoute.of(context)?.isCurrent == true &&
      !MediaQuery.disableAnimationsOf(context);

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
        } else if (state == AppLifecycleState.resumed) {
          if (_usesIosClipboard) {
            _requestClipboardCheck();
            _clipboardRetry?.cancel();
            _clipboardRetry = Timer(
              const Duration(milliseconds: 350),
              _requestClipboardCheck,
            );
          } else {
            unawaited(_checkClipboardForMotion());
          }
        }
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkClipboardForMotion());
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_usesIosClipboard) _clipboardChannel.setMethodCallHandler(null);
    _clipboardRetry?.cancel();
    _youtubeTimer?.cancel();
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

  Widget _mascot(double size, bool reducedMotion) {
    final idle = Image.asset(
      reducedMotion
          ? 'assets/home/dubu_idle_still.webp'
          : 'assets/home/dubu_idle.webp',
      width: size,
      height: size,
      semanticLabel: '두부 마스코트',
    );
    final playback = _youtubePlayback;
    if (reducedMotion || playback == null) return idle;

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
        if (mounted) {
          setState(() => _clipboardMessage = '링크를 읽지 못했어요. 다시 시도해 주세요.');
        }
        return;
      }

      if (!mounted) return;
      final link = parseYouTubeVideoLink(clipboard?.text ?? '');
      if (link == null) {
        setState(() => _clipboardMessage = 'YouTube 영상 링크를 복사해 주세요.');
        return;
      }

      if (_clipboardMessage != null) {
        setState(() => _clipboardMessage = null);
      }
      widget.onContinue(context, link);
    } finally {
      _continuing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeArea = MediaQuery.paddingOf(context);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.screenBackground,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(
              _designWidth,
              constraints.maxWidth - safeArea.horizontal,
            );
            final scale = width / _designWidth;
            final top = math.max(
              safeArea.top + 16,
              constraints.maxHeight * 177 / _designHeight,
            );
            final gap = math.max(
              24.0,
              constraints.maxHeight * 118 / _designHeight,
            );
            final buttonWidth = 340 * scale;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                safeArea.left,
                top,
                safeArea.right,
                safeArea.bottom + 24,
              ),
              child: Center(
                child: Column(
                  children: [
                    _mascot(_mascotSize * scale, reducedMotion),
                    SizedBox(height: gap),
                    SizedBox(
                      width: buttonWidth,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 55),
                          padding: const EdgeInsets.only(left: 16, right: 44),
                          backgroundColor: AppTheme.spotifyGreen,
                          foregroundColor: Colors.black,
                          textStyle: AppTheme.spotifyButtonLabel,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        onPressed: _continue,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset(
                                'assets/home/spotify_mark.png',
                                width: 25,
                                height: 25,
                                excludeFromSemantics: true,
                              ),
                              const SizedBox(width: 8),
                              const Flexible(
                                child: Text(
                                  'Spotify로 변환하기',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_clipboardMessage case final message?)
                      SizedBox(
                        width: buttonWidth,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              message,
                              style: const TextStyle(color: Colors.white),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
