import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/screens/home_screen.dart';
import '../../features/leaderboard/screens/leaderboard_screen.dart';
import '../../features/playlist/models/playlist_conversion_result.dart';
import '../../features/playlist/screens/playlist_confirmation_screen.dart';
import '../../features/playlist/screens/playlist_progress_screen.dart';
import '../../features/playlist/screens/playlist_result_screen.dart';

abstract final class AppRoute {
  static const home = 'home';
  static const leaderboard = 'leaderboard';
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
          onLeaderboard: () => context.goNamed(AppRoute.leaderboard),
          onContinue: (context, link) =>
              context.goNamed(AppRoute.playlistConfirmation, extra: link),
        ),
        routes: [
          GoRoute(
            name: AppRoute.leaderboard,
            path: 'leaderboard',
            pageBuilder: (context, state) => _transitionPage(
              context,
              state,
              LeaderboardScreen(onBack: () => context.pop()),
            ),
          ),
          GoRoute(
            name: AppRoute.playlistConfirmation,
            path: 'playlist/confirm',
            pageBuilder: (context, state) {
              final extra = state.extra;
              final videoUrl = extra is Uri ? extra : null;
              return _transitionPage(
                context,
                state,
                PlaylistConfirmationScreen(
                  videoUrl: videoUrl,
                  onConfirm: () => context.goNamed(
                    AppRoute.playlistProgress,
                    extra: videoUrl,
                  ),
                  onCancel: () => context.pop(),
                ),
              );
            },
          ),
          GoRoute(
            name: AppRoute.playlistProgress,
            path: 'playlist/progress',
            pageBuilder: (context, state) {
              final extra = state.extra;
              void showResult(PlaylistConversionResult result) {
                context.goNamed(AppRoute.playlistResult, extra: result);
              }

              return _transitionPage(
                context,
                state,
                PlaylistProgressScreen(
                  videoUrl: extra is Uri ? extra : null,
                  onBack: () => context.pop(),
                  onComplete: showResult,
                ),
              );
            },
          ),
          GoRoute(
            name: AppRoute.playlistResult,
            path: 'playlist/result',
            pageBuilder: (context, state) {
              final extra = state.extra;
              return _transitionPage(
                context,
                state,
                PlaylistResultScreen(
                  result: extra is PlaylistConversionResult ? extra : null,
                  onBack: () => context.pop(),
                ),
              );
            },
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

CustomTransitionPage<void> _transitionPage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    name: state.name,
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260),
    reverseTransitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;

      final progress = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: progress,
        child: SlideTransition(
          position: progress.drive(
            Tween(begin: const Offset(0.07, 0), end: Offset.zero),
          ),
          textDirection: Directionality.of(context),
          child: child,
        ),
      );
    },
  );
}
