import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/adaptive_page.dart';
import '../../../shared/widgets/inline_notice.dart';
import '../../../shared/widgets/spotify_button.dart';
import '../models/playlist_conversion_result.dart';
import '../widgets/playlist_cover.dart';

class PlaylistResultScreen extends StatefulWidget {
  const PlaylistResultScreen({
    super.key,
    required this.result,
    required this.onBack,
  });

  final PlaylistConversionResult? result;
  final VoidCallback onBack;

  @override
  State<PlaylistResultScreen> createState() => _PlaylistResultScreenState();
}

class _PlaylistResultScreenState extends State<PlaylistResultScreen> {
  static const _missingLink = '열 수 있는 Spotify 플레이리스트 링크가 없어요.';
  static const _launchFailed = 'Spotify를 열 수 없습니다.';

  final _notice = InlineNoticeController();

  @override
  void didUpdateWidget(covariant PlaylistResultScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.result != widget.result) _notice.clear();
  }

  @override
  void dispose() {
    _notice.dispose();
    super.dispose();
  }

  Future<void> _openSpotify(Uri? url) async {
    if (url == null) {
      _notice.show(_missingLink);
      return;
    }

    _notice.clear();
    final result = widget.result;
    if (await _tryLaunch(url, LaunchMode.externalNonBrowserApplication)) return;
    if (!mounted || widget.result != result) return;
    if (await _tryLaunch(url, LaunchMode.externalApplication)) return;
    if (!mounted || widget.result != result) return;
    _notice.show(_launchFailed);
  }

  Future<bool> _tryLaunch(Uri url, LaunchMode mode) async {
    try {
      return await launchUrl(url, mode: mode);
    } on PlatformException {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.result;
    final url = current?.spotifyUrl;
    final spotifyUrl =
        url != null &&
            url.isScheme('https') &&
            url.authority == 'open.spotify.com' &&
            url.pathSegments.length == 2 &&
            url.pathSegments.first == 'playlist' &&
            url.pathSegments.last.isNotEmpty
        ? url
        : null;

    return AdaptivePage(
      builder: (context, layout) => Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: SizedBox(
              width: layout.contentWidth,
              child: current == null
                  ? const Text(
                      '표시할 변환 결과가 없어요.',
                      style: AppTheme.playlistQuestion,
                      textAlign: TextAlign.center,
                    )
                  : _playlist(
                      current,
                      layout,
                      spotifyUrl,
                      scrollFooter:
                          layout.short ||
                          MediaQuery.textScalerOf(context).scale(16) >= 24,
                    ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            child: BackButton(color: Colors.white, onPressed: widget.onBack),
          ),
        ],
      ),
    );
  }

  Widget _playlist(
    PlaylistConversionResult result,
    PageLayout layout,
    Uri? spotifyUrl, {
    required bool scrollFooter,
  }) {
    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 12),
        SpotifyButton(
          label: 'Spotify로 바로가기',
          onPressed: () => _openSpotify(spotifyUrl),
        ),
        const SizedBox(height: 6),
        InlineNotice(
          controller: _notice,
          messages: const [_missingLink, _launchFailed],
          style: AppTheme.playlistSource,
        ),
        const SizedBox(height: 4),
      ],
    );
    final list = CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              const SizedBox(height: 8),
              SizedBox(
                width: layout.artworkSize,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _Artwork(
                    url: result.coverUrl,
                    placeholder: Icons.library_music_outlined,
                    displaySize: layout.artworkSize,
                    isPlaylistCover: true,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(
                  result.title,
                  style: AppTheme.playlistTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              Text('${result.tracks.length}곡', style: AppTheme.playlistSource),
              const SizedBox(height: 16),
              const Divider(height: 1, color: Colors.white54),
              const SizedBox(height: 20),
            ],
          ),
        ),
        if (result.tracks.isEmpty)
          const SliverToBoxAdapter(
            child: Text(
              '표시할 곡이 없어요.',
              style: AppTheme.playlistSource,
              textAlign: TextAlign.center,
            ),
          ),
        SliverList.separated(
          itemCount: result.tracks.length,
          itemBuilder: (context, index) =>
              _TrackRow(track: result.tracks[index]),
          separatorBuilder: (context, index) => const SizedBox(height: 14),
        ),
        if (scrollFooter) SliverToBoxAdapter(child: footer),
      ],
    );

    return scrollFooter
        ? list
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: list),
              footer,
            ],
          );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({required this.track});

  static const double _trackArtworkSize = 50;

  final PlaylistTrack track;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox.square(
          dimension: _trackArtworkSize,
          child: _Artwork(
            url: track.coverUrl,
            placeholder: Icons.music_note,
            displaySize: _trackArtworkSize,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                style: AppTheme.playlistTrackTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                track.artist,
                style: AppTheme.playlistSource,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({
    required this.url,
    required this.placeholder,
    required this.displaySize,
    this.isPlaylistCover = false,
  });

  final Uri? url;
  final IconData placeholder;

  /// Logical size the artwork is drawn at, used to bound decode resolution.
  final double displaySize;

  final bool isPlaylistCover;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: AppTheme.playlistArtworkBackground,
      child: Center(child: Icon(placeholder, color: Colors.white70)),
    );
    final image = url;
    // Decode at the drawn resolution instead of the source image's full size so
    // the cover and 50px track thumbnails do not allocate oversized bitmaps.
    // Only the width is bounded: with aspect ratio preserved, decoding never
    // distorts a non-square source the way setting both axes (exact policy) can.
    final pixels = (displaySize * MediaQuery.devicePixelRatioOf(context))
        .round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: image == null
          ? fallback
          : isPlaylistCover
          ? PlaylistCover(
              url: image,
              cacheWidth: pixels,
              onError: (_, _, _) => fallback,
            )
          : Image.network(
              image.toString(),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              cacheWidth: pixels,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}
