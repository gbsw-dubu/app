import 'package:dubu/app/app.dart';
import 'package:dio/dio.dart';
import 'package:dubu/app/theme/app_theme.dart';
import 'package:dubu/core/network/dio_client.dart';
import 'package:dubu/features/leaderboard/models/leaderboard.dart';
import 'package:dubu/features/leaderboard/providers/leaderboard_provider.dart';
import 'package:dubu/features/leaderboard/screens/leaderboard_screen.dart';
import 'package:dubu/features/leaderboard/widgets/leaderboard_rankings.dart';
import 'package:dubu/features/leaderboard/widgets/ranked_playlist_artwork.dart';
import 'package:dubu/main.dart' as app;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _recommendation = '이런 느낌은 어때요?';
const _showsEmptyCard = bool.fromEnvironment(
  'SHOW_EMPTY_LEADERBOARD_CARD',
  defaultValue: kDebugMode,
);

void main() {
  testWidgets(
    'The debug app shows the same fixture on home and in the daily leaderboard',
    (tester) async {
      _configureViewport(tester);
      app.main();
      await tester.pumpAndSettle();

      const daily = '새벽 두 시, 조용한 재즈';
      expect(find.text(daily), findsOneWidget);
      await tester.tap(find.text(_recommendation));
      await tester.pumpAndSettle();

      expect(find.text('오늘의 베스트 플레이리스트'), findsOneWidget);
      expect(find.text(daily).hitTestable(), findsOneWidget);
      expect(find.text('이번 주'), findsNothing);
      final arrow = tester.widget<Icon>(find.byIcon(Icons.arrow_forward));
      expect(arrow.color, AppTheme.playlistConfirmBlue);
      expect(
        find.descendant(
          of: find.byType(BackButton),
          matching: find.byIcon(Icons.arrow_back_ios_new),
        ),
        findsOneWidget,
      );

      final firstPlace = find.text(daily).hitTestable();
      final podiumPosition = tester.getCenter(firstPlace);
      final firstRow = find.text('아침을 여는 어쿠스틱').hitTestable();
      final rowPosition = tester.getCenter(firstRow);
      await tester.drag(firstPlace, const Offset(0, -110));
      await tester.pumpAndSettle();
      expect(tester.getCenter(firstRow), rowPosition);

      final scrollable = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('하루를 마무리하는 기타'),
        280,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('하루를 마무리하는 기타').hitTestable(), findsOneWidget);
      expect(tester.getCenter(firstPlace), podiumPosition);

      final pager = find.byType(LeaderboardScreen);
      await tester.drag(pager, const Offset(-350, 0));
      await tester.pumpAndSettle();
      expect(find.text('한강을 걸으며 듣는 노래').hitTestable(), findsOneWidget);
      await tester.drag(pager, const Offset(-350, 0));
      await tester.pumpAndSettle();
      expect(find.text('시험 끝나고 듣는 신나는 팝').hitTestable(), findsOneWidget);
    },
    skip: !const bool.fromEnvironment(
      'USE_MOCK_LEADERBOARD',
      defaultValue: true,
    ),
  );

  testWidgets(
    'Shows the empty card only when enabled and opens the daily leaderboard',
    (tester) async {
      await _openApp(tester, {});
      final card = find.text(_recommendation);
      expect(card, _showsEmptyCard ? findsOneWidget : findsNothing);
      if (!_showsEmptyCard) {
        await tester.tap(find.byTooltip('리더보드'));
        await tester.pumpAndSettle();
        expect(find.text('오늘의 베스트 플레이리스트'), findsOneWidget);
        expect(find.text('아직 집계된 플레이리스트가 없어요.'), findsOneWidget);
        return;
      }
      expect(find.text('아직 추천할 플레이리스트가 없어요'), findsOneWidget);

      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('오늘의 베스트 플레이리스트'), findsOneWidget);
      expect(find.text('아직 집계된 플레이리스트가 없어요.'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.drag(card, const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(card, findsNothing);

      await tester.tap(find.byTooltip('리더보드'));
      await tester.pumpAndSettle();
      expect(find.text('오늘의 베스트 플레이리스트'), findsOneWidget);
    },
  );

  testWidgets('Recommends rank 1 and swipes across all three periods', (
    tester,
  ) async {
    await _openApp(tester, {
      LeaderboardPeriod.day: const [
        RankedPlaylist(rank: 2, name: '일간 2위'),
        RankedPlaylist(rank: 1, name: '일간 1위'),
      ],
      LeaderboardPeriod.week: const [RankedPlaylist(rank: 1, name: '주간 1위')],
      LeaderboardPeriod.month: const [RankedPlaylist(rank: 1, name: '월간 1위')],
    });
    expect(find.text('일간 1위'), findsOneWidget);
    expect(find.text('일간 2위'), findsNothing);

    final card = find.text(_recommendation);
    await tester.drag(card, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(card, findsNothing);

    await tester.tap(find.byTooltip('리더보드'));
    await tester.pumpAndSettle();
    expect(find.text('일간 1위'), findsOneWidget);

    final pager = find.byType(LeaderboardScreen);
    await tester.drag(pager, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('이번 주의 베스트 플레이리스트').hitTestable(), findsOneWidget);
    expect(find.text('주간 1위').hitTestable(), findsOneWidget);
    await tester.drag(pager, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('이번 달의 베스트 플레이리스트').hitTestable(), findsOneWidget);
    expect(find.text('월간 1위').hitTestable(), findsOneWidget);
  });

  testWidgets('Plays the daily intro once per revision and app session', (
    tester,
  ) async {
    final entries = {
      LeaderboardPeriod.day: const [
        RankedPlaylist(rank: 1, name: '같은 플리', videoId: 'first'),
      ],
    };
    await _openApp(tester, entries, disableAnimations: false);

    final ranking = find.byType(LeaderboardRankings);
    bool playsIntro() => tester.widget<LeaderboardRankings>(ranking).playIntro;

    Future<void> openLeaderboard() async {
      await tester.tap(find.byTooltip('리더보드'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
    }

    await openLeaderboard();
    expect(playsIntro(), isTrue);

    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await openLeaderboard();
    expect(playsIntro(), isFalse);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(DubuApp)),
      listen: false,
    );
    final daily = leaderboardProvider(LeaderboardPeriod.day);
    entries[LeaderboardPeriod.day] = [...entries[LeaderboardPeriod.day]!];
    container.invalidate(daily);
    await tester.pump();
    await tester.pump();
    expect(playsIntro(), isFalse);

    entries[LeaderboardPeriod.day] = const [
      RankedPlaylist(rank: 1, name: '같은 플리', videoId: 'replacement'),
    ];
    container.invalidate(daily);
    await tester.pump();
    await tester.pump();
    expect(playsIntro(), isTrue);
    await tester.pump(const Duration(milliseconds: 810));
    expect(
      find.image(const AssetImage('assets/home/dubu_surprise.webp')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await _openApp(tester, entries, disableAnimations: false);
    await openLeaderboard();
    expect(playsIntro(), isTrue);
  });

  testWidgets('Refreshes when the server announces its next update', (
    tester,
  ) async {
    final dio = Dio();
    addTearDown(() => dio.close(force: true));
    var requests = 0;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests++;
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                if (requests == 1)
                  'nextUpdateAt': DateTime.now()
                      .toUtc()
                      .add(const Duration(seconds: 1))
                      .toIso8601String(),
                'entries': [
                  {
                    'rank': 1,
                    'video': {'videoId': 'video-$requests'},
                    'playlist': {'name': '플리 $requests'},
                  },
                ],
              },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWithValue(dio)],
        child: Consumer(
          builder: (context, ref, _) {
            final rankings = ref.watch(
              leaderboardProvider(LeaderboardPeriod.day),
            );
            return Text(
              rankings.value?.first.name ?? '불러오는 중',
              textDirection: TextDirection.ltr,
            );
          },
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('플리 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('플리 2'), findsOneWidget);
    expect(requests, 2);
  });

  testWidgets('All period titles fit on one line between the buttons', (
    tester,
  ) async {
    await _openApp(tester, {});
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('리더보드'));
    await tester.pumpAndSettle();

    for (final period in ['오늘', '이번 주', '이번 달']) {
      final title = find.text('$period의 베스트 플레이리스트');
      final text = tester.widget<Text>(title);
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
      final bounds = tester.getRect(title);
      final back = tester.getRect(find.byType(BackButton));
      final arrow = tester.getRect(
        find.byTooltip(period == '이번 달' ? '이전 기간' : '다음 기간'),
      );
      expect(bounds.left, greaterThanOrEqualTo(back.right));
      expect(bounds.right, lessThanOrEqualTo(arrow.left));
      if (period != '이번 달') {
        await tester.tap(find.byTooltip('다음 기간'));
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('Only the title slides when changing periods', (tester) async {
    await _openApp(tester, {
      LeaderboardPeriod.day: const [
        RankedPlaylist(rank: 1, name: '일간 1위'),
        RankedPlaylist(rank: 4, name: '일간 4위'),
      ],
      LeaderboardPeriod.week: const [
        RankedPlaylist(rank: 1, name: '주간 1위'),
        RankedPlaylist(rank: 4, name: '주간 4위'),
      ],
    }, disableAnimations: false);
    await tester.tap(find.byTooltip('리더보드'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 8300));
    final covers = find.byType(RankedPlaylistArtwork);
    final firstCover = tester.getCenter(covers.first);

    final screen = find.byType(LeaderboardScreen);
    await tester.drag(screen, const Offset(-300, 0));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final title = find.text('이번 주의 베스트 플레이리스트');
    expect(find.text('오늘의 베스트 플레이리스트'), findsOneWidget);
    expect(tester.getCenter(title).dx, greaterThan(firstCover.dx));
    expect(tester.getCenter(covers.first).dx, closeTo(firstCover.dx, 1));
    expect(find.text('주간 1위').hitTestable(), findsOneWidget);
    expect(find.text('주간 4위').hitTestable(), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getCenter(title).dx, closeTo(firstCover.dx, 1));
    expect(find.text('주간 4위').hitTestable(), findsOneWidget);
    expect(find.text('오늘의 베스트 플레이리스트'), findsNothing);

    await tester.drag(screen, const Offset(300, 0));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 850));
    expect(find.text('일간 1위').hitTestable(), findsOneWidget);
    expect(find.text('일간 4위').hitTestable(), findsOneWidget);
    expect(
      find.image(const AssetImage('assets/home/dubu_surprise.webp')),
      findsNothing,
    );
  });

  testWidgets(
    'Covers land before labels and Dubu climbs, glances, then idles on the cover',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LeaderboardRankings(
              entries: [
                for (var rank = 1; rank <= 20; rank++)
                  RankedPlaylist(
                    rank: rank,
                    name: '플리 $rank',
                    channel: '채널 $rank',
                  ),
              ],
              playIntro: true,
            ),
          ),
        ),
      );

      final idle = find.image(const AssetImage('assets/home/dubu_idle.webp'));
      final surprise = find.image(
        const AssetImage('assets/home/dubu_surprise.webp'),
      );
      final climb = find.image(const AssetImage('assets/home/dubu_climb.webp'));
      final covers = find.byType(RankedPlaylistArtwork);
      Finder visibleRank(int rank) => find.text('플리 $rank').hitTestable();

      final firstName = tester.getCenter(find.text('플리 1'));
      final secondName = tester.getCenter(find.text('플리 2'));
      final firstCover = covers.at(1);
      bool coverStarted(Finder cover) => tester
          .widget<Visibility>(
            find.ancestor(of: cover, matching: find.byType(Visibility)),
          )
          .visible;
      expect(tester.getCenter(idle).dx, closeTo(firstName.dx, 1));
      final startingFeet = tester.getBottomLeft(idle).dy;
      expect(visibleRank(1), findsNothing);
      expect(coverStarted(firstCover), isFalse);

      await tester.pump(const Duration(milliseconds: 810));
      expect(surprise, findsOneWidget);
      expect(tester.getCenter(surprise).dx, lessThan(firstName.dx));
      expect(coverStarted(firstCover), isTrue);
      expect(visibleRank(1), findsNothing);
      expect(find.text('채널 1').hitTestable(), findsNothing);
      final fallingTop = tester.getTopLeft(firstCover).dy;

      await tester.pump(const Duration(milliseconds: 90));
      expect(tester.getTopLeft(firstCover).dy, greaterThan(fallingTop));
      final compressedCover = tester.getRect(firstCover);
      expect(visibleRank(1), findsNothing);

      await tester.pump(const Duration(milliseconds: 75));
      expect(visibleRank(1), findsOneWidget);
      expect(find.text('채널 1').hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 285));
      expect(find.text('채널 1').hitTestable(), findsOneWidget);
      expect(
        tester.getRect(firstCover).height,
        greaterThan(compressedCover.height),
      );
      expect(startingFeet, closeTo(tester.getCenter(visibleRank(1)).dy, 12));
      expect(tester.getCenter(surprise).dx, closeTo(secondName.dx, 1));

      final retreatFeet = tester.getBottomLeft(surprise).dy;
      await tester.pump(const Duration(milliseconds: 370));
      final beforeImpact = tester.getRect(idle);
      expect(beforeImpact.bottom, closeTo(retreatFeet, 1));
      expect(visibleRank(2), findsNothing);
      await tester.pump(const Duration(milliseconds: 60));
      final afterImpact = tester.getRect(idle);
      expect(afterImpact.top, greaterThan(beforeImpact.top));
      expect(afterImpact.bottom, greaterThan(beforeImpact.bottom));
      expect(afterImpact.height, lessThan(beforeImpact.height * .6));
      expect(visibleRank(2), findsNothing);
      await tester.pump(const Duration(milliseconds: 120));
      expect(visibleRank(2), findsOneWidget);
      expect(visibleRank(3), findsNothing);

      await tester.pump(const Duration(milliseconds: 450));
      expect(coverStarted(covers.at(2)), isTrue);
      expect(visibleRank(3), findsNothing);
      await tester.pump(const Duration(milliseconds: 400));
      expect(visibleRank(3), findsOneWidget);
      expect(visibleRank(4), findsNothing);
      expect(climb, findsOneWidget);
      expect(idle, findsNothing);

      final transform = find
          .ancestor(of: climb, matching: find.byType(Transform))
          .first;
      final gripping = tester.widget<Transform>(transform).transform.clone();
      await tester.pump(const Duration(milliseconds: 1350));
      expect(visibleRank(4), findsOneWidget);
      expect(climb, findsOneWidget);
      expect(tester.widget<Transform>(transform).transform, isNot(gripping));

      await tester.pump(const Duration(milliseconds: 3100));
      expect(climb, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1150));
      expect(climb, findsNothing);
      expect(idle, findsOneWidget);
      final secondCoverTop = tester.getTopLeft(covers.first).dy;
      expect(tester.getBottomLeft(idle).dy, closeTo(secondCoverTop + 5, 1));

      for (final title in ['플리 1', '채널 1', '플리 4', '채널 4']) {
        final text = tester.widget<Text>(find.text(title));
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
      }
      await tester.scrollUntilVisible(find.text('플리 20'), 280);
      await tester.pumpAndSettle();
      expect(visibleRank(20), findsOneWidget);
    },
  );
}

Future<void> _openApp(
  WidgetTester tester,
  Map<LeaderboardPeriod, List<RankedPlaylist>> entries, {
  bool disableAnimations = true,
}) async {
  _configureViewport(tester, disableAnimations: disableAnimations);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leaderboardProvider.overrideWith(
          (ref, period) async => entries[period] ?? [],
        ),
      ],
      child: const DubuApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void _configureViewport(WidgetTester tester, {bool disableAnimations = true}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(402, 874);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: disableAnimations);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}
