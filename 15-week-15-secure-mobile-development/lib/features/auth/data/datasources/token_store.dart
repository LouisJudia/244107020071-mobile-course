import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction for sensitive credential storage (Step 9: Testable Security).
/// Enables swapping real OS Keystore/Keychain storage with fakes in negative tests.
abstract interface class TokenStore {
  factory TokenStore({FlutterSecureStorage? storage}) = SecureTokenStore;

  Future<void> save({
    required String access,
    required String refresh,
    String? email,
  });

  Future<String?> readAccess();
  Future<String?> readRefresh();
  Future<String?> readEmail();
  Future<void> clear();
}

/// Production implementation backed by OS Keystore/Keychain with AES-GCM cipher
/// and `migrateWithBackup: false` on Android to block backup extraction (M9).
class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              resetOnError: true,
              migrateWithBackup: false,
            ),
          );

  final FlutterSecureStorage _storage;
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  static const _emailKey = 'user_email';

  @override
  Future<void> save({
    required String access,
    required String refresh,
    String? email,
  }) async {
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
    if (email != null) {
      await _storage.write(key: _emailKey, value: email);
    }
  }

  @override
  Future<String?> readAccess() => _storage.read(key: _accessKey);

  @override
  Future<String?> readRefresh() => _storage.read(key: _refreshKey);

  @override
  Future<String?> readEmail() => _storage.read(key: _emailKey);

  @override
  Future<void> clear() => _storage.deleteAll();
}
