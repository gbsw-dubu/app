import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'features/leaderboard/providers/leaderboard_provider.dart';
import 'features/leaderboard/providers/mock_leaderboard.dart';

const _useMockLeaderboard =
    kDebugMode &&
    bool.fromEnvironment('USE_MOCK_LEADERBOARD', defaultValue: true);

void main() {
  runApp(
    ProviderScope(
      overrides: [
        if (_useMockLeaderboard)
          leaderboardProvider.overrideWith(
            (ref, period) async => mockLeaderboard(period),
          ),
      ],
      child: const DubuApp(),
    ),
  );
}
