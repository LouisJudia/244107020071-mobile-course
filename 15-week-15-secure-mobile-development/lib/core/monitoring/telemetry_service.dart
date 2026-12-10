import 'package:flutter/foundation.dart';

import 'telemetry_sanitizer.dart';

/// Represents a captured fatal or non-fatal crash/error report.
class CrashReportEntry {
  final String id;
  final DateTime timestamp;
  final String message;
  final String stackTrace;
  final bool fatal;
  final String reason;
  final String appVersion;
  final String releaseTrack;

  const CrashReportEntry({
    required this.id,
    required this.timestamp,
    required this.message,
    required this.stackTrace,
    required this.fatal,
    required this.reason,
    required this.appVersion,
    required this.releaseTrack,
  });
}

/// Represents a captured non-sensitive Analytics event.
class AnalyticsEventEntry {
  final String name;
  final Map<String, Object> parameters;
  final DateTime timestamp;
  final String appVersion;

  const AnalyticsEventEntry({
    required this.name,
    required this.parameters,
    required this.timestamp,
    required this.appVersion,
  });
}

/// Immutable snapshot of current telemetry state for UI diagnostics & testing.
class TelemetrySnapshot {
  final String appVersion;
  final int buildNumber;
  final String releaseTrack;
  final List<CrashReportEntry> crashReports;
  final List<AnalyticsEventEntry> analyticsEvents;
  final List<String> breadcrumbs;

  const TelemetrySnapshot({
    this.appVersion = '1.5.0',
    this.buildNumber = 15,
    this.releaseTrack = 'hardened_release',
    this.crashReports = const [],
    this.analyticsEvents = const [],
    this.breadcrumbs = const [],
  });

  int get fatalCount => crashReports.where((c) => c.fatal).length;
  int get nonFatalCount => crashReports.where((c) => !c.fatal).length;
  String get fullVersion => '$appVersion+$buildNumber';
}

/// Clean Architecture telemetry interface modeled after Firebase Crashlytics
/// & Firebase Analytics, allowing seamless native adapter swaps when
/// `google-services.json` is configured via `flutterfire configure`.
abstract class TelemetryService {
  static TelemetryService instance = LocalTelemetryService();

  TelemetrySnapshot get snapshot;

  void setAppMetadata({
    required String version,
    required int buildNumber,
    required String releaseTrack,
  });

  void recordFlutterFatalError(FlutterErrorDetails details);

  void recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  });

  void logBreadcrumb(String message);

  Future<void> logEvent({
    required String name,
    Map<String, Object?> parameters = const {},
  });

  /// Exports a PII-redacted incident & telemetry summary safe for AI triage.
  String exportMaskedLogsForAi();

  void clear();
}

/// Default in-memory + debug-console telemetry implementation for offline,
/// headless CI, and pre-Firebase internal testing environments.
class LocalTelemetryService extends ChangeNotifier implements TelemetryService {
  static const int maxEntries = 50;

  String _appVersion = '1.5.0';
  int _buildNumber = 15;
  String _releaseTrack = 'hardened_release';

  final List<CrashReportEntry> _crashReports = [];
  final List<AnalyticsEventEntry> _analyticsEvents = [];
  final List<String> _breadcrumbs = [];

  @override
  TelemetrySnapshot get snapshot => TelemetrySnapshot(
    appVersion: _appVersion,
    buildNumber: _buildNumber,
    releaseTrack: _releaseTrack,
    crashReports: List.unmodifiable(_crashReports),
    analyticsEvents: List.unmodifiable(_analyticsEvents),
    breadcrumbs: List.unmodifiable(_breadcrumbs),
  );

  @override
  void setAppMetadata({
    required String version,
    required int buildNumber,
    required String releaseTrack,
  }) {
    _appVersion = version;
    _buildNumber = buildNumber;
    _releaseTrack = releaseTrack;
    notifyListeners();
  }

