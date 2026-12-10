# 🔍 Laporan Security Review, Hardening, & AI Challenge (Minggu 15)

**Nama Mahasiswa:** Louis Judia  
**NIM:** 244107020071  
**Kelas:** TI - 3F / Semester 5  
**Target Audit:** `Campus Notify` (`v1.4.0+14` $\rightarrow$ Hardened `v1.5.0+15`)  

---

## 1. Hasil Pemeriksaan Awal (Static & Supply Chain Audit)

Perintah audit statis yang dijalankan secara nyata pada proyek Minggu 15:
- `flutter analyze --fatal-infos` $\rightarrow$ **`No issues found!`**
- `flutter test` $\rightarrow$ **`94` tests passed (`All tests passed!`)**
- Pencarian indikasi nilai sensitif pada `lib/` (`Select-String` pattern `api_key|secret|password|token|http://`): tidak ditemukan secret/API key produksi yang di-hardcode (`defaultModelUrl` menggunakan HTTPS; mock token uji hanya ada pada `push_service.dart` fallback non-produksi dan `auth_repository_impl.dart` simulasi lokal).
- Audit dependensi (`flutter pub outdated` & `flutter pub deps --style=compact`):
  - Paket keamanan inti berada di versi modern: `flutter_secure_storage 11.2.0`, `dio 5.11.1`, `flutter_riverpod 3.5.0`, `http 1.6.0`.
  - Terdapat 4 direct dependencies yang memiliki rilis lebih baru (`cached_network_image 4.0.7 -> 4.1.1`, `go_router 18.1.4 -> 18.2.0`, `flutter_local_notifications 22.3.3 -> 23.0.4`, `cupertino_icons 1.0.9 -> 2.0.0`), dikunci di `pubspec.lock` dan aman untuk stabilitas build saat ini (direncanakan update berkala di CI).

---

## 2. Daftar Temuan & Perbaikan Nyata (Security Findings)

### `SEC-001`: Pengiriman Gemini API Key melalui URL Query String
- **OWASP Mobile Top 10:** M1 (Improper Credential Usage), M6 (Inadequate Privacy Controls)
- **Bukti Sebelum:** `lib/ai/ai_service.dart` line 45 mengirim key lewat `Uri.parse('$_apiUrl?key=$apiKey')` dan `lib/ai/ai_service.dart` belum memvalidasi skema HTTPS pada URL kustom.
- **Dampak:** Query string URL sering tercatat dalam proxy log, server access log, maupun crash telemetry URL, sehingga membocorkan API key.
- **Mitigasi (Sesudah):**
  - Memindahkan API key ke HTTP header `'x-goog-api-key': apiKey` (`lib/ai/ai_service.dart`).
  - Menambahkan validasi `AppConfig.isSecureEndpoint(endpoint)` agar endpoint AI non-HTTPS ditolak sebelum network call.
  - Menyamarkan exception jaringan via `TelemetrySanitizer.sanitizeText`.
- **Verifikasi:** Test `AiService` di `test/ai_service_test.dart` & uji negatif cleartext pada `test/security_hardening_test.dart` lulus.
- **Status:** ✅ **Diperbaiki (`v1.5.0+15`)**

---

### `SEC-002`: Konfigurasi Android Mengizinkan Backup & Tidak Memblokir Cleartext HTTP
- **OWASP Mobile Top 10:** M8 (Security Misconfiguration), M5 (Insecure Communication)
- **Bukti Sebelum:** `android/app/src/main/AndroidManifest.xml` tidak mendeklarasikan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, maupun `@xml/network_security_config`; `MainActivity.kt` belum mengaktifkan `FLAG_SECURE` di build release.
- **Dampak:** Data preferensi lokal berisiko terbaca lewat *Android Auto Backup / ADB backup* dan traffic HTTP tidak sengaja berpotensi lolos pada Android versi lama atau konfigurasi tertentu.
- **Mitigasi (Sesudah):**
  - Menambahkan [`network_security_config.xml`](../android/app/src/main/res/xml/network_security_config.xml) dengan `cleartextTrafficPermitted="false"`.
  - Memperbarui [`AndroidManifest.xml`](../android/app/src/main/AndroidManifest.xml) dengan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, dan `android:networkSecurityConfig="@xml/network_security_config"`.
  - Menambahkan proteksi `WindowManager.LayoutParams.FLAG_SECURE` pada [`MainActivity.kt`](../android/app/src/main/kotlin/com/example/campus_notify/MainActivity.kt) khusus untuk build release (`!isDebuggable`).
