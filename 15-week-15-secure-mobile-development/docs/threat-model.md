# 🛡️ Threat Model: Campus Notify (`v1.5.0+15`)

**Nama Mahasiswa:** Louis Judia  
**NIM:** 244107020071  
**Kelas:** TI - 3F / Semester 5  
**Mata Kuliah:** Pemrograman Mobile — Minggu 15 (Secure Mobile Development)  

---

## 1. Empat Pertanyaan Dasar Threat Modeling

1. **Apa yang dilindungi?**
   Kredensial autentikasi (`access_token`, `refresh_token`), `Gemini API Key` milik pengguna, data pribadi pengguna (`email` kampus, NIK/nomor HP yang tidak sengaja dimasukkan ke prompt AI/log), integritas jalur komunikasi API, dan binary aplikasi.
2. **Siapa yang berpotensi menyalahgunakan?**
   Penyerang di jaringan publik (MitM), pihak dengan akses fisik ke perangkat (*rooted* / Android Auto Backup), aplikasi pihak ketiga berbahaya pada perangkat, atau penyerang rantai pasok (*supply chain*).
3. **Bagaimana jalur serangannya?**
   Penyimpanan lokal/backup Android, URL query string di proxy log, lalu lintas HTTP *cleartext* / sertifikat palsu, log debug & clipboard, serta dekompilasi binary APK tanpa obfuscation.
4. **Kontrol apa yang tersedia?**
   OS Keystore/Keychain (`flutter_secure_storage`), HTTPS + Certificate Pinning (`SecurityContext`), Android `allowBackup="false"` & `network_security_config`, `FLAG_SECURE` di release, `TelemetrySanitizer` + `SecureLogger`, dan binary `--obfuscate --split-debug-info`.

---

## 2. Tabel Threat Modeling Aset Aplikasi (OWASP Mobile Top 10 - 2024)

| ID | Aset yang Dilindungi | Ancaman & Jalur Serangan | Pemetaan OWASP | Kontrol Awal (Sebelum Minggu 15) | Likelihood | Impact | Tingkat Risiko Awal | Kontrol Setelah Hardening |
|---|---|---|---|---|---|---|---|---|
| **AST-01** | JWT `access_token` & `refresh_token` | Ekstraksi lewat Android Auto Backup / perangkat *rooted* | **M9** (Insecure Data Storage) / **M1** | Disimpan via `FlutterSecureStorage()`, tetapi `allowBackup` belum dikunci & belum ada interface pengujian terisolasi | Sedang | Tinggi | 🔴 **Tinggi** | `SecureTokenStore` (`migrateWithBackup: false`, `resetOnError: true`), `android:allowBackup="false"`, + `FakeTokenStore` test |
| **AST-02** | Gemini AI API Key pengguna | Kebocoran kunci API melalui URL query parameter `?key=...` di proxy / server access log | **M1** (Improper Credential Usage) / **M6** | API key sudah disimpan di `FlutterSecureStorage`, namun dikirim lewat URL `?key=$apiKey` pada `AiService.ask` | Tinggi | Tinggi | 🔴 **Tinggi** | Dipindahkan ke HTTP header `x-goog-api-key`, validasi HTTPS wajib, sanitasi exception |
| **AST-03** | Komunikasi API Kampus & Pengumuman | Penyadapan jaringan publik (MitM), *cleartext HTTP*, sertifikat palsu | **M5** (Insecure Communication) / **M8** | URL `baseUrl` di-hardcode HTTPS di `api_client.dart`, namun tanpa `network_security_config`, tanpa cleartext block, & tanpa pinning | Sedang | Tinggi | 🟠 **Sedang-Tinggi** | `network_security_config.xml` (`cleartextTrafficPermitted="false"`), Dio cleartext interceptor, `buildPinnedHttpClient` |
| **AST-04** | Data Pribadi Mahasiswa & Log Diagnostik (Email, NIK, No. HP) | Kebocoran melalui `debugPrint`, log error exception, clipboard, dan tangkapan layar saat *app switcher* | **M6** (Privacy Controls) / UU No. 27/2022 PDP | Sudah ada `TelemetrySanitizer`, namun masih ada `debugPrint` mentah di `push_service.dart` & `main.dart` tanpa guard `kDebugMode` | Sedang | Sedang-Tinggi | 🟠 **Sedang** | `SecureLogger` (aktif hanya `kDebugMode` + sanitasi PII otomatis) dan `FLAG_SECURE` di `MainActivity.kt` pada build non-debuggable |
| **AST-05** | Source Code Logic & Rantai Pasok Binary APK | *Reverse engineering* simbol Dart dan risiko paket pihak ketiga usang | **M7** (Binary Protections) / **M2** (Supply Chain) | `pubspec.lock` terkunci, tetapi release build belum `--obfuscate --split-debug-info` dan audit `pub outdated` belum terdokumentasi | Tinggi | Sedang | 🟡 **Sedang** | Build release wajib `--obfuscate --split-debug-info`, R8 Android aktif, audit `flutter pub outdated` & `deps` terdokumentasi |
| **AST-06** | Sesi & Otorisasi Aksi Pengguna | Token kedaluwarsa tetap tersisa saat gagal refresh / akses 401 | **M3** (Insecure Auth/Authz) | `api_client.dart` melewatkan `onError` saat `onRequest` melakukan reject internal 401 untuk empty refresh | Sedang | Sedang | 🟠 **Sedang** | Pemisahan `AuthRefreshErrorInterceptor` (`callFollowingErrorInterceptor: true`) & pembersihan `store.clear()` jika `refresh` kosong/gagal |