  @override
  void recordFlutterFatalError(FlutterErrorDetails details) {
    recordError(
      details.exception,
      details.stack ?? StackTrace.current,
      fatal: true,
      reason: details.context?.toDescription() ?? 'FlutterError.onError',
    );
  }

  @override
  void recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) {
    final sanitizedMessage = TelemetrySanitizer.sanitizeText(error.toString());
    final sanitizedStack = TelemetrySanitizer.sanitizeText(stack.toString());
    final sanitizedReason = TelemetrySanitizer.sanitizeText(
      reason ?? (fatal ? 'Uncaught Fatal Error' : 'Handled Non-Fatal Error'),
    );

    final entry = CrashReportEntry(
      id: 'err_${DateTime.now().microsecondsSinceEpoch}',
      timestamp: DateTime.now(),
      message: sanitizedMessage,
      stackTrace: sanitizedStack,
      fatal: fatal,
      reason: sanitizedReason,
      appVersion: '$_appVersion+$_buildNumber',
      releaseTrack: _releaseTrack,
    );

    _crashReports.insert(0, entry);
    if (_crashReports.length > maxEntries) {
      _crashReports.removeLast();
    }

    logBreadcrumb(
      '[${fatal ? "FATAL" : "NON-FATAL"}] $sanitizedReason: $sanitizedMessage',
    );
  }

  @override
  void logBreadcrumb(String message) {
    final sanitized = TelemetrySanitizer.sanitizeText(message);
    final stamped = '${DateTime.now().toIso8601String()} | $sanitized';
    _breadcrumbs.insert(0, stamped);
    if (_breadcrumbs.length > maxEntries) {
      _breadcrumbs.removeLast();
    }
    notifyListeners();
  }

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object?> parameters = const {},
  }) async {
    final safeName = TelemetrySanitizer.sanitizeText(
      name.trim().toLowerCase().replaceAll(' ', '_'),
    );
    if (safeName.isEmpty) return;

    final safeParams = TelemetrySanitizer.sanitizeAnalyticsParameters(
      parameters,
    );

    _analyticsEvents.insert(
      0,
      AnalyticsEventEntry(
        name: safeName,
        parameters: safeParams,
        timestamp: DateTime.now(),
        appVersion: '$_appVersion+$_buildNumber',
      ),
    );
    if (_analyticsEvents.length > maxEntries) {
      _analyticsEvents.removeLast();
    }

    logBreadcrumb('Analytics event: $safeName params=$safeParams');
  }

  @override
  String exportMaskedLogsForAi() {
    final buffer = StringBuffer()
      ..writeln('=== CampusNotify Masked Telemetry Report ===')
      ..writeln('Version: $_appVersion+$_buildNumber')
      ..writeln('Release Track: $_releaseTrack')
      ..writeln('Crash Reports: ${_crashReports.length}')
      ..writeln('Analytics Events: ${_analyticsEvents.length}')
      ..writeln('');

    if (_crashReports.isNotEmpty) {
      buffer.writeln('--- Recent Crash / Error Reports ---');
      for (final crash in _crashReports.take(5)) {
        final stackLines = crash.stackTrace.split('\n').take(4).join('\n  ');
        buffer.writeln(
          '[${crash.fatal ? "FATAL" : "NON-FATAL"}] (${crash.appVersion}) ${crash.reason}',
        );
        buffer.writeln('Message: ${crash.message}');
        buffer.writeln('Stack (top 4 frames):\n  $stackLines\n');
      }
    }

    if (_breadcrumbs.isNotEmpty) {
      buffer.writeln('--- Recent Breadcrumbs ---');
      for (final crumb in _breadcrumbs.take(5)) {
        buffer.writeln('- $crumb');
      }
    }

    return TelemetrySanitizer.sanitizeText(buffer.toString());
  }

  @override
  void clear() {
    _crashReports.clear();
    _analyticsEvents.clear();
    _breadcrumbs.clear();
    notifyListeners();
  }
}
