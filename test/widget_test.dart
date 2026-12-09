import 'dart:async';
import 'dart:ui' as ui;

import 'package:dubu/app/app.dart';
import 'package:dubu/app/router/app_router.dart';
import 'package:dubu/features/playlist/models/conversion_job.dart';
import 'package:dubu/features/playlist/models/playlist_conversion_result.dart';
import 'package:dubu/features/playlist/providers/playlist_conversion_result_provider.dart';
import 'package:dubu/features/playlist/providers/youtube_video_preview_provider.dart';
import 'package:dubu/features/playlist/screens/playlist_confirmation_screen.dart';
import 'package:dubu/shared/widgets/playlist_artwork_placeholder.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _convert = 'Spotify로 변환하기';

void main() {
  testWidgets('The app starts at home and resolves all playlist routes', (
    tester,
  ) async {
    await _openApp(tester);
    expect(find.text(_convert), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(DubuApp)),
    );
    final router = container.read(appRouterProvider);
    const stages = {
      AppRoute.playlistConfirmation: 'YouTube 영상 링크를 복사해 주세요.',
      AppRoute.playlistProgress: '변환 대기 중',
      AppRoute.playlistResult: '표시할 변환 결과가 없어요.',
    };

    for (final stage in stages.entries) {
      router.goNamed(stage.key);
      await tester.pump();
      await tester.pump();
      final screen = find.text(stage.value);
      expect(screen, findsOneWidget);
      final route = ModalRoute.of(tester.element(screen))!;
      expect(route.transitionDuration, Duration.zero);
      expect(route.reverseTransitionDuration, Duration.zero);
      if (stage.key == AppRoute.playlistConfirmation) {
        final confirm = find.widgetWithText(FilledButton, '확인');
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      }
    }

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_convert), findsOneWidget);
    expect(find.text('표시할 변환 결과가 없어요.'), findsNothing);
  });

  testWidgets('Home matches the mascot and button bounds in the design frame', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await _openApp(tester);

    final mascot = find.bySemanticsLabel('두부 마스코트');
    final button = find.widgetWithText(FilledButton, _convert);
    expect(tester.getRect(mascot), const Rect.fromLTWH(81, 177, 240, 240));
    final idle = find.image(const AssetImage('assets/home/dubu_idle.webp'));
    expect(idle, findsOneWidget);
    expect(MediaQuery.disableAnimationsOf(tester.element(idle)), isFalse);
    expect(tester.getRect(button), const Rect.fromLTWH(31, 535, 340, 55));
  });

  testWidgets('Conversion reads the copied link with reduced motion', (
    tester,
  ) async {
    const copiedLink = 'https://youtu.be/abc_def-123';
    _mockClipboard(tester, () => copiedLink);
    await _openApp(tester);

    await _returnFromAnotherApp(tester);
    expect(find.byType(AlertDialog), findsNothing);
    final reaction = find.image(
      const AssetImage('assets/home/dubu_youtube.webp'),
    );
    expect(reaction, findsOneWidget);
    expect(MediaQuery.disableAnimationsOf(tester.element(reaction)), isFalse);

    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    final confirmation = find.text('이 플레이리스트가 맞나요?');
    expect(confirmation, findsOneWidget);
    final route = GoRouterState.of(tester.element(confirmation));
    expect(route.extra, Uri.parse(copiedLink));
    expect(find.text(copiedLink), findsOneWidget);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text(_convert), findsOneWidget);

    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pump();
    await tester.pump();
    final progress = find.text('변환 대기 중');
    expect(progress, findsOneWidget);
    expect(
      GoRouterState.of(tester.element(progress)).extra,
      Uri.parse(copiedLink),
    );
    expect(find.text('변환을 준비하고 있어요.'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      isNull,
    );
    final progressMascot = find.image(
      const AssetImage('assets/playlist/dubu_youtube_spotify.webp'),
    );
    expect(progressMascot, findsOneWidget);
    expect(
      MediaQuery.disableAnimationsOf(tester.element(progressMascot)),
      isFalse,
    );
    expect(MediaQuery.disableAnimationsOf(tester.element(progress)), isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_convert), findsOneWidget);
    expect(progress, findsNothing);

    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    expect(find.text('이 플레이리스트가 맞나요?'), findsOneWidget);
  });

  testWidgets(
    'Progress animates at zero, fills for real progress, and stops on failure',
    (tester) async {
      final jobs = StreamController<ConversionJob>();
      addTearDown(jobs.close);
      await _openApp(tester, conversionJob: (_) => jobs.stream);
      final router = ProviderScope.containerOf(
        tester.element(find.byType(DubuApp)),
      ).read(appRouterProvider);
      router.goNamed(
        AppRoute.playlistProgress,
        extra: Uri.parse('https://youtu.be/abc_def-123'),
      );
      await tester.pump();
      final indicator = find.byType(LinearProgressIndicator);
      expect(tester.widget<LinearProgressIndicator>(indicator).value, isNull);

      jobs.add(
        const ConversionJob(
          conversionId: 'job',
          status: ConversionStatus.matching,
          processedTracks: 0,
          totalTracks: 4,
        ),
      );
      await tester.pump();
      expect(find.text('0%'), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(indicator).value, isNull);

      jobs.add(
        const ConversionJob(
          conversionId: 'job',
          status: ConversionStatus.matching,
          processedTracks: 1,
          totalTracks: 4,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('25%'), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(indicator).value, 0.25);

      jobs.add(
        const ConversionJob(
          conversionId: 'job',
          status: ConversionStatus.failed,
          error: ConversionError(
            code: 'FAILED',
            message: '변환 실패 안내',
            retryable: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('변환 실패 안내'), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(indicator).value, 0);
      final back = find.widgetWithText(TextButton, '뒤로가기');
      expect(back, findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text(_convert), findsOneWidget);
    },
  );

  testWidgets('Progress plays the local mascot loop with motion enabled', (
    tester,
  ) async {
    await _openApp(tester, disableAnimations: false);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(DubuApp)),
    ).read(appRouterProvider);
    router.goNamed(AppRoute.playlistProgress);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    const motionAsset = 'assets/playlist/dubu_youtube_spotify.webp';
    expect(find.image(const AssetImage(motionAsset)), findsOneWidget);
    final indicator = find.byType(LinearProgressIndicator);
    expect(tester.widget<LinearProgressIndicator>(indicator).value, isNull);

    await tester.runAsync(() async {
      final bytes = await rootBundle.load(motionAsset);
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      try {
        expect(codec.frameCount, greaterThan(1));
        expect(codec.repetitionCount, -1);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 480);
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    });
  });

  testWidgets('A conversion result opens the playlist and back returns home', (
    tester,
  ) async {
    final pending = Completer<PlaylistConversionResult>();
    final url = Uri.parse('https://youtu.be/abc_def-123');
    _mockClipboard(tester, () => url.toString());
    await _openApp(
      tester,
      conversionResult: (videoUrl) {
        expect(videoUrl, url);
        return pending.future;
      },
    );
    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pump();
    await tester.pump();
    expect(find.text('변환 대기 중'), findsOneWidget);

    pending.complete(
      PlaylistConversionResult(
        title: '변환된 플레이리스트',
        spotifyUrl: Uri.parse('https://open.spotify.com/playlist/abc123'),
        tracks: const [
          PlaylistTrack(title: '첫 곡', artist: '첫 아티스트'),
          PlaylistTrack(title: '두 번째 곡', artist: '두 번째 아티스트'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('변환된 플레이리스트'), findsOneWidget);
    expect(find.text('2곡'), findsOneWidget);
    expect(find.text('첫 아티스트'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('첫 곡')).dy,
      lessThan(tester.getTopLeft(find.text('두 번째 곡')).dy),
    );
    final spotify = find.widgetWithText(FilledButton, 'Spotify로 바로가기');
    expect(tester.widget<FilledButton>(spotify).onPressed, isNotNull);

    final back = find.byType(BackButton);
    expect(
      find.descendant(
        of: back,
        matching: find.byIcon(Icons.arrow_back_ios_new),
      ),
      findsOneWidget,
    );
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text(_convert), findsOneWidget);
    expect(find.text('변환 대기 중'), findsNothing);
  });

  testWidgets('Result keeps the thumbnail centered over its blurred backdrop', (
    tester,
  ) async {
    final url = Uri.parse('https://i.ytimg.com/vi/IbN3zSlDVk8/hqdefault.jpg');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final provider = ResizeImage(NetworkImage(url.toString()), width: 240);
    _cacheThumbnail(await provider.obtainKey(ImageConfiguration.empty));
    await _openApp(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(DubuApp)),
    ).read(appRouterProvider);
    router.goNamed(
      AppRoute.playlistResult,
      extra: PlaylistConversionResult(
        title: '대표 표지',
        coverUrl: url,
        tracks: [],
      ),
    );
    await tester.pumpAndSettle();

    final artwork = find.byType(FittedBox);
    final background = find.byType(ImageFiltered);
    expect(artwork, findsOneWidget);
    expect(background, findsOneWidget);
    expect(tester.getSize(artwork).aspectRatio, closeTo(16 / 9, 0.01));
    expect(tester.getSize(background).aspectRatio, 1);
    expect(tester.getCenter(artwork), tester.getCenter(background));

    final image = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image == provider,
    );
    final fallback = tester.widget<Image>(image).errorBuilder!(
      tester.element(image),
      StateError('Image unavailable'),
      null,
    );
    expect(fallback, isA<PlaylistArtworkPlaceholder>());
  });

  testWidgets(
    'Result scrolls through tracks and explains a missing Spotify link',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(402, 874);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await _openApp(tester);
      final router = ProviderScope.containerOf(
        tester.element(find.byType(DubuApp)),
      ).read(appRouterProvider);
      router.goNamed(AppRoute.playlistResult, extra: _resultFixture);
      await tester.pumpAndSettle();

      expect(find.text(_resultFixture.title), findsOneWidget);
      expect(find.text('10곡'), findsOneWidget);
      final cover = find.ancestor(
        of: find.byType(PlaylistArtworkPlaceholder).first,
        matching: find.byType(AspectRatio),
      );
      final coverSize = tester.getSize(cover);
      expect(coverSize.width, closeTo(240, 0.01));
      expect(coverSize.height, closeTo(240, 0.01));
      expect(tester.getCenter(cover).dx, closeTo(201, 0.01));
      expect(tester.getTopLeft(find.byType(BackButton)).dx, 0);
      expect(
        tester.getRect(find.byType(BackButton)).overlaps(tester.getRect(cover)),
        isFalse,
      );
      final spotify = find.widgetWithText(FilledButton, 'Spotify로 바로가기');
      expect(tester.widget<FilledButton>(spotify).onPressed, isNotNull);
      expect(tester.getSize(spotify).width, closeTo(340, 0.01));
      expect(tester.getSize(spotify).height, closeTo(55, 0.01));
      expect(
        tester.getTopLeft(spotify).dy,
        greaterThan(tester.getBottomLeft(cover).dy),
      );
      final lastTrack = find.text('내일의 노래');
      await tester.scrollUntilVisible(lastTrack, 200);
      expect(lastTrack.hitTestable(), findsOneWidget);
      final notice = find.text('열 수 있는 Spotify 플레이리스트 링크가 없어요.').hitTestable();
      final list = find.byType(CustomScrollView);
      final beforeButton = tester.getRect(spotify);
      final beforeList = tester.getRect(list);
      expect(notice, findsNothing);

      await tester.tap(spotify);
      await tester.pump();
      expect(notice, findsOneWidget);
      expect(tester.getTopLeft(notice).dy, greaterThan(beforeButton.bottom));
      expect(tester.getRect(spotify), beforeButton);
      expect(tester.getRect(list), beforeList);
      expect(find.byType(SnackBar), findsNothing);

      await tester.pump(const Duration(seconds: 2));
      await tester.tap(spotify);
      await tester.pump(const Duration(milliseconds: 2999));
      expect(notice, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(notice, findsNothing);
      expect(tester.getRect(spotify), beforeButton);
      expect(tester.getRect(list), beforeList);
    },
  );

  testWidgets('Confirmation slides and fades in and reverses on cancel', (
    tester,
  ) async {
    String? clipboardText;
    _mockClipboard(tester, () => clipboardText);
    await _openApp(tester, disableAnimations: false);
    clipboardText = 'https://youtu.be/abc_def-123';

    final confirmation = find.byType(PlaylistConfirmationScreen);
    final slide = find.ancestor(
      of: confirmation,
      matching: find.byType(SlideTransition),
    );
    final fade = find.ancestor(
      of: confirmation,
      matching: find.byType(FadeTransition),
    );

    await tester.tap(find.text(_convert));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(
      tester.widget<SlideTransition>(slide.first).position.value.dx,
      greaterThan(0),
    );
    expect(
      tester.widget<FadeTransition>(fade.first).opacity.value,
      inExclusiveRange(0, 1),
    );

    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.widget<SlideTransition>(slide.first).position.value,
      Offset.zero,
    );
    expect(tester.widget<FadeTransition>(fade.first).opacity.value, 1);

    await tester.tap(find.text('취소'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(
      tester.widget<SlideTransition>(slide.first).position.value.dx,
      greaterThan(0),
    );
    expect(
      tester.widget<FadeTransition>(fade.first).opacity.value,
      inExclusiveRange(0, 1),
    );

    await tester.pump(const Duration(milliseconds: 150));
    expect(confirmation, findsNothing);
    expect(find.text(_convert), findsOneWidget);
  });

  testWidgets(
    'Android retries the initial clipboard read after focus settles',
    (tester) async {
      var reads = 0;
      _mockClipboard(
        tester,
        () => reads++ == 0 ? null : 'https://youtu.be/qF2q5yP0uOk',
      );
      await _openApp(tester, disableAnimations: false, settle: false);

      final reaction = find.image(
        const AssetImage('assets/home/dubu_youtube.webp'),
      );
      expect(reaction, findsNothing);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(reaction, findsOneWidget);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets('A newly copied link plays one reaction and returns to idle', (
    tester,
  ) async {
    String? clipboardText;
    _mockClipboard(tester, () => clipboardText);
    await _openApp(tester, disableAnimations: false);

    const animation = AssetImage('assets/home/dubu_youtube.webp');
    final reaction = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image == animation,
    );
    expect(reaction, findsNothing);

    for (final text in [
      'some plain text',
      'https://example.com',
      'https://youtube.com.example.com/watch?v=abc_def-123',
      'https://www.youtube.com/playlist?list=example',
    ]) {
      clipboardText = text;
      await _returnFromAnotherApp(tester);
      expect(reaction, findsNothing);
    }

    clipboardText = 'https://www.youtube.com/watch?v=qF2q5yP0uOk';
    await _returnFromAnotherApp(tester);
    expect(reaction, findsOneWidget);

    final image = tester.widget<Image>(reaction);
    image.frameBuilder!(
      tester.element(reaction),
      const SizedBox.shrink(),
      0,
      false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 4300));
    expect(reaction, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 150));
    expect(reaction, findsNothing);

    await _returnFromAnotherApp(tester);
    expect(reaction, findsNothing);

    clipboardText = 'https://youtu.be/xyz_def-456';
    await _returnFromAnotherApp(tester);
    expect(reaction, findsOneWidget);
  });

  testWidgets(
    'iOS checks a changed clipboard without a background transition',
    (tester) async {
      const channel = MethodChannel('dubu/clipboard');
      final messenger = tester.binding.defaultBinaryMessenger;
      int? revision;
      String? url;
      final observedRevisions = <int?>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'webLink');
        observedRevisions.add(revision);
        return url == null ? null : {'revision': revision, 'url': url};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await _openApp(tester, disableAnimations: false);
      const asset = AssetImage('assets/home/dubu_youtube.webp');
      final reaction = find.byWidgetPredicate(
        (widget) => widget is Image && widget.image == asset,
      );
      expect(reaction, findsNothing);

      Future<void> pasteboardChanged() async {
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('webLinkChanged'),
          ),
          null,
        );
        await tester.pump();
        await tester.pump();
      }

      for (final invalid in [
        'https://example.com',
        'https://youtu.be/short',
        'https://youtube.com.example.com/watch?v=qF2q5yP0uOk',
      ]) {
        revision = (revision ?? 0) + 1;
        url = invalid;
        await pasteboardChanged();
        expect(reaction, findsNothing);
      }

      revision = 4;
      url = 'https://www.youtube.com/watch?v=qF2q5yP0uOk';
      await pasteboardChanged();
      expect(reaction, findsOneWidget);
      expect(tester.widget<Image>(reaction).key, const ValueKey<Object>(4));

      revision = 5;
      url = 'https://youtu.be/xyz_def-456';
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(observedRevisions, contains(5));
      expect(tester.widget<Image>(reaction).key, const ValueKey<Object>(5));
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('Confirmation loads the video preview for the copied link', (
    tester,
  ) async {
    const videoId = 'abc_def-123';
    const title = '테스트 영상 이름이 두 줄을 넘어갈 정도로 긴 영상 제목입니다.';
    const link = 'https://youtu.be/$videoId?si=long-clipboard-share-parameter';
    final thumbnail = Uri.parse(
      'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
    );
    _provideThumbnail(thumbnail);
    final pending = Completer<YouTubeVideoPreview>();
    _mockClipboard(tester, () => link);
    await _openApp(
      tester,
      preview: (id) {
        expect(id, videoId);
        return pending.future;
      },
    );

    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    final loading = find.text('영상 정보 불러오는 중…');
    expect(loading, findsOneWidget);
    final cover = find.ancestor(of: loading, matching: find.byType(ClipRRect));
    final coverSize = tester.getSize(cover);

    pending.complete(
      YouTubeVideoPreview(title: title, thumbnailUrl: thumbnail),
    );
    await tester.pumpAndSettle();

    final renderedTitle = tester.widget<Text>(find.text(title));
    final renderedLink = tester.widget<Text>(find.text(link));
    expect(renderedTitle.maxLines, 2);
    expect(renderedTitle.overflow, TextOverflow.ellipsis);
    expect(renderedLink.maxLines, 1);
    expect(renderedLink.overflow, TextOverflow.ellipsis);
    expect(find.text('영상 정보 불러오는 중…'), findsNothing);
    final image = find.byWidgetPredicate(
      (widget) =>
          widget is Image && widget.image == NetworkImage(thumbnail.toString()),
    );
    expect(image, findsOneWidget);
    expect(tester.widget<Image>(image).fit, BoxFit.contain);
    expect(coverSize.width, coverSize.height);
    expect(tester.getSize(image), coverSize);
    final artwork = find.descendant(
      of: image,
      matching: find.byType(FittedBox),
    );
    expect(tester.getSize(artwork).width, coverSize.width);
    expect(
      tester.getSize(artwork).height,
      closeTo(coverSize.width * 9 / 16, 0.01),
    );
    final backdrop = find.descendant(
      of: image,
      matching: find.byType(ImageFiltered),
    );
    expect(tester.getSize(backdrop), coverSize);
  });

  testWidgets('Preview errors leave the source link and confirmation usable', (
    tester,
  ) async {
    const link = 'https://youtu.be/abc_def-123';
    _mockClipboard(tester, () => link);
    await _openApp(tester, preview: (_) async => throw StateError('offline'));

    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    expect(find.text('YouTube 영상'), findsOneWidget);
    expect(find.text('표지와 제목을 불러올 수 없습니다.').hitTestable(), findsOneWidget);
    expect(find.text(link), findsOneWidget);

    await tester.tap(find.text('확인'));
    await tester.pump();
    await tester.pump();
    expect(find.text('변환 대기 중'), findsOneWidget);
  });

  testWidgets('A missing cover keeps the video title visible', (tester) async {
    _mockClipboard(tester, () => 'https://youtu.be/abc_def-123');
    await _openApp(
      tester,
      preview: (_) async => const YouTubeVideoPreview(title: '원본 제목'),
    );

    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    expect(find.text('원본 제목'), findsOneWidget);
    expect(find.text('표지를 불러올 수 없습니다').hitTestable(), findsOneWidget);
    expect(find.byType(PlaylistArtworkPlaceholder), findsOneWidget);
    expect(find.byIcon(Icons.music_note), findsOneWidget);
  });

  testWidgets('The title message changes if the only thumbnail also fails', (
    tester,
  ) async {
    final thumbnail = Uri.parse(
      'https://i.ytimg.com/vi/abc_def-123/title-missing.jpg',
    );
    _provideThumbnail(thumbnail);
    _mockClipboard(tester, () => 'https://youtu.be/abc_def-123');
    await _openApp(
      tester,
      preview: (_) async => YouTubeVideoPreview(thumbnailUrl: thumbnail),
    );

    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    expect(find.text('제목을 불러올 수 없습니다.'), findsOneWidget);
    final image = find.byWidgetPredicate(
      (widget) =>
          widget is Image && widget.image == NetworkImage(thumbnail.toString()),
    );
    expect(image, findsOneWidget);

    tester.widget<Image>(image).errorBuilder!(
      tester.element(image),
      StateError('Image unavailable'),
      null,
    );
    tester.binding.scheduleFrame();
    await tester.pump();
    await tester.pump();
    expect(find.text('YouTube 영상'), findsOneWidget);
    expect(find.text('표지와 제목을 불러올 수 없습니다.').hitTestable(), findsOneWidget);
    expect(find.text('제목을 불러올 수 없습니다.'), findsNothing);
  });

  for (final (size, textScale) in [
    (const Size(320, 568), 1.0),
    (const Size(740, 320), 2.0),
    (const Size(1024, 768), 1.0),
  ]) {
    testWidgets(
      'Playlist flow fits ${size.width} × ${size.height} at ${textScale}x text',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.view.padding = const FakeViewPadding(
          left: 20,
          top: 16,
          bottom: 12,
        );
        tester.platformDispatcher.textScaleFactorTestValue = textScale;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        _mockClipboard(tester, () => 'https://youtu.be/abc_def-123');
        final completion = Completer<PlaylistConversionResult>();
        await _openApp(
          tester,
          preview: (_) async => const YouTubeVideoPreview(title: '플레이리스트 이름'),
          conversionResult: (_) => completion.future,
        );

        Future<void> tapButton(String label) async {
          final button = find.widgetWithText(FilledButton, label);
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          expect(button.hitTestable(), findsOneWidget);
          await tester.tap(button);
          await tester.pump();
          await tester.pump();
          expect(tester.takeException(), isNull);
        }

        await tapButton(_convert);
        await tapButton('확인');
        expect(find.text('결과 화면 테스트'), findsNothing);
        completion.complete(_resultFixture);
        await tester.pumpAndSettle();
        final spotify = find.widgetWithText(FilledButton, 'Spotify로 바로가기');
        await tester.scrollUntilVisible(spotify, 160);
        expect(spotify.hitTestable(), findsOneWidget);
        expect(tester.getRect(spotify).left, greaterThanOrEqualTo(20));
        expect(tester.getRect(spotify).right, lessThanOrEqualTo(size.width));
        expect(find.byType(BackButton).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Clipboard guidance appears below the button and allows retry', (
    tester,
  ) async {
    String? clipboardText;
    _mockClipboard(tester, () => clipboardText);
    await _openApp(tester);

    final button = find.widgetWithText(FilledButton, _convert);
    final guidance = find.text('YouTube 영상 링크를 복사해 주세요.').hitTestable();
    final buttonBounds = tester.getRect(button);
    expect(guidance, findsNothing);

    await tester.tap(button);
    await tester.pump();
    expect(guidance, findsOneWidget);
    expect(
      tester.getTopLeft(guidance).dy,
      tester.getBottomLeft(button).dy + 12,
    );
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('이 플레이리스트가 맞나요?'), findsNothing);
    expect(tester.getRect(button), buttonBounds);
    await tester.pump(const Duration(milliseconds: 2999));
    expect(guidance, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(guidance, findsNothing);
    expect(tester.getRect(button), buttonBounds);

    clipboardText = 'https://youtube.com.example.com/watch?v=abc_def-123';
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(guidance, findsOneWidget);
    expect(find.text('이 플레이리스트가 맞나요?'), findsNothing);

    clipboardText = 'https://www.youtube.com/watch?v=abc_def-123';
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('이 플레이리스트가 맞나요?'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(guidance, findsNothing);
  });
}

final _resultFixture = PlaylistConversionResult(
  title: '테스트 플레이리스트',
  tracks: [
    for (var i = 1; i < 10; i++)
      PlaylistTrack(title: '테스트 곡 $i', artist: '테스트 아티스트'),
    const PlaylistTrack(title: '내일의 노래', artist: '테스트 아티스트'),
  ],
);

void _provideThumbnail(Uri thumbnail) {
  _cacheThumbnail(NetworkImage(thumbnail.toString()));
}

void _cacheThumbnail(Object key) {
  final cache = PaintingBinding.instance.imageCache;
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(480, 360);
  picture.dispose();
  cache.putIfAbsent(
    key,
    () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))),
  );
  addTearDown(() => cache.evict(key));
}

