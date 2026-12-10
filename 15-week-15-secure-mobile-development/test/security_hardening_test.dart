import 'dart:convert';
import 'dart:io';

import 'package:campus_notify/ai/ai_service.dart';
import 'package:campus_notify/core/config/app_config.dart';
import 'package:campus_notify/core/monitoring/secure_logger.dart';
import 'package:campus_notify/core/network/api_client.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';
import 'package:campus_notify/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class FakeTokenStore implements TokenStore {
  String? _access;
  String? _refresh;
  String? _email;

  @override
  Future<void> save({
    required String access,
    required String refresh,
    String? email,
  }) async {
    _access = access;
    _refresh = refresh;
    if (email != null) _email = email;
  }

  @override
  Future<String?> readAccess() async => _access;

  @override
  Future<String?> readRefresh() async => _refresh;

  @override
  Future<String?> readEmail() async => _email;

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
    _email = null;
  }
}

class _RejectAllHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    fail('Network call should not happen for rejected cleartext endpoint');
  }
}

void main() {
  group('M1 & M9: TokenStore Lifecycle & Negative Tests', () {
    test(
      'FakeTokenStore saves credentials and wipes all keys on clear()',
      () async {
        final store = FakeTokenStore();
        await store.save(
          access: 'jwt-access-sample',
          refresh: 'jwt-refresh-sample',
          email: 'mahasiswa@polinema.ac.id',
        );

        expect(await store.readAccess(), equals('jwt-access-sample'));
        expect(await store.readRefresh(), equals('jwt-refresh-sample'));
        expect(await store.readEmail(), equals('mahasiswa@polinema.ac.id'));

        await store.clear();

        expect(await store.readAccess(), isNull);
        expect(await store.readRefresh(), isNull);
        expect(await store.readEmail(), isNull);
      },
    );

    test(
      'AuthRepositoryImpl clears session on logout and rejects empty refresh',
      () async {
        final store = FakeTokenStore();
        final repo = AuthRepositoryImpl(store: store);

        final loginResult = await repo.login(
          email: 'mahasiswa@polinema.ac.id',
          password: 'password123',
        );
        expect(loginResult.failure, isNull);
        expect(await store.readAccess(), isNotNull);

        final emptyRefresh = await repo.refreshToken('');
        expect(emptyRefresh.renewedAccessToken, isNull);
        expect(emptyRefresh.failure, isNotNull);

        final logoutResult = await repo.logout();
        expect(logoutResult.success, isTrue);
        expect(await store.readAccess(), isNull);
        expect(await store.readRefresh(), isNull);
      },
    );

    test(
      '401 on protected endpoint clears stale tokens when refresh is empty',
      () async {
        final store = FakeTokenStore();
        await store.save(access: 'expired-token', refresh: '');
        final auth = AuthRepositoryImpl(store: store);
        final dio = buildApiClient(store, auth);

        await expectLater(
          () => dio.get('/protected-data'),
          throwsA(isA<DioException>()),
        );

        expect(await store.readAccess(), isNull);
        expect(await store.readRefresh(), isNull);
      },
    );

    test('401 on protected endpoint refreshes token and retries when refresh valid', () async {
      final store = FakeTokenStore();
      await store.save(access: 'expired-token', refresh: 'valid-refresh-123');
      final auth = AuthRepositoryImpl(store: store);
      final dio = buildApiClient(store, auth);

      final resp = await dio.get('/protected-data');
      expect(resp.statusCode, equals(200));
      expect(await store.readAccess(), contains('mock-access-renewed'));
    });
  });

  group('M1 & M5: Secret Management, HTTPS Enforcement, & Pinning', () {
    test('AiService rejects non-HTTPS external cleartext endpoint', () async {
      final service = AiService(
        inMemoryStorage: {'ai_api_key': 'dummy-key-123'},
        client: _RejectAllHttpClient(),
        apiUrl: 'http://insecure.example.com/v1/generate',
      );

      expect(
        () => service.ask('Halo kampus'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('HTTPS/TLS'),
          ),
        ),
      );
    });

    test(
      'AppConfig enforces HTTPS for remote endpoints and allows localhost',
      () {
        expect(
          AppConfig.isSecureEndpoint(Uri.parse(AppConfig.apiBaseUrl)),
          isTrue,
        );
        expect(
          AppConfig.isSecureEndpoint(
            Uri.parse('https://api.polinema.ac.id/v1'),
          ),
          isTrue,
        );
        expect(
          AppConfig.isSecureEndpoint(Uri.parse('http://localhost:8080/health')),
          isTrue,
        );
        expect(
          AppConfig.isSecureEndpoint(
            Uri.parse('http://api.polinema.ac.id/login'),
          ),
          isFalse,
        );
      },
    );

    test(
      'Dio interceptor rejects cleartext HTTP remote URL before network I/O',
      () async {
        final store = FakeTokenStore();
        final auth = AuthRepositoryImpl(store: store);
        final dio = buildApiClient(
          store,
          auth,
          baseUrl: 'http://cleartext-remote.test',
        );

        await expectLater(
          () => dio.get('/announcements'),
          throwsA(
            isA<DioException>().having(
              (e) => e.type,
              'type',
              DioExceptionType.badCertificate,
            ),
          ),
        );
      },
    );

    test('buildPinnedHttpClient throws TlsException on invalid PEM bytes', () {
      expect(
        () => buildPinnedHttpClient(pinnedCaBytes: utf8.encode('INVALID-PEM')),
        throwsA(isA<TlsException>()),
      );
    });
  });

  group('M6 & M8: SecureLogger & Android Manifest Hardening Verification', () {
    test('SecureLogger redacts Bearer tokens, passwords, NIK, and emails', () {
      final sanitized = SecureLogger.formatSanitized(
        'Login error email=mhs@polinema.ac.id Authorization: Bearer abc.def.ghi '
        'password=supersecret nik=3573010101010001 hp=081234567890',
      );

      expect(sanitized, isNot(contains('mhs@polinema.ac.id')));
      expect(sanitized, isNot(contains('abc.def.ghi')));
      expect(sanitized, isNot(contains('supersecret')));
      expect(sanitized, isNot(contains('3573010101010001')));
      expect(sanitized, contains('[EMAIL_REDACTED]'));
      expect(sanitized, contains('[TOKEN_REDACTED]'));
      expect(sanitized, contains('[NIK_REDACTED]'));
      expect(sanitized, contains('[PHONE_REDACTED]'));
    });

    test('AndroidManifest and network_security_config enforce backup=false and no cleartext', () {
      final manifestFile = File('android/app/src/main/AndroidManifest.xml');
      final netConfigFile = File(
        'android/app/src/main/res/xml/network_security_config.xml',
      );

      if (manifestFile.existsSync() && netConfigFile.existsSync()) {
        final manifest = manifestFile.readAsStringSync();
        final netConfig = netConfigFile.readAsStringSync();

        expect(manifest, contains('android:allowBackup="false"'));
        expect(manifest, contains('android:usesCleartextTraffic="false"'));
        expect(
          manifest,
          contains(
            'android:networkSecurityConfig="@xml/network_security_config"',
          ),
        );
        expect(netConfig, contains('cleartextTrafficPermitted="false"'));
      }
    });
  });
}
