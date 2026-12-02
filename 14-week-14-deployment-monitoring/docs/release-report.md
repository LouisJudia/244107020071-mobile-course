# 🚀 Laporan Rilis Beta & Monitoring: Minggu 14 (Deployment & Monitoring)

**Nama Mahasiswa:** Louis Judia  
**NIM:** 244107020071  
**Kelas:** TI - 3F / Semester 5  
**Mata Kuliah:** Pemrograman Mobile  
**Modul:** Minggu 14 - Deployment dan Monitoring  

---

## 1. Identitas Kandidat Rilis (Release Candidate)

| Atribut | Nilai |
|---|---|
| **Nama Aplikasi** | Campus Notify (`com.example.campus_notify`) |
| **Versi & Build Number** | `1.4.0+14` (`versionName: 1.4.0`, `versionCode: 14`) |
| **Git Tag** | `v1.4.0-beta.1` |
| **Track Distribusi** | Internal Testing / Beta Terbatas (via GitHub Actions Private Artifacts sebagai demonstrasi alternatif) |
| **Artefak Release AAB** | `build/app/outputs/bundle/release/app-release.aab` (51.1 MB) |
| **Artefak Release APK** | `build/app/outputs/flutter-apk/app-release.apk` (52.6 MB) |
| **Workflow Pipeline** | `.github/workflows/flutter-release-w14.yml` (`release-candidate-v1.4.0-b14`) |

```mermaid
flowchart LR
    A["Commit + Tag v1.4.0-beta.1"] --> B["CI Checks: Format, Analyze, 84 Tests"]
    B --> C["Build Release AAB & APK (1.4.0+14)"]
    C --> D["Distribusi Internal Beta Terbatas"]
    D --> E["Telemetry: Crashlytics Adapter & Analytics"]
    E --> F["Triage Insiden & Keputusan Go/No-Go"]
```

---

## 2. Alur Distribusi Beta & Keterbatasan Layanan Eksternal

Sesuai panduan Codelab Minggu 14:
1. **Jalur Standar Industri:** Unggah `app-release.aab` ke **Google Play Console -> Internal testing** atau **Firebase App Distribution**, undang daftar tester terotorisasi melalui email/grup, dan distribusikan tautan *opt-in* secara privat.
2. **Demonstrasi Alternatif & Keterbatasan Aktual di Lingkungan Praktikum:**
   - **Keterbatasan:** Akun berbayar **Google Play Console Developer**, perangkat Android fisik/USB terhubung (`flutter devices` saat ini mendeteksi Windows Desktop, Chrome, Edge), serta proyek **Firebase Console** live (`google-services.json` / `firebase_options.dart`) tidak tersedia pada lingkungan praktikum ini. Selain itu, plugin native Firebase legacy memiliki isu kompatibilitas pada Gradle 9.3.1 / AGP 9.1 headless CI sebagaimana terdokumentasi di Minggu 13.
   - **Implementasi Alternatif yang Benar-Benar Dijalankan:**
     1. Build nyata **`app-release.aab` (51.1 MB)** dan **`app-release.apk` (52.6 MB)** dikompilasi secara deterministik baik lokal maupun pada runner GitHub Actions (`release-candidate-v1.4.0-b14`), tanpa memalsukan screenshot dashboard Play Console/Firebase.
     2. Implementasi **Clean Architecture Telemetry Layer** (`TelemetryService` + `LocalTelemetryService` di `lib/core/monitoring/`) dengan kontrak API setara `FirebaseCrashlytics.instance` dan `FirebaseAnalytics.instance`, terhubung langsung ke `FlutterError.onError` dan `PlatformDispatcher.instance.onError` di `lib/main.dart`.
     3. Layar diagnostik internal **`TelemetryMonitorPage` (`/telemetry`)** untuk memicu dan menginspeksi event `beta_feedback_sent`, non-fatal/fatal test report, serta ekspor log tersamarkan secara langsung di aplikasi.

---

## 3. Gerbang Sebelum Mengunggah (Pre-Release Gate Checklist)

- [x] `dart format --output=none --set-exit-if-changed .` lulus (57 files checked, 0 changed).
- [x] `flutter analyze --fatal-infos` lulus (`No issues found!`).
- [x] `flutter test` lulus seluruhnya (**84 tests passed** tanpa skip).
- [x] Versi di `pubspec.yaml` dinaikkan ke `1.4.0+14` (tidak memakai nomor build lama `+13`).
- [x] Tidak ada keystore produksi, API key privat, atau kredensial sensitif di dalam repository.
- [x] Sanitasi otomatis PII (`TelemetrySanitizer`) aktif sebelum error, breadcrumb, maupun event Analytics dicatat.
- [x] Catatan rilis & laporan insiden terdokumentasi di `docs/release-report.md`.
- [ ] *Pending sebelum rilis publik:* Konfigurasi Play App Signing / production upload keystore via GitHub Secrets (`KEYSTORE_BASE64`) serta uji coba di perangkat Android fisik sebelum promosi dari Internal Track ke Production.

---

## 4. Konfigurasi Telemetry, Crashlytics Adapter, & Analytics

### A. Penanganan Error Global (`lib/main.dart`)
Fungsi `configureGlobalErrorHandlers()` dijalankan setelah `WidgetsFlutterBinding.ensureInitialized()`:
- `FlutterError.onError`: Meneruskan error UI/framework ke `TelemetryService.instance.recordFlutterFatalError(details)`.
- `PlatformDispatcher.instance.onError`: Menangkap error asinkron/platform yang tidak tertangani dan mengirimkannya melalui `TelemetryService.instance.recordError(error, stack, fatal: true)` sebelum mengembalikan `true`.

