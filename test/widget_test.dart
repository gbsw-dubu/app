import 'package:dubu/app/app.dart';
import 'package:dubu/app/router/app_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('The app starts at home and resolves all playlist routes', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: DubuApp()));
    await tester.pumpAndSettle();
    expect(find.text('dubu'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(DubuApp)),
    );
    final router = container.read(appRouterProvider);
    const stages = {
      AppRoute.playlistConfirmation: '플레이리스트 확인',
      AppRoute.playlistProgress: '변환 진행',
      AppRoute.playlistResult: '변환 결과',
    };

    for (final stage in stages.entries) {
      router.goNamed(stage.key);
      await tester.pumpAndSettle();
      expect(find.text(stage.value), findsOneWidget);
    }

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('dubu'), findsOneWidget);
    expect(find.text('변환 결과'), findsNothing);
  });
}
