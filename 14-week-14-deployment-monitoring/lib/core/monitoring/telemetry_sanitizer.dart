/// Pure Dart privacy sanitizer for telemetry, crash logs, and AI log sharing.
/// Ensures tokens, emails, passwords, NIK, phone numbers, and private URLs
/// are redacted before being recorded or shared outside the device.
class TelemetrySanitizer {
  TelemetrySanitizer._();

  static const Set<String> _blockedParamKeys = {
    'password',
    'pass',
    'pwd',
    'token',
    'access_token',
    'refresh_token',
    'secret',
    'api_key',
    'apikey',
    'authorization',
    'email',
    'nik',
    'phone',
    'no_hp',
    'telepon',
    'message',
    'body',
    'content',
    'payload',
    'form_data',
  };

  static final List<MapEntry<RegExp, String>> _redactionRules = [
    // Bearer & Authorization headers
    MapEntry(
      RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
      'Bearer [TOKEN_REDACTED]',
    ),
    // Common key=value or key: value credentials
    MapEntry(
      RegExp(
        r'(api[_-]?key|token|password|secret|authorization)\s*[:=]\s*[^\s,&;]+',
        caseSensitive: false,
      ),
      r'$1=[SECRET_REDACTED]',
    ),
    // Google / Gemini API keys (AIza...)
    MapEntry(RegExp(r'AIza[0-9A-Za-z\-_]{20,}'), '[API_KEY_REDACTED]'),
    // Private query tokens in URLs
    MapEntry(
      RegExp(
        r'([?&](?:key|token|auth|secret|sig)=)[^&\s]+',
        caseSensitive: false,
      ),
      r'$1[SECRET_REDACTED]',
    ),
    // Email addresses
    MapEntry(
      RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
      '[EMAIL_REDACTED]',
    ),
    // 16-digit Indonesian NIK
    MapEntry(RegExp(r'\b\d{16}\b'), '[NIK_REDACTED]'),
    // Indonesian mobile numbers (+628 / 628 / 08)
    MapEntry(RegExp(r'(\+62|62|0)8[1-9][0-9]{6,10}'), '[PHONE_REDACTED]'),
  ];

  /// Redacts sensitive PII and credentials from any log/error string.
  static String sanitizeText(String input) {
    if (input.isEmpty) return input;
    var sanitized = input;
    for (final rule in _redactionRules) {
      if (rule.value.contains(r'$1')) {
        sanitized = sanitized.replaceAllMapped(
          rule.key,
          (m) => rule.value.replaceFirst(r'$1', m.group(1) ?? ''),
        );
      } else {
        sanitized = sanitized.replaceAll(rule.key, rule.value);
      }
    }
    return sanitized;
  }

  /// Validates and sanitizes Analytics event parameters so no PII or form
  /// content leaks to Analytics dashboards.
  static Map<String, Object> sanitizeAnalyticsParameters(
    Map<String, Object?> rawParameters,
  ) {
    final cleaned = <String, Object>{};
    for (final entry in rawParameters.entries) {
      final normalizedKey = entry.key.trim().toLowerCase();
      if (normalizedKey.isEmpty || _blockedParamKeys.contains(normalizedKey)) {
        continue;
      }

      final value = entry.value;
      if (value == null) continue;

      if (value is String) {
        final safeString = sanitizeText(value);
        cleaned[entry.key] = safeString.length > 100
            ? safeString.substring(0, 100)
            : safeString;
      } else if (value is num || value is bool) {
        cleaned[entry.key] = value;
      } else {
        cleaned[entry.key] = sanitizeText(value.toString());
      }
    }
    return cleaned;
  }
}