- **Verifikasi:** Diuji otomatis lewat file assertion di `test/security_hardening_test.dart` dan kompilasi `flutter build apk --release --obfuscate`.
- **Status:** ✅ **Diperbaiki (`v1.5.0+15`)**

---

### `SEC-003`: Hardcoded API Base URL, Tidak Ada Certificate Pinning, & Celah 401 Empty Refresh
- **OWASP Mobile Top 10:** M5 (Insecure Communication), M1 (Improper Credential Usage), M3 (Insecure Auth)
- **Bukti Sebelum:** `lib/core/network/api_client.dart` meng-hardcode `baseUrl: 'https://example-campus-api.test'`, tidak memiliki adapter pinning sertifikat, dan saat `onRequest` melakukan `handler.reject` untuk simulasi 401 dengan `refresh == ''`, `onError` terlewati sehingga token lama (`expired-token`) tidak terhapus.
- **Dampak:** Konfigurasi lingkungan tidak fleksibel; risiko *MitM* meningkat tanpa pinning; dan sesi stale berpotensi tertinggal di klien ketika refresh token kosong.
- **Mitigasi (Sesudah):**
  - Membuat [`lib/core/config/app_config.dart`](../lib/core/config/app_config.dart) berbasis `String.fromEnvironment('API_BASE_URL')` & `APP_ENV` (hanya konfigurasi publik).
  - Menambahkan `buildPinnedHttpClient({Uint8List? pinnedCaBytes})` dengan `SecurityContext(withTrustedRoots: false)` serta `badCertificateCallback = (_, _, _) => false` pada [`api_client.dart`](../lib/core/network/api_client.dart).
  - Memisahkan interceptor `AuthRefreshErrorInterceptor` (`callFollowingErrorInterceptor: true`) dan memanggil `await store.clear()` apabila `refresh` null atau kosong.
- **Verifikasi:** 4 skenario uji negatif di `test/security_hardening_test.dart` (`cleartext rejected`, `invalid PEM rejected`, `401 empty refresh clears tokens`, `401 valid refresh retries`) seluruhnya lulus.
- **Status:** ✅ **Diperbaiki (`v1.5.0+15`)**

---

### `SEC-004`: Logging `debugPrint` Mentah Tidak Terkunci `kDebugMode`
- **OWASP Mobile Top 10:** M6 (Inadequate Privacy Controls), M9 (Insecure Data Storage)
- **Bukti Sebelum:** `lib/main.dart` dan `lib/messaging/push_service.dart` memanggil `debugPrint('... $e')` secara langsung tanpa guard mode debug maupun sanitasi string error.
- **Dampak:** Pesan exception mentah berpotensi muncul di *device logcat* pada build rilis dan mengekspose token/URL/detail internal.
- **Mitigasi (Sesudah):** Membuat [`lib/core/monitoring/secure_logger.dart`](../lib/core/monitoring/secure_logger.dart) yang memblokir output log di non-debug mode (`if (!kDebugMode) return;`) dan menyaring setiap pesan melalui `TelemetrySanitizer.sanitizeText`.
- **Verifikasi:** Unit test `SecureLogger.formatSanitized` pada `test/security_hardening_test.dart` memastikan email, Bearer token, password, NIK, dan nomor HP teredaksi.
- **Status:** ✅ **Diperbaiki (`v1.5.0+15`)**

---

### `SEC-005`: Ketiadaan Abstraksi `TokenStore` Teruji & Build Release Tanpa Obfuscation
- **OWASP Mobile Top 10:** M9 (Insecure Data Storage), M7 (Insufficient Binary Protections)
- **Bukti Sebelum:** `lib/features/auth/data/datasources/token_store.dart` berupa kelas konkret tunggal tanpa `AndroidOptions` eksplisit; workflow release Minggu 14 belum menerapkan `--obfuscate --split-debug-info`.
- **Dampak:** Pengujian negatif lifecycle token sulit diisolasi, dan simbol Dart pada APK/AAB release mudah dibaca lewat tools statis.
- **Mitigasi (Sesudah):**
  - Merefaktor [`token_store.dart`](../lib/features/auth/data/datasources/token_store.dart) menjadi `abstract interface class TokenStore` + `SecureTokenStore` dengan `AndroidOptions(resetOnError: true, migrateWithBackup: false)`.
  - Mengaktifkan `--obfuscate --split-debug-info=build/app/outputs/symbols` pada kompilasi rilis dan workflow `.github/workflows/flutter-release-w15.yml`.
