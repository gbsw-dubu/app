import 'package:dio/dio.dart';

import '../models/leaderboard.dart';

class LeaderboardService {
  const LeaderboardService(this._dio);

  final Dio _dio;

  Future<({List<RankedPlaylist> entries, DateTime? nextUpdateAt})> fetch(
    LeaderboardPeriod period, {
    required CancelToken cancelToken,
  }) async {
    final response = await _dio.get<Object?>(
      'api/v1/leaderboards/${period.name}',
      cancelToken: cancelToken,
    );
    final data = response.data;
    final entries = data is Map ? data['entries'] : null;
    if (entries is! List) {
      throw const FormatException('Expected leaderboard entries.');
    }
    final ranked = [for (final entry in entries) RankedPlaylist.fromJson(entry)]
      ..sort((a, b) => a.rank.compareTo(b.rank));
    final nextUpdate = (data as Map)['nextUpdateAt'];
    return (
      entries: ranked,
      nextUpdateAt: nextUpdate is String ? DateTime.tryParse(nextUpdate) : null,
    );
  }
}