### B. Spesifikasi Event Analytics Non-Sensitif
| Nama Event | Trigger di UI | Parameter Terdokumentasi | Data yang Dilarang (Diblokir Otomatis) |
|---|---|---|---|
| `beta_feedback_sent` | Tombol `Feedback` di `HomePage` atau tombol `Kirim Beta Feedback` di `TelemetryMonitorPage` | `screen_name` (`home` / `telemetry_monitor`), `release_track` (`internal_beta`) | `email`, `nik`, `token`, `password`, `phone`, `payload`, `body`, `content` (otomatis dibuang oleh `TelemetrySanitizer.sanitizeAnalyticsParameters`) |

### C. Verifikasi Telemetry & Redaksi PII (Langkah Uji Tester)
1. **Verifikasi Lokal & UI Test (`test/telemetry_monitoring_test.dart`):**
   - Menekan tombol `Kirim Beta Feedback` -> Event `beta_feedback_sent` tercatat dengan parameter bersih (`{'screen_name': 'telemetry_monitor', 'release_track': 'internal_beta'}`).
   - Menekan tombol `Uji Non-Fatal Error` -> Error `FormatException` tercatat sebagai laporan Non-Fatal (`nonFatalCount = 1`) tanpa mengganggu jalannya aplikasi.
   - Menekan tombol `Uji Redaksi PII` -> Input berisi email, Bearer token, NIK 16 digit, dan nomor HP otomatis berubah menjadi `[EMAIL_REDACTED]`, `[TOKEN_REDACTED]`, `[NIK_REDACTED]`, dan `[PHONE_REDACTED]`.
   - Menekan tombol `Uji Crash Fatal` -> Memunculkan dialog konfirmasi keamanan khusus build uji sebelum mencatat event fatal ke telemetry.

---

## 5. Analisis Insiden Beta & Keputusan Tindak Lanjut (Triage)

### Studi Insiden: Crash `type 'Null' is not a subtype of type 'String'` saat Parsing JSON Detail
- **Skenario & Gejala:** Pada skenario kandidat beta, ditemukan error parsing saat membuka layar detail ketika payload JSON API mengembalikan field `null` atau bertipe non-String (`type 'Null' is not a subtype of type 'String'`).
- **Dampak:** Mengganggu alur utama pembacaan pengumuman oleh pengguna.
- **Bukti & Tindak Lanjut Teknis:**
  1. Memperkuat `AnnouncementModel.fromMap` serta menambahkan factory `AnnouncementModel.fromJson` di `lib/features/announcements/data/models/announcement_model.dart` menggunakan konversi null-safe (`map['field']?.toString() ?? default`).
  2. Menambahkan **Regression Test** khusus pada `test/telemetry_monitoring_test.dart` (*Incident Regression Test (Week 14 Slide Challenge)*) yang menguji payload malformed berisi `null` dan `int`.
- **Keputusan Rilis (Go / Hold Decision):**
  - **Jika ditemukan di build beta sebelum perbaikan:** **HOLD** — hentikan perluasan distribusi ke track lebih luas hingga penyebab direproduksi, diperbaiki, dan diuji regresi.
  - **Status di kandidat `v1.4.0+14` saat ini:** **READY FOR INTERNAL TESTING** — perbaikan null-safe dan regression test telah lolos; **BELUM** dipromosikan ke Production hingga pengujian perangkat Android fisik dan signing produksi terkonfirmasi.

---

## 6. Refleksi Codelab Minggu 14

1. **Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
   > Diperlukan bukti objektif berupa: (a) seluruh pipeline CI (`format`, `analyze --fatal-infos`, `flutter test`, dan build `appbundle`) berstatus lulus pada commit & tag kandidat; (b) peningkatan metrik *crash-free users/sessions* pada kelompok tester internal tanpa issue fatal pada alur utama; (c) verifikasi bahwa event Analytics dan laporan Crashlytics benar-benar tercatat dengan versi build yang sesuai serta bebas kebocoran PII; dan (d) catatan reproduksi & hasil smoke test positif pada perangkat uji nyata.

2. **Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?**
   > Keputusan diambil berbasis dampak dan reproduktifitas, bukan asumsi atau sekadar status build sukses. Jika muncul crash baru atau bug fungsional yang memengaruhi alur utama (login, daftar/detail pengumuman, atau chat AI), atau ditemukan kebocoran data sensitif pada log, rilis **ditahan (HOLD / rollback track)** hingga akar masalah direproduksi, diperbaiki beserta regression test, dan dibangun ulang dengan `buildNumber` baru. Rilis hanya dilanjutkan jika masalah berisiko kritis bernilai nol dan fitur utama terverifikasi stabil.

3. **Data apa yang tidak perlu dikirim ke layanan monitoring?**
   > Layanan monitoring (Crashlytics, Analytics, maupun AI log triage) **tidak boleh** menerima data pribadi dan kredensial pengguna: password, token autentikasi (`Access Token`, `Refresh Token`, `FCM Token`, API key), alamat email, NIK/identitas kependudukan, nomor telepon, isi teks/pesan pribadi formulir, serta URL privat yang memuat parameter rahasia. Cukup kirimkan identitas teknis non-sensitif seperti versi aplikasi, build number, tipe perangkat/OS, nama layar (`screen_name`), serta stack trace yang sudah disamarkan.
