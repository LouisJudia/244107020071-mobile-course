import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'telemetry_service.dart';

/// Provides the active [TelemetryService] instance (swappable in tests).
final telemetryServiceProvider = Provider<TelemetryService>((ref) {
  return TelemetryService.instance;
});

/// Reactive Riverpod notifier exposing [TelemetrySnapshot] for diagnostics UI.
final telemetrySnapshotProvider =
    NotifierProvider<TelemetryNotifier, TelemetrySnapshot>(
      TelemetryNotifier.new,
    );

class TelemetryNotifier extends Notifier<TelemetrySnapshot> {
  VoidCallback? _listener;
  bool _disposed = false;

  @override
  TelemetrySnapshot build() {
    _disposed = false;
    final service = ref.watch(telemetryServiceProvider);
    if (service is LocalTelemetryService) {
      _listener = () {
        if (!_disposed) {
          state = service.snapshot;
        }
      };
      service.addListener(_listener!);
      ref.onDispose(() {
        _disposed = true;
        if (_listener != null) {
          service.removeListener(_listener!);
        }
      });
    } else {
      ref.onDispose(() => _disposed = true);
    }
    return service.snapshot;
  }

  Future<void> logBetaFeedbackSent({String screenName = 'home'}) async {
    final service = ref.read(telemetryServiceProvider);
    await service.logEvent(
      name: 'beta_feedback_sent',
      parameters: {
        'screen_name': screenName,
        'release_track': state.releaseTrack,
      },
    );
    state = service.snapshot;
  }

  void recordNonFatalTestError() {
    final service = ref.read(telemetryServiceProvider);
    service.recordError(
      const FormatException(
        'Simulasi error non-fatal JSON detail pengumuman (null title)',
      ),
      StackTrace.current,
      fatal: false,
      reason: 'Verifikasi Crashlytics Non-Fatal (Step 5)',
    );
    state = service.snapshot;
  }

  void recordFatalTestError() {
    final service = ref.read(telemetryServiceProvider);
    service.recordError(
      StateError('Simulasi uji crash fatal pada build internal beta'),
      StackTrace.current,
      fatal: true,
      reason: 'Verifikasi Crashlytics Fatal Test Build (Step 5)',
    );
    state = service.snapshot;
  }

  void testPiiRedaction() {
    final service = ref.read(telemetryServiceProvider);
    service.logBreadcrumb(
      'Uji sanitasi PII: email=mahasiswa@polinema.ac.id '
      'token=Bearer eyJhbGciOiJIUzI1NiJ9.secret '
      'nik=3573010101010001 hp=081234567890',
    );
    state = service.snapshot;
  }

  void clearLogs() {
    final service = ref.read(telemetryServiceProvider);
    service.clear();
    state = service.snapshot;
  }
}
