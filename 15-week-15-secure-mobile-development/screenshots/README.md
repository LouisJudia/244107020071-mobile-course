# Bukti Verifikasi Keamanan (Minggu 15)

Direktori ini disediakan sesuai struktur deliverable Codelab Minggu 15.

**Keterbatasan Perangkat & Layanan:**
- Pada lingkungan kerja praktikum saat ini tidak terdapat perangkat Android fisik/emulator ber-`adb` (`flutter devices` mendeteksi Windows Desktop, Chrome, dan Edge) maupun server lokal MobSF.
- Sesuai pedoman codelab (*"Jika layanan atau perangkat tertentu tidak tersedia, dokumentasikan alternatif yang digunakan beserta keterbatasannya. Jangan membuat bukti pengujian yang tidak benar-benar dilakukan"*), tidak dibuat tangkapan layar perangkat/`adb` fiktif.
- Sebagai bukti nyata yang benar-benar dieksekusi:
  1. Seluruh hasil `flutter analyze --fatal-infos`, `flutter test` (**94 tests passed** termasuk 10 test negatif & hardening di `test/security_hardening_test.dart`), serta `flutter pub outdated` terdokumentasi di [`../docs/security-review.md`](../docs/security-review.md).
  2. Kompilasi nyata **Obfuscated Release APK** (`--obfuscate --split-debug-info=build/app/outputs/symbols`) dan **Release AAB** berjalan di lokal dan di GitHub Actions workflow [`flutter-release-w15.yml`](../../.github/workflows/flutter-release-w15.yml).
