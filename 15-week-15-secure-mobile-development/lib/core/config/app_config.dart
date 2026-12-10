/// Explicit public environment configuration injected via `--dart-define`.
/// Never store private secrets or API keys here since compiled constants can
/// be extracted from client binaries.
class AppConfig {
  AppConfig._();

  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'staging',
  );

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://example-campus-api.test',
  );

  static const bool enableCertPinning = bool.fromEnvironment(
    'ENABLE_CERT_PINNING',
    defaultValue: false,
  );

  /// Validates that non-local endpoints enforce HTTPS/TLS (M5: Insecure Communication).
  static bool isSecureEndpoint(Uri uri) {
    if (uri.scheme.toLowerCase() == 'https') {
      return true;
    }
    final host = uri.host.toLowerCase();
    return host == 'localhost' || host == '127.0.0.1';
  }
}