- **Status:** ✅ **Diperbaiki (`v1.5.0+15`)**

---

## 3. AI Challenge: Review Keamanan dengan Verifikasi

### A. Prompt yang Dikirim (Konteks Tersamarkan)
```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter, autentikasi JWT, Dio, flutter_secure_storage 11.2.0, AndroidManifest.
Tugas: petakan potongan kode berikut ke OWASP Mobile Top 10 (2024).
Untuk setiap temuan, berikan: kategori, alasan, dampak, bukti yang perlu diperiksa,
dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang API atau perilaku paket.
Kode (sudah disamarkan):
- AiService: client.post(Uri.parse('$baseUrl?key=$key'))
- TokenStore: const FlutterSecureStorage() tanpa aOptions eksplisit
- AndroidManifest: <application android:label="campus_notify" ...> tanpa allowBackup & networkSecurityConfig
- ApiClient: onRequest reject 401 -> onError refresh token
```

### B. Hasil AI Verification Checklist & Koreksi Manual
| Temuan / Saran AI | Status Verifikasi | Catatan Pemeriksaan Manusia |
|---|---|---|
| API key di `?key=...` rentan bocor (M1) | ✅ Valid | Diterima; diperbaiki ke HTTP header `x-goog-api-key` + validasi HTTPS. |
| Tambahkan `AndroidOptions(encryptedSharedPreferences: true)` | ❌ **Ditolak (Usang)** | Setelah dicek langsung di `flutter_secure_storage 11.2.0` (`android_options.dart`), parameter `encryptedSharedPreferences` sudah dihapus dan digantikan default AES-GCM + RSA OAEP dengan opsi `migrateWithBackup: false` & `resetOnError: true`. |
| Tambahkan `android:allowBackup="false"` & `network_security_config` | ✅ Valid | Diterima & diverifikasi dengan file `xml` serta test otomatis. |
| Tambahkan Certificate Pinning dengan `badCertificateCallback => false` | ✅ Valid | Diterima dalam bentuk `buildPinnedHttpClient`; diwajibkan dokumentasi rotasi CA agar tidak memblokir pengguna saat sertifikat kadaluwarsa. |
| AI tidak mendeteksi bug `handler.reject` Dio yang melewatkan `onError` refresh (False Negative) | ⚠️ Ditemukan oleh Negative Test | Ditemukan melalui uji negatif `401 on protected endpoint clears stale tokens when refresh is empty`, lalu diperbaiki memakai `callFollowingErrorInterceptor: true`. |

### C. Refactoring Challenge
Dipilih temuan prioritas tinggi **`SEC-001` & `SEC-003`** (`AiService` header key + `ApiClient` 401 cleartext & refresh lifecycle):
- **Sebelum:** Key di URL + tidak ada uji negatif token kedaluwarsa saat `refresh == ''`.
- **Sesudah:** Key di HTTP header `x-goog-api-key`, penolakan cleartext HTTP di interceptor & `AiService`, pemisahan `AuthRefreshErrorInterceptor`, serta penambahan 9 test keamanan baru pada [`test/security_hardening_test.dart`](../test/security_hardening_test.dart).

---

## 4. Batasan Verifikasi Dinamis & Alternatif

- **Batasan:** Tidak tersedia perangkat Android fisik/emulator ber-`adb` aktif (`flutter devices` mendeteksi Windows Desktop, Chrome, Edge) dan tidak dipasang server MobSF lokal. Oleh karena itu, perintah `adb shell run-as ... cat shared_prefs/...` tidak dapat dijalankan langsung pada perangkat fisik.
- **Demonstrasi Alternatif yang Benar-Benar Dijalankan:** Verifikasi perilaku dilakukan melalui (1) **94 automated unit/widget/negative security tests** (`flutter test`), (2) static analysis ketat (`flutter analyze --fatal-infos` $\rightarrow$ `No issues found!`), (3) audit dependensi (`flutter pub outdated`), dan (4) kompilasi nyata **Obfuscated Release APK** (`--obfuscate --split-debug-info=build/app/outputs/symbols` $\rightarrow$ `app-release.apk` berukuran `49.1MB` beserta simbol `app.android-arm.symbols`, `app.android-arm64.symbols`, `app.android-x64.symbols`) secara lokal dan di runner GitHub Actions.
