import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/screens/home_screen.dart';
import '../../features/playlist/screens/playlist_stage_screen.dart';

abstract final class AppRoute {
  static const home = 'home';
  static const playlistConfirmation = 'playlist-confirmation';
  static const playlistProgress = 'playlist-progress';
  static const playlistResult = 'playlist-result';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        name: AppRoute.home,
        path: '/',
        builder: (context, state) => HomeScreen(
          onContinue: (context, link) async {
            await context.pushNamed<void>(
              AppRoute.playlistConfirmation,
              extra: link,
            );
          },
        ),
        routes: [
          GoRoute(
            name: AppRoute.playlistConfirmation,
            path: 'playlist/confirm',
            builder: (context, state) =>
                const PlaylistStageScreen(title: '플레이리스트 확인'),
          ),
          GoRoute(
            name: AppRoute.playlistProgress,
            path: 'playlist/progress',
            builder: (context, state) =>
                const PlaylistStageScreen(title: '변환 진행'),
          ),
          GoRoute(
            name: AppRoute.playlistResult,
            path: 'playlist/result',
            builder: (context, state) =>
                const PlaylistStageScreen(title: '변환 결과'),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
