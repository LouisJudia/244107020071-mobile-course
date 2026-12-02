# 🤖 AI Assistance & Engineering Log: Week 14 - Deployment & Monitoring

**Nama Mahasiswa:** Louis Judia  
**NIM:** 244107020071  
**Kelas:** TI - 3F / Semester 5  
**Mata Kuliah:** Pemrograman Mobile  

---

## 1. Peran & Tanggung Jawab Penggunaan AI

Pada modul Minggu 14 ini, asisten AI digunakan sebagai pendamping rekayasa perangkat lunak untuk:
1. Merancang arsitektur lapisan observabilitas (`TelemetryService`, `TelemetrySanitizer`, `TelemetryMonitorPage`) yang kompatibel dengan pola Clean Architecture & Riverpod 3 proyek.
2. Menyusun hipotesis dan perbaikan pencegahan untuk insiden `type 'Null' is not a subtype of type 'String'` pada deserialisasi JSON model pengumuman.
3. Memverifikasi konfigurasi pipeline build Release AAB/APK serta menyusun laporan rilis yang objektif dan transparan.

**Prinsip Etika & Kontrol Manusia:** AI tidak menentukan keputusan akhir Go/No-Go rilis, dan tidak ada bukti dashboard layanan berbayar/eksternal yang dipalsukan.

---

## 2. Protokol Penyamanan Log (PII Redaction) Sebelum Berbagi ke AI

Sebelum menyalin error atau konteks insiden ke AI, seluruh data sensitif (token Bearer, email mahasiswa, NIK 16 digit, nomor HP, dan API key) disamarkan terlebih dahulu menggunakan `TelemetrySanitizer`.

### Contoh Log Mentah (DILARANG dibagikan langsung ke AI):
```text
Request failed for louis.mahasiswa@polinema.ac.id
Headers: Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.secret_payload.sig
User Payload: nik=3573010101010001 phone=081234567890
Url: https://generativelanguage.googleapis.com/v1beta?key=AIzaSyDummySecret1234567890
Error: type 'Null' is not a subtype of type 'String' at AnnouncementModel.fromMap
```

### Konteks Tersamarkan yang Aman Dibagikan ke AI (`exportMaskedLogsForAi()`):
```text
=== CampusNotify Masked Telemetry Report ===
Version: 1.4.0+14
Release Track: internal_beta
Message: Request failed for [EMAIL_REDACTED] Bearer [TOKEN_REDACTED]
nik=[NIK_REDACTED] [PHONE_REDACTED] key=[API_KEY_REDACTED]
Error: type 'Null' is not a subtype of type 'String' at AnnouncementModel.fromMap
```

---

## 3. Verifikasi Manual terhadap Saran & Kode AI

Setiap saran, hipotesis, dan kode yang dihasilkan diverifikasi secara manual dan otomatis melalui langkah berikut:

| Item yang Dihasilkan AI | Cara Verifikasi Manual & Otomatis | Hasil Aktual |
|---|---|---|
| Global Error Handlers (`FlutterError.onError` & `PlatformDispatcher.instance.onError`) | Diuji via `configureGlobalErrorHandlers` di `test/telemetry_monitoring_test.dart` | ✅ Tertangkap & tersamarkan |
| Sanitasi PII (`TelemetrySanitizer`) | Diuji dengan string campuran email, Bearer token, API key, NIK 16 digit, nomor HP, serta blocked keys Analytics (`email`, `token`, `password`, `payload`) | ✅ Seluruh PII teredaksi |
| Perbaikan Null-Safe `AnnouncementModel.fromJson` | Diuji dengan payload `null` dan tipe `int` di regression test `telemetry_monitoring_test.dart` | ✅ Tidak crash `Null` subtype |
| Kode Lint & Standar Format | Menjalankan `dart format --output=none --set-exit-if-changed .` & `flutter analyze --fatal-infos` | ✅ 0 changes, No issues found! |
| Build Artefak Rilis | Menjalankan `flutter build appbundle --release` & `flutter build apk --release` (lokal & CI) | ✅ AAB (51.1 MB) & APK (52.6 MB) berhasil dibangun |

---

## 4. Hasil Pengukuran Lokal Terbaru

| Perintah Verifikasi | Output Aktual Teramati | Status |
|---|---|:---:|
| `dart format --output=none --set-exit-if-changed .` | `Formatted 57 files (0 changed) in 1.63 seconds.` | ✅ PASS |
| `flutter analyze --fatal-infos` | `No issues found! (ran in 32.8s)` | ✅ PASS |
| `flutter test` | `00:28 +84: All tests passed!` (78 lama + 6 baru telemetry & regresi) | ✅ PASS |
| `flutter build appbundle --release --android-skip-build-dependency-validation` | `Built build\app\outputs\bundle\release\app-release.aab (51.1MB)` | ✅ PASS |
| `flutter build apk --release --android-skip-build-dependency-validation` | `Built build\app\outputs\flutter-apk\app-release.apk (52.6MB)` | ✅ PASS |
