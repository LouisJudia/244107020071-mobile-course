# 🚀 Minggu 14: Deployment & Monitoring (Beta Release, Telemetry, & Triage)

**Mahasiswa:** Louis Judia  
**NIM:** 244107020071  
**Kelas:** TI - 3F / Semester 5  
**Mata Kuliah:** Pemrograman Mobile  
**Versi Kandidat Rilis:** `1.4.0+14` (Git Tag: `v1.4.0-beta.1`)  

---

## 📌 Ringkasan Modul

Modul Minggu 14 berfokus pada alur lengkap **Deployment & Post-Release Monitoring** dari kandidat rilis CI hingga distribusi beta terbatas, pengumpulan sinyal telemetry (Crashlytics-style & Analytics non-sensitif), penyamaran PII (*Personally Identifiable Information*), serta triage insiden untuk mengambil keputusan rilis berbasis bukti.

### Fitur & Implementasi Utama:
1. **Global Error Capturing (`lib/main.dart`):**
   - Menangkap error UI/framework melalui `FlutterError.onError` dan error asinkron/platform melalui `PlatformDispatcher.instance.onError`.
2. **Telemetry & PII Sanitization Layer (`lib/core/monitoring/`):**
   - `TelemetrySanitizer`: Memastikan token Bearer, API key, password, email, NIK 16 digit, nomor HP, dan parameter terlarang pada Analytics dibuang/disamarkan sebelum dicatat atau dikirim ke AI.
   - `TelemetryService` & `LocalTelemetryService`: Interface observabilitas yang kompatibel dengan pola `FirebaseCrashlytics` & `FirebaseAnalytics` (`recordFlutterFatalError`, `recordError`, `logEvent(name: 'beta_feedback_sent', ...)`).
3. **Beta Monitoring & Diagnostics UI (`lib/features/monitoring/`):**
   - Layar `/telemetry` (`TelemetryMonitorPage`) untuk memicu event `beta_feedback_sent`, mensimulasikan laporan error non-fatal/fatal (dengan konfirmasi aman khusus build uji), menguji redaksi PII, dan mengekspor log tersamarkan untuk triage AI.
4. **Hardening & Regression Test (`AnnouncementModel.fromJson`):**
   - Penanganan null-safe untuk mencegah crash `type 'Null' is not a subtype of type 'String'` saat deserialisasi JSON.
5. **Release Candidate Packaging & Automation:**
   - Workflow `.github/workflows/flutter-release-w14.yml` membangun **`app-release.aab` (51.1 MB)** dan **`app-release.apk` (52.6 MB)** dan mengunggahnya sebagai artefak `release-candidate-v1.4.0-b14`.

---

## 📂 Struktur Tambahan Minggu 14

```
14-week-14-deployment-monitoring/
├── lib/
│   ├── core/monitoring/
│   │   ├── telemetry_sanitizer.dart       # Redaksi otomatis PII & parameter Analytics
│   │   ├── telemetry_service.dart         # Abstraksi Crashlytics/Analytics & ekspor AI
│   │   └── telemetry_providers.dart       # State management Riverpod 3 telemetry
│   ├── features/monitoring/presentation/pages/
│   │   └── telemetry_monitor_page.dart    # Dashboard diagnostik & beta feedback
│   ├── features/announcements/data/models/
│   │   └── announcement_model.dart        # Diperkuat dari crash tipe Null/non-String
│   └── main.dart                          # Global FlutterError & PlatformDispatcher hooks
├── test/
│   └── telemetry_monitoring_test.dart     # 6 suite baru: sanitasi, error hooks, regresi, UI
├── docs/
│   ├── release-report.md                  # Laporan kandidat rilis, keterbatasan, triage & refleksi
│   └── ai-log.md                          # Log konteks log tersamarkan & verifikasi manual
└── pubspec.yaml                           # version: 1.4.0+14
```

---

## ⚡ Perintah Verifikasi & Build Rilis

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
flutter build appbundle --release --android-skip-build-dependency-validation
flutter build apk --release --android-skip-build-dependency-validation
```

---

## 📖 Dokumentasi Terkait
- [Laporan Kandidat Rilis, Bukti Telemetry, Triage & Refleksi (`docs/release-report.md`)](docs/release-report.md)
- [Log Penggunaan AI & Penyamaran Log (`docs/ai-log.md`)](docs/ai-log.md)
