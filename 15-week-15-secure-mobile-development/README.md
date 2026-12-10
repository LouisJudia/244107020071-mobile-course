# 🔐 Minggu 15: Secure Mobile Development (Security Review & Hardening)

**Mahasiswa:** Louis Judia  
**NIM:** 244107020071  
**Kelas:** TI - 3F / Semester 5  
**Mata Kuliah:** Pemrograman Mobile  
**Versi Aplikasi Terhardening:** `1.5.0+15`  

---

## 📌 Tujuan & Ruang Lingkup

Modul Minggu 15 menerapkan pendekatan **Security by Design** pada aplikasi Flutter *Campus Notify* mengacu pada **OWASP Mobile Top 10 (2024)**, **OWASP MASVS/MASTG**, dan kepatuhan privasi **UU No. 27 Tahun 2022 (PDP)**:
- Melakukan *threat modeling* terhadap aset sensitif aplikasi dan skenario mini project layanan kampus.
- Menjalankan audit statis kode, konfigurasi Android, dan rantai pasok dependensi.
- Menerapkan perbaikan *hardening* nyata pada penyimpanan token, pengiriman API key, keamanan komunikasi HTTPS/Certificate Pinning, proteksi logging/screen (`FLAG_SECURE`), dan obfuscation binary release.
- Memverifikasi perbaikan dengan **uji negatif & regresi** (`94` unit/widget/security tests).

---

## 🛡️ Ringkasan Perbaikan Hardening (`SEC-001` s.d. `SEC-005`)

| ID | Area Perbaikan | Lokasi File | Ringkasan Perubahan |
|---|---|---|---|
| **SEC-001** | API Key di Header & TLS Validation | [`lib/ai/ai_service.dart`](lib/ai/ai_service.dart) | Memindahkan Gemini API key dari URL `?key=...` ke header `x-goog-api-key` + menolak URL AI non-HTTPS |
| **SEC-002** | Android Platform & Screen Security | [`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml), [`network_security_config.xml`](android/app/src/main/res/xml/network_security_config.xml), [`MainActivity.kt`](android/app/src/main/kotlin/com/example/campus_notify/MainActivity.kt) | Menetapkan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, `@xml/network_security_config`, serta `FLAG_SECURE` di build release |
| **SEC-003** | Config `--dart-define`, Certificate Pinning, & Refresh 401 | [`lib/core/config/app_config.dart`](lib/core/config/app_config.dart), [`lib/core/network/api_client.dart`](lib/core/network/api_client.dart) | Memisahkan `API_BASE_URL`, memblokir request HTTP cleartext di Dio, menambah `buildPinnedHttpClient`, & membersihkan token saat 401 refresh kosong |
| **SEC-004** | Logging Aman & Redaksi PII | [`lib/core/monitoring/secure_logger.dart`](lib/core/monitoring/secure_logger.dart), [`lib/main.dart`](lib/main.dart), [`lib/messaging/push_service.dart`](lib/messaging/push_service.dart) | Mengganti `debugPrint` mentah dengan `SecureLogger` (`kDebugMode` only + `TelemetrySanitizer`) |
| **SEC-005** | Testable `TokenStore` & Build Obfuscation | [`lib/features/auth/data/datasources/token_store.dart`](lib/features/auth/data/datasources/token_store.dart), [`.github/workflows/flutter-release-w15.yml`](../.github/workflows/flutter-release-w15.yml) | Kontrak `abstract interface class TokenStore` (`SecureTokenStore` + `FakeTokenStore` di test) & `--obfuscate --split-debug-info` |

---

## ⚡ Cara Menjalankan Verifikasi Keamanan Secara Lokal

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
flutter test test/security_hardening_test.dart
flutter pub outdated
flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols --android-skip-build-dependency-validation
```

---

## 📖 Dokumen Deliverable Wajib
- [Threat Model & Mini Project Challenge (`docs/threat-model.md`)](docs/threat-model.md)
- [Security Review, Bukti Hardening, & AI Verification Challenge (`docs/security-review.md`)](docs/security-review.md)
- [Risk Register, Risiko Sisa, & Jawaban Refleksi (`docs/risk-register.md`)](docs/risk-register.md)