---

## 3. Mini Project / Industry Challenge: Security Review Skenario Kampus

**Konteks Skenario:** Aplikasi Mobile Informasi Akademik & Layanan Kampus (*Campus Notify*) dengan integrasi AI Asisten dan Notifikasi Akademik untuk mahasiswa Politeknik.

### A. Tiga Aset Paling Kritis & Ancaman Relevan
1. **Token Sesi & Identitas Mahasiswa (`access_token`, `refresh_token`, email akademik):** Berisiko penyalahgunaan akses akun kampus jika diekstrak dari perangkat yang hilang/di-*root* atau gagal dicabut saat logout (M1, M3, M9).
2. **Gemini API Key & Prompt Mahasiswa (Potensi PII: NIK/No. HP):** Berisiko kebocoran kuota finansial jika API key bocor dari URL/binary dan pelanggaran privasi UU PDP jika data pribadi mahasiswa dikirim ke layanan LLM pihak ketiga (M1, M6).
3. **Integritas Kanal Komunikasi API & Pengumuman Kampus:** Berisiko *man-in-the-middle (MitM)* dan injeksi pengumuman palsu pada Wi-Fi kampus publik bila TLS/cleartext dan sertifikat tidak dijaga ketat (M4, M5).

### B. Dua Kontrol Wajib Diterapkan vs. Dua Risiko yang Secara Sadar Diterima
- **Dua Kontrol Wajib:**
  1. **Penyimpanan Terenkripsi + Pengelolaan Secrets Bersih:** Wajib menyimpan token dan API key hanya melalui OS Keystore/Keychain (`SecureTokenStore` + `migrateWithBackup: false`) dan mengirim kredensial API melalui HTTP header (`x-goog-api-key`), bukan URL query string atau hardcoded Dart.
  2. **Komunikasi HTTPS Ketat & Minimisasi Data PII:** Wajib menolak `cleartextTrafficPermitted="false"`, memvalidasi HTTPS sebelum request keluar, menyamarkan PII di log/telemetry (`TelemetrySanitizer` + `SecureLogger`), dan mencabut token lokal saat logout/401.
- **Dua Risiko yang Secara Sadar Diterima (Sementara dalam Tahap Praktikum):**
  1. **Tidak Mengaktifkan Root/Jailbreak Detection Agresif:** Diterima pada tahap beta agar pengembang/dosen tetap dapat melakukan pengujian kompatibilitas di berbagai perangkat/emulator tanpa mengunci pengguna secara paksa (*false positive*), sambil mengandalkan otorisasi server sebagai pertahanan utama.
  2. **Gemini API Key Dikelola Pengguna di Sisi Klien (BYOK - Bring Your Own Key) Tanpa Backend Proxy BFF:** Diterima untuk scope praktikum mandiri tanpa server backend produksi; untuk rilis produksi kampus sesungguhnya, panggilan LLM wajib dipindahkan ke *Backend-for-Frontend (BFF)* di server kampus.

### C. Rencana Verifikasi Satu Sprint (2 Minggu)
- **Hari 1–3 (Static & Dependency Gate):** Jalankan `dart format`, `flutter analyze --fatal-infos`, scan regex secrets di `lib/`, serta audit `flutter pub outdated` & `flutter pub deps`.
- **Hari 4–7 (Automated Security & Negative Tests):** Jalankan seluruh unit/widget/negative security tests (`FakeTokenStore`, penolakan cleartext HTTP, validasi redaksi PII, pembersihan token pada 401).
- **Hari 8–10 (Build Hardening & Static APK Inspection):** Bangun APK/AAB dengan `--obfuscate --split-debug-info`, tinjau manifest/isi APK (`unzip -l` / MobSF opsional), dan verifikasi simbol terpisah.
- **Hari 11–14 (Dynamic Device Verification & Sign-off):** Uji perilaku `FLAG_SECURE`, uji *expiry/logout* token pada perangkat/emulator sah, dan finalisasi *Risk Register* sebelum rilis internal.

### D. Trade-off Keamanan, Kegunaan (UX), dan Jadwal Pengembangan
- **Keamanan vs. Kegunaan:** Penerapan `FLAG_SECURE` mencegah kebocoran data akademik di *recent apps* dan screenshot ilegal, namun membatasi tester mengambil screenshot langsung di build release (diatasi dengan mengaktifkannya hanya pada build non-debuggable).
- **Keamanan vs. Jadwal:** Mengimplementasikan backend proxy BFF dan rotasi sertifikat *live* membutuhkan infrastruktur server tambahan; oleh karena itu, untuk jadwal 1 sprint diprioritaskan pengamanan klien (header auth, cleartext enforcement, `buildPinnedHttpClient` siap pakai) sembari mencatat migrasi BFF pada *Risk Register*.
