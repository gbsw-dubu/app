import 'package:dubu/app/app.dart';
import 'package:dubu/app/router/app_router.dart';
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
    expect(find.text(_convert), findsOneWidget);
    expect(find.text('변환 결과'), findsNothing);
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
    expect(tester.getRect(button), const Rect.fromLTWH(31, 535, 340, 55));
  });

  testWidgets('Home reads a copied link only when conversion is tapped', (
    tester,
  ) async {
    const copiedLink = 'https://youtu.be/abc_def-123';
    final clipboardCalls = _mockClipboard(tester, () => copiedLink);
    await _openApp(tester);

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
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(clipboardCalls, isEmpty);

    await tester.tap(find.text(_convert));
    await tester.pumpAndSettle();
    final confirmation = find.text('플레이리스트 확인');
    expect(confirmation, findsOneWidget);
    final route = GoRouterState.of(tester.element(confirmation));
    expect(route.extra, Uri.parse(copiedLink));
    expect(clipboardCalls, ['Clipboard.getData']);
  });

  testWidgets('Clipboard guidance appears below the button and allows retry', (
    tester,
  ) async {
    String? clipboardText;
    final clipboardCalls = _mockClipboard(tester, () => clipboardText);
    await _openApp(tester);

    final button = find.widgetWithText(FilledButton, _convert);
    final guidance = find.text('YouTube 영상 링크를 복사해 주세요.');
    expect(guidance, findsNothing);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(guidance, findsOneWidget);
    expect(
      tester.getTopLeft(guidance).dy,
      tester.getBottomLeft(button).dy + 12,
    );
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('플레이리스트 확인'), findsNothing);

    clipboardText = 'https://youtube.com.example.com/watch?v=abc_def-123';
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(guidance, findsOneWidget);
    expect(find.text('플레이리스트 확인'), findsNothing);

    clipboardText = 'https://www.youtube.com/watch?v=abc_def-123';
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('플레이리스트 확인'), findsOneWidget);
    expect(clipboardCalls, List.filled(3, 'Clipboard.getData'));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(guidance, findsNothing);
  });
}

Future<void> _openApp(WidgetTester tester) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpWidget(const ProviderScope(child: DubuApp()));
  await tester.pumpAndSettle();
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
