import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/youtube_link.dart';
import '../../../shared/widgets/adaptive_page.dart';
import '../../../shared/widgets/playlist_artwork_placeholder.dart';
import '../providers/youtube_video_preview_provider.dart';
import '../widgets/playlist_cover.dart';

class PlaylistConfirmationScreen extends ConsumerStatefulWidget {
  const PlaylistConfirmationScreen({
    super.key,
    required this.videoUrl,
    required this.onConfirm,
    required this.onCancel,
  });

  final Uri? videoUrl;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  ConsumerState<PlaylistConfirmationScreen> createState() =>
      _PlaylistConfirmationScreenState();
}

class _PlaylistConfirmationScreenState
    extends ConsumerState<PlaylistConfirmationScreen> {
  Uri? _failedThumbnail;

  static const _missingPreview = '표지와 제목을 불러올 수 없습니다.';
  static const _missingCover = '표지를 불러올 수 없습니다';

  @override
  void didUpdateWidget(covariant PlaylistConfirmationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) _failedThumbnail = null;
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.videoUrl;
    final videoId = link == null ? null : youTubeVideoId(link);
    final preview = videoId == null
        ? null
        : ref.watch(youtubeVideoPreviewProvider(videoId));
    final thumbnail = preview?.value?.thumbnailUrl;
    final title = preview?.value?.title;
    final isLoading = preview?.isLoading == true;
    final missingCover = thumbnail == null || _failedThumbnail == thumbnail;
    final resolvedTitle =
        title ?? (missingCover || isLoading ? 'YouTube 영상' : '제목을 불러올 수 없습니다.');
    final coverNotice = preview != null && missingCover && !isLoading
        ? (title == null ? _missingPreview : _missingCover)
        : null;
    const placeholder = PlaylistArtworkPlaceholder();
    final cover = switch (thumbnail) {
      Uri url when !missingCover => PlaylistCover(
        url: url,
        onError: (context, error, stackTrace) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted ||
                widget.videoUrl != link ||
                _failedThumbnail == url) {
              return;
            }
            setState(() => _failedThumbnail = url);
          });
          return placeholder;
        },
      ),
      _ when isLoading => const Center(
        child: Text('영상 정보 불러오는 중…', style: AppTheme.playlistSource),
      ),
      _ => placeholder,
    };

    return AdaptivePage(
      builder: (context, layout) => SingleChildScrollView(
        padding: EdgeInsets.only(top: layout.topSpacing(178), bottom: 24),
        child: Center(
          child: SizedBox(
            width: layout.contentWidth,
            child: Column(
              children: [
                SizedBox.square(
                  dimension: layout.artworkSize,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: ColoredBox(
                      color: AppTheme.playlistArtworkBackground,
                      child: cover,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: layout.verticalSpacing(125, minimum: 76),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          resolvedTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.playlistTitle,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      if (link != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            link.toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppTheme.playlistSource,
                          ),
                        ),
                      if (preview != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              for (final message in [
                                _missingCover,
                                _missingPreview,
                              ])
                                Visibility(
                                  visible: coverNotice == message,
                                  maintainSize: true,
                                  maintainAnimation: true,
                                  maintainState: true,
                                  child: Text(
                                    message,
                                    textAlign: TextAlign.center,
                                    style: AppTheme.playlistSource,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  link == null ? 'YouTube 영상 링크를 복사해 주세요.' : '이 플레이리스트가 맞나요?',
                  style: AppTheme.playlistQuestion,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 55),
                      backgroundColor: AppTheme.playlistConfirmBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: link == null ? null : widget.onConfirm,
                    child: const Text('확인'),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: widget.onCancel,
                  child: const Text('취소'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
