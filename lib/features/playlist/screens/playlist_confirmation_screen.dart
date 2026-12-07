import 'dart:ui' show ImageFilter, TileMode;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/youtube_link.dart';
import '../../../shared/widgets/adaptive_page.dart';
import '../providers/youtube_video_preview_provider.dart';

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

  static const _emptyCover = Center(
    child: Text('표지', style: AppTheme.playlistCoverLabel),
  );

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
    final coverError = Center(
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Text(
          title == null ? '표지와 제목을 불러올 수 없습니다.' : '표지를 불러올 수 없습니다',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black, fontSize: 16),
        ),
      ),
    );
    final cover = switch (thumbnail) {
      Uri url when !missingCover => Image.network(
        url.toString(),
        fit: BoxFit.contain,
        semanticLabel: '원본 영상 썸네일',
        frameBuilder: (context, child, frame, _) {
          if (frame == null) return child;

          // Crop the top and bottom padding of YouTube's 4:3 preview image.
          final artwork = url.path.endsWith('/hqdefault.jpg')
              ? Center(
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: FittedBox(
                      fit: BoxFit.cover,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(width: 480, height: 360, child: child),
                    ),
                  ),
                )
              : child;

          return Stack(
            fit: StackFit.expand,
            children: [
              ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 14,
                  sigmaY: 14,
                  tileMode: TileMode.clamp,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: NetworkImage(url.toString()),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              artwork,
            ],
          );
        },
        errorBuilder: (context, error, stackTrace) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted ||
                widget.videoUrl != link ||
                _failedThumbnail == url) {
              return;
            }
            setState(() => _failedThumbnail = url);
          });
          return coverError;
        },
      ),
      _ when isLoading => const Center(
        child: Text('영상 정보 불러오는 중…', style: TextStyle(color: Colors.black)),
      ),
      _ when preview != null => coverError,
      _ => _emptyCover,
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
                    child: ColoredBox(color: Colors.white, child: cover),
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
