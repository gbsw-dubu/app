import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../models/leaderboard.dart';
import '../services/leaderboard_service.dart';

final leaderboardProvider = FutureProvider.autoDispose
    .family<List<RankedPlaylist>, LeaderboardPeriod>((ref, period) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final snapshot = await LeaderboardService(
        ref.watch(dioProvider),
      ).fetch(period, cancelToken: cancelToken);
      final nextUpdateAt = snapshot.nextUpdateAt;
      if (ref.mounted && nextUpdateAt != null) {
        final untilUpdate = nextUpdateAt.difference(DateTime.now());
        // Allow the server's scheduled calculation to publish its result.
        final delay = untilUpdate + const Duration(seconds: 5);
        final timer = Timer(
          delay > Duration.zero ? delay : const Duration(minutes: 1),
          ref.invalidateSelf,
        );
        ref.onDispose(timer.cancel);
      }
      return snapshot.entries;
    }, retry: (_, _) => null);

/// Lives for the app's ProviderScope, including across leaderboard routes.
final leaderboardIntroHistoryProvider = Provider<LeaderboardIntroHistory>(
  (_) => LeaderboardIntroHistory(),
);

class LeaderboardIntroHistory {
  String? _lastDailyRevision;

  bool presentDaily(String revision) {
    if (_lastDailyRevision == revision) return false;
    _lastDailyRevision = revision;
    return true;
  }
}
