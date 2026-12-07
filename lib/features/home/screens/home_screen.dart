import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_theme.dart';
import '../utils/youtube_link.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onContinue});

  final Future<void> Function(BuildContext, Uri) onContinue;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _designWidth = 402.0;
  static const _designHeight = 874.0;
  static const _mascotSize = 240.0;

  String? _clipboardMessage;
  bool _continuing = false;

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
      await widget.onContinue(context, link);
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
        backgroundColor: AppTheme.homeBackground,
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
                    Image.asset(
                      reducedMotion
                          ? 'assets/home/dubu_idle_still.webp'
                          : 'assets/home/dubu_idle.webp',
                      width: _mascotSize * scale,
                      height: _mascotSize * scale,
                      semanticLabel: '두부 마스코트',
                    ),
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
