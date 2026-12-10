import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import 'telemetry_sanitizer.dart';

/// Privacy-safe debug logger (M6: Privacy Controls / M9: Logging hygiene).
/// Automatically redacts sensitive tokens/PII and suppresses verbose logs in
/// release builds.
class SecureLogger {
  SecureLogger._();

  /// Formats a sanitized log line (also exposed for unit testing).
  static String formatSanitized(String message) {
    return TelemetrySanitizer.sanitizeText(message);
  }

  /// Logs informational messages strictly in debug mode after PII redaction.
  static void log(String message, {String name = 'campus_notify'}) {
    if (!kDebugMode) return;
    developer.log(formatSanitized(message), name: name);
  }

  /// Logs sanitized error descriptions strictly in debug mode.
  static void logError(
    String context,
    Object error, {
    String name = 'campus_notify.error',
  }) {
    if (!kDebugMode) return;
    final sanitizedError = formatSanitized(error.toString());
    developer.log('$context: $sanitizedError', name: name);
  }
}
