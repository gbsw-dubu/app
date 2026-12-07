import 'package:flutter_riverpod/flutter_riverpod.dart';

final appConfigProvider = Provider<AppConfig>(
  (ref) => const AppConfig(apiBaseUrl: String.fromEnvironment('API_BASE_URL')),
);

class AppConfig {
  const AppConfig({required this.apiBaseUrl});

  final String apiBaseUrl;

  Uri requireApiBaseUri() {
    final value = apiBaseUrl.trim();
    if (value.isEmpty) {
      throw StateError('Set API_BASE_URL with --dart-define before using Dio.');
    }

    final uri = Uri.tryParse(value);
    if (uri == null ||
        !(uri.isScheme('https') || uri.isScheme('http')) ||
        uri.host.isEmpty ||
        uri.authority.contains('@') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException('API_BASE_URL must be an HTTP(S) base URL.');
    }
    return uri;
  }
}
