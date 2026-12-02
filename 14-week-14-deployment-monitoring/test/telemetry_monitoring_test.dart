import 'package:campus_notify/core/monitoring/telemetry_providers.dart';
import 'package:campus_notify/core/monitoring/telemetry_sanitizer.dart';
import 'package:campus_notify/core/monitoring/telemetry_service.dart';
import 'package:campus_notify/features/announcements/data/models/announcement_model.dart';
import 'package:campus_notify/features/monitoring/presentation/pages/telemetry_monitor_page.dart';
import 'package:campus_notify/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TelemetrySanitizer Unit Tests', () {
    test(
      'Redacts Bearer tokens, API keys, passwords, emails, NIK, and phone',
      () {
        const rawLog =
            'Request failed for user@polinema.ac.id with Authorization: Bearer '
            'eyJhbGciOiJIUzI1NiJ9.payload.sig api_key=AIzaSyDummySecretKey1234567890 '
            'password=rahasia123 nik=3573010101010001 hp=081234567890';

        final sanitized = TelemetrySanitizer.sanitizeText(rawLog);

        expect(sanitized, isNot(contains('user@polinema.ac.id')));
        expect(sanitized, isNot(contains('eyJhbGciOiJIUzI1NiJ9.payload.sig')));
        expect(sanitized, isNot(contains('AIzaSyDummySecretKey1234567890')));
        expect(sanitized, isNot(contains('rahasia123')));
        expect(sanitized, isNot(contains('3573010101010001')));
        expect(sanitized, isNot(contains('081234567890')));
        expect(sanitized, contains('[EMAIL_REDACTED]'));
        expect(sanitized, contains('[TOKEN_REDACTED]'));
        expect(sanitized, contains('[NIK_REDACTED]'));
        expect(sanitized, contains('[PHONE_REDACTED]'));
      },
    );

    test('Strips sensitive Analytics parameter keys and retains safe keys', () {
      final cleaned = TelemetrySanitizer.sanitizeAnalyticsParameters({
        'screen_name': 'home',
        'release_track': 'internal_beta',
        'email': 'mahasiswa@polinema.ac.id',
        'token': 'secret-jwt',
        'password': 'password123',
        'nik': '3573010101010001',
        'payload': 'isi form rahasia',
        'retry_count': 1,
      });

      expect(cleaned['screen_name'], equals('home'));
      expect(cleaned['release_track'], equals('internal_beta'));
      expect(cleaned['retry_count'], equals(1));
      expect(cleaned.containsKey('email'), isFalse);
      expect(cleaned.containsKey('token'), isFalse);
      expect(cleaned.containsKey('password'), isFalse);
      expect(cleaned.containsKey('nik'), isFalse);
      expect(cleaned.containsKey('payload'), isFalse);
    });
  });

  group('TelemetryService & Global Error Handling Tests', () {
    late LocalTelemetryService service;

    setUp(() {
      service = LocalTelemetryService();
      service.setAppMetadata(
        version: '1.4.0',
        buildNumber: 14,
        releaseTrack: 'internal_beta',
      );
    });

    test(
      'Global handlers capture FlutterError and PlatformDispatcher errors',
      () {
        final originalFlutterOnError = FlutterError.onError;
        final originalPlatformOnError = PlatformDispatcher.instance.onError;

        try {
          configureGlobalErrorHandlers(service);

          FlutterError.reportError(
            FlutterErrorDetails(
              exception: StateError('Crash test token=Bearer secret123'),
              stack: StackTrace.current,
              context: ErrorDescription('during AnnouncementPage build'),
            ),
          );

          final handled = PlatformDispatcher.instance.onError!(
            FormatException('Platform async error for test@polinema.ac.id'),
            StackTrace.current,
          );

          expect(handled, isTrue);
          expect(service.snapshot.crashReports.length, equals(2));
          expect(service.snapshot.fatalCount, equals(2));
          expect(
            service.snapshot.crashReports.first.message,
            contains('[EMAIL_REDACTED]'),
          );
          expect(
            service.snapshot.crashReports.last.message,
            contains('[TOKEN_REDACTED]'),
          );
        } finally {
          FlutterError.onError = originalFlutterOnError;
          PlatformDispatcher.instance.onError = originalPlatformOnError;
        }
      },
    );

    test(
      'Logs non-sensitive beta_feedback_sent event and exports masked log',
      () async {
        await service.logEvent(
          name: 'beta_feedback_sent',
          parameters: {'screen_name': 'home', 'email': 'leak@polinema.ac.id'},
        );
        service.recordError(
          Exception('Gagal muat nik 3573010101010001'),
          StackTrace.current,
          fatal: false,
        );

        final events = service.snapshot.analyticsEvents;
        expect(events.length, equals(1));
        expect(events.first.name, equals('beta_feedback_sent'));
        expect(events.first.parameters, equals({'screen_name': 'home'}));

        final aiExport = service.exportMaskedLogsForAi();
        expect(aiExport, contains('Version: 1.4.0+14'));
        expect(aiExport, contains('Release Track: internal_beta'));
        expect(aiExport, contains('[NIK_REDACTED]'));
        expect(aiExport, isNot(contains('3573010101010001')));
        expect(aiExport, isNot(contains('leak@polinema.ac.id')));
      },
    );
  });

  group('Incident Regression Test (Week 14 Slide Challenge)', () {
    test('AnnouncementModel.fromJson safely handles null & non-string values without Null subtype crash', () {
      final malformedPayload = <String, dynamic>{
        'id': 101,
        'title': null,
        'date': null,
        'category': null,
        'content': null,
        'author': null,
        'imageUrl': null,
      };

      final model = AnnouncementModel.fromJson(malformedPayload);

      expect(model.id, equals('101'));
      expect(model.title, equals(''));
      expect(model.date, equals(''));
      expect(model.category, equals('Umum'));
      expect(model.content, equals(''));
      expect(model.author, equals('Admin Kampus'));
      expect(model.imageUrl, isNull);
    });
  });

  group('TelemetryMonitorPage Widget Tests', () {
    testWidgets(
      'Triggers beta_feedback_sent, non-fatal error, PII test, and masked AI log dialog',
      (tester) async {
        final service = LocalTelemetryService();
        service.setAppMetadata(
          version: '1.4.0',
          buildNumber: 14,
          releaseTrack: 'internal_beta',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [telemetryServiceProvider.overrideWithValue(service)],
            child: const MaterialApp(home: TelemetryMonitorPage()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Release Candidate v1.4.0+14'), findsOneWidget);

        // 1. Trigger beta_feedback_sent Analytics event
        await tester.tap(find.byKey(const Key('telemetry_send_feedback_btn')));
        await tester.pumpAndSettle();

        expect(service.snapshot.analyticsEvents.length, equals(1));
        expect(
          service.snapshot.analyticsEvents.first.name,
          equals('beta_feedback_sent'),
        );
        expect(find.text('beta_feedback_sent'), findsOneWidget);

        // 2. Trigger Non-Fatal Error
        await tester.tap(find.byKey(const Key('telemetry_non_fatal_btn')));
        await tester.pumpAndSettle();

        expect(service.snapshot.nonFatalCount, equals(1));

        // 3. Trigger PII Redaction Test
        await tester.tap(find.byKey(const Key('telemetry_pii_test_btn')));
        await tester.pumpAndSettle();

        expect(
          service.snapshot.breadcrumbs.first,
          contains('[EMAIL_REDACTED]'),
        );
        expect(service.snapshot.breadcrumbs.first, contains('[NIK_REDACTED]'));
        expect(
          service.snapshot.breadcrumbs.first,
          isNot(contains('mahasiswa@polinema.ac.id')),
        );

        // 4. Open Masked AI Log Export Dialog
        await tester.tap(find.byKey(const Key('telemetry_export_ai_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Log Tersamarkan untuk Triage AI'), findsOneWidget);
      },
    );
  });
}
