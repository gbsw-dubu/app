import 'package:dio/dio.dart';
import 'package:dubu/core/config/app_config.dart';
import 'package:dubu/core/network/dio_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Dio uses the configured base URL and timeouts', () {
    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(apiBaseUrl: 'https://example.invalid/backend'),
        ),
      ],
    );

    final dio = container.read(dioProvider);
    final options = Options().compose(dio.options, 'sample');
    expect(options.uri, Uri.parse('https://example.invalid/backend/sample'));
    expect(dio.options.connectTimeout, const Duration(seconds: 10));
    expect(dio.options.receiveTimeout, const Duration(seconds: 15));
  });

  test('API configuration reports a missing or invalid URL', () {
    expect(const AppConfig(apiBaseUrl: '').requireApiBaseUri, throwsStateError);
    for (final value in [
      'relative/path',
      'ftp://example.invalid',
      'https://example.invalid?token=test',
      'https://user@example.invalid',
    ]) {
      expect(
        AppConfig(apiBaseUrl: value).requireApiBaseUri,
        throwsFormatException,
      );
    }
  });
}