Future<void> _openApp(
  WidgetTester tester, {
  bool disableAnimations = true,
  bool settle = true,
  Future<YouTubeVideoPreview> Function(String videoId)? preview,
  Future<PlaylistConversionResult?> Function(Uri videoUrl)? conversionResult,
  Stream<ConversionJob> Function(Uri videoUrl)? conversionJob,
}) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: disableAnimations);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        playlistConversionJobProvider.overrideWith(
          (ref, videoUrl) =>
              conversionJob?.call(videoUrl) ?? Stream.value(_queued(videoUrl)),
        ),
        if (conversionResult != null)
          playlistConversionResultProvider.overrideWith(
            (ref, videoUrl) => conversionResult(videoUrl),
          ),
        youtubeVideoPreviewProvider.overrideWith(
          (ref, videoId) =>
              preview?.call(videoId) ??
              Future.value(const YouTubeVideoPreview()),
        ),
      ],
      child: const DubuApp(),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// A job that has just been accepted, matching the backend's 202 response.
ConversionJob _queued(Uri videoUrl) {
  return ConversionJob(
    conversionId: '00000000-0000-4000-8000-000000000000',
    status: ConversionStatus.queued,
    videoTitle: '테스트 영상',
    pollAfterMs: 2000,
  );
}

Future<void> _returnFromAnotherApp(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
  await tester.pump();
}

List<String> _mockClipboard(WidgetTester tester, String? Function() text) {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method.startsWith('Clipboard.')) calls.add(call.method);
    if (call.method == 'Clipboard.getData') {
      final value = text();
      return value == null ? null : {'text': value};
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}
