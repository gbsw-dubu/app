import 'package:dubu/app/app.dart';
import 'package:dubu/core/config/app_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Drives the real UI against the real backend on an emulator/device.
///
/// Run with the backend serving on the host:
///   flutter test integration_test/playlist_flow_test.dart \
///     -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:3000/
///
/// The clipboard is primed with `adb shell input text`, so the flow starts from
/// the same place a real user does.
const _baseUrl = String.fromEnvironment('API_BASE_URL');

Future<void> _setClipboard(WidgetTester tester, String text) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': text};
        }
        return null;
      });
}

void main() {
  testWidgets('copied YouTube link becomes a Spotify playlist result', (
    tester,
  ) async {
    expect(
      _baseUrl,
      isNotEmpty,
      reason: 'pass --dart-define=API_BASE_URL=http://10.0.2.2:3000/',
    );

    await tester.pumpWidget(const ProviderScope(child: DubuApp()));
    await tester.pumpAndSettle();

    // Home
    expect(find.text('Spotify로 변환하기'), findsOneWidget);

    await _setClipboard(tester, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    await tester.tap(find.text('Spotify로 변환하기'));
    await tester.pumpAndSettle();

    // Confirmation
    expect(find.text('이 플레이리스트가 맞나요?'), findsOneWidget);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    // Progress: wait for the backend to finish, then the result screen.
    await tester.pump(const Duration(seconds: 2));
    for (var i = 0; i < 60; i++) {
      if (find.text('변환 대기 중').evaluate().isEmpty &&
          find.text('Spotify에서 열기').evaluate().isNotEmpty) {
        break;
      }
      await tester.pump(const Duration(seconds: 2));
    }

    expect(find.text('변환 대기 중'), findsNothing);
    expect(find.text('Spotify에서 열기'), findsOneWidget);

    // The result must show real data from the backend, not placeholders.
    expect(find.text('새벽 감성 플레이리스트'), findsOneWidget);
    expect(find.textContaining('곡'), findsWidgets);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('a bad link keeps the user on home with guidance', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: DubuApp()));
    await tester.pumpAndSettle();

    await _setClipboard(tester, 'https://example.com/not-a-video');
    await tester.tap(find.text('Spotify로 변환하기'));
    await tester.pumpAndSettle();

    expect(find.text('YouTube 영상 링크를 복사해 주세요.'), findsOneWidget);
    expect(find.text('이 플레이리스트가 맞나요?'), findsNothing);
  });

  testWidgets('an unavailable video reports the backend error', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: DubuApp()));
    await tester.pumpAndSettle();

    await _setClipboard(tester, 'https://www.youtube.com/watch?v=gone0000001');
    await tester.tap(find.text('Spotify로 변환하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));

    for (var i = 0; i < 30; i++) {
      if (find.text('삭제되었거나 비공개인 영상입니다.').evaluate().isNotEmpty) {
        break;
      }
      await tester.pump(const Duration(seconds: 2));
    }

    expect(find.text('삭제되었거나 비공개인 영상입니다.'), findsOneWidget);
    expect(find.text('Spotify에서 열기'), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('an unreachable server shows a network message', (tester) async {
    final container = ProviderContainer(
      overrides: [
        // Point at a closed port to simulate the backend being down.
        appConfigProvider.overrideWithValue(
          const AppConfig(apiBaseUrl: 'http://10.0.2.2:1/'),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const DubuApp()),
    );
    await tester.pumpAndSettle();

    await _setClipboard(tester, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    await tester.tap(find.text('Spotify로 변환하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));

    for (var i = 0; i < 30; i++) {
      if (find.textContaining('네트워크').evaluate().isNotEmpty) break;
      await tester.pump(const Duration(seconds: 2));
    }

    expect(find.textContaining('네트워크'), findsOneWidget);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
