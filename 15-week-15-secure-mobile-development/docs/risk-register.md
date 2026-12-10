# 📊 Risk Register & Refleksi Keamanan (Minggu 15)

**Nama Mahasiswa:** Louis Judia  
**NIM:** 244107020071  
**Aplikasi:** Campus Notify (`v1.5.0+15`)  

---

## 1. Risk Register (Status Setelah Hardening)

| ID Risiko | Deskripsi Risiko | Pemetaan OWASP | Kontrol / Mitigasi Saat Ini | Status | Risiko Sisa (*Residual Risk*) | Keputusan & Justifikasi | Pemilik & Jadwal Tindak Lanjut |
|---|---|---|---|---|---|---|---|
| **RSK-01** | Kebocoran API Key Gemini di URL / log proxy | M1, M6 | Dipindahkan ke header `x-goog-api-key`, `TelemetrySanitizer`, HTTPS check | ✅ **Mitigated** | Rendah-Sedang (kunci BYOK masih berada di memori/storage perangkat klien) | **Diterima sementara untuk scope praktikum.** Untuk produksi kampus, panggilan AI wajib dipindah ke Backend-for-Frontend (BFF) agar API key tidak pernah menyentuh perangkat pengguna. | Mahasiswa / Tech Lead — Target: Fase Produksi Kampus |
| **RSK-02** | Kebocoran token sesi via backup Android atau penyimpanan biasa | M9, M1 | `SecureTokenStore` (AES-GCM Keystore), `migrateWithBackup: false`, `allowBackup="false"`, pembersihan token saat logout & 401 | ✅ **Mitigated** | Rendah (hanya berisiko jika perangkat di-*root* pada level OS dengan akses RAM aktif) | **Diterima** dengan syarat sesi token di server tetap memiliki masa berlaku pendek (*short-lived JWT*) dan endpoint revokasi backend diaktifkan. | Tim Mobile & Backend — Ongoing |
| **RSK-03** | Lalu lintas *cleartext* HTTP & serangan MitM | M5, M8 | `network_security_config.xml` (`cleartextTrafficPermitted="false"`), `usesCleartextTraffic="false"`, interceptor HTTPS, `buildPinnedHttpClient` siap pakai | ✅ **Mitigated** | Sedang (`pinnedCaBytes` opsional saat runtime karena domain server kampus produksi belum aktif) | **Diterima dengan rencana tindak lanjut:** saat domain produksi resmi kampus ditetapkan, aset `.pem` CA + backup pin wajib diinjeksikan lewat `ENABLE_CERT_PINNING=true` disertai jadwal rotasi 90 hari sebelum kedaluwarsa. | Tim Infra & Mobile — Sebelum Go-Live |
| **RSK-04** | Kebocoran informasi melalui log debug & tangkapan layar perangkat | M6 | `SecureLogger` (`kDebugMode` only + PII redaction), `FLAG_SECURE` di `MainActivity.kt` untuk build non-debuggable | ✅ **Mitigated** | Sangat Rendah | **Diterima.** Layar sensitif di build release terlindungi dari screenshot dan preview *Recents*. | Tim Mobile — Selesai |
| **RSK-05** | Dekompilasi binary APK/AAB oleh penyerang | M7 | `--obfuscate --split-debug-info` + R8 minification pada build release CI & lokal | ✅ **Mitigated** | Rendah-Sedang (obfuscation memperlambat analisis, bukan enkripsi absolut) | **Diterima.** Otorisasi akses dan validasi input bisnis tidak pernah diserahkan pada keamanan sisi klien. | Tim Release — Selesai |
| **RSK-06** | Penandatanganan rilis menggunakan debug signing key di Gradle | M8, M7 | `build.gradle.kts` saat ini memakai signing debug untuk keperluan compile CI tanpa keystore produksi di Git | 🟡 **Open (Accepted for Coursework)** | Tinggi jika didistribusikan ke publik; Rendah di repo praktikum | **Diterima sementara untuk lingkungan praktikum.** Dilarang mendistribusikan artefak bertanda tangan debug ke Play Store; release produksi wajib menggunakan GitHub Secrets (`KEYSTORE_BASE64`) pada workflow terisolasi. | Release Manager — Sebelum Distribusi Publik |
| **RSK-07** | Dependensi direct non-kritis belum versi terbaru (mis. `go_router`, `cached_network_image`) | M2 | Versi terkunci di `pubspec.lock`, diaudit via `flutter pub outdated` | 🟡 **Monitored** | Rendah | **Diterima sementara** untuk menjaga stabilitas API, sambil menjadwalkan pembaruan rutin tiap sprint setelah uji regresi penuh. | Tim Mobile — Sprint Berikutnya |

---

## 2. Jawaban Pertanyaan Refleksi (Step 10 Codelab)

### 1. Risiko keamanan apa yang paling berdampak pada aplikasi Anda dan mengapa?
> Risiko paling berdampak adalah **M1 (Improper Credential Usage) & M9 (Insecure Storage/Leakage)** — khususnya pengiriman API key melalui URL query parameter (`?key=...`) serta potensi tertinggalnya token sesi pada kegagalan refresh atau kebocoran lewat backup/log. Kredensial yang bocor memungkinkan penyerang menyamar sebagai pengguna yang sah (*session hijacking*) atau menguras kuota API secara langsung, yang dampaknya jauh lebih kritis dibanding bug UI biasa.

### 2. Kontrol mana yang gagal atau belum ada, dan bagaimana Anda memprioritaskannya?
> Berdasarkan audit awal terhadap basis Minggu 14: (a) API key masih dikirim via query string URL; (b) `AndroidManifest.xml` belum mengunci `allowBackup="false"` dan `network_security_config`; (c) simulasi 401 dengan refresh kosong terlewat oleh interceptor refresh sehingga token lama belum dibersihkan; dan (d) `debugPrint` mentah belum diproteksi `kDebugMode`.
> **Prioritas perbaikan** diurutkan berdasarkan kombinasi **impact × likelihood**: pertama mengamankan kredensial API & siklus token (`SEC-001`, `SEC-003`), kedua mengunci konfigurasi platform & jaringan (`SEC-002`), ketiga menertibkan logging privasi (`SEC-004`), dan keempat hardening build `--obfuscate` (`SEC-005`).

### 3. Bagian mana dari hasil AI yang Anda tolak setelah verifikasi, dan apa alasannya?
> Rekomendasi untuk menambahkan `AndroidOptions(encryptedSharedPreferences: true)` pada `FlutterSecureStorage` **ditolak** setelah dilakukan verifikasi langsung pada kode sumber paket terpasang (`flutter_secure_storage 11.2.0` di `options/android_options.dart`). Parameter `encryptedSharedPreferences` telah dihapus pada versi modern paket tersebut dan digantikan oleh skema enkripsi AES-GCM + RSA OAEP default dengan opsi `resetOnError: true` dan `migrateWithBackup: false`. Selain itu, penemuan bug `onRequest` Dio yang melewatkan `onError` justru tertangkap oleh **negative unit test**, bukan dari analisis AI awal.

### 4. Risiko sisa apa yang Anda terima, dan dengan justifikasi apa?
> Pertama, **pengelolaan Gemini API Key di sisi klien (BYOK)** tanpa Backend-for-Frontend (`RSK-01`) diterima untuk konteks praktikum karena tidak tersedianya server produksi kampus, namun dicatat sebagai syarat wajib migrasi sebelum rilis publik. Kedua, **aktivasi opsional Certificate Pinning** saat runtime (`RSK-03`) diterima hingga sertifikat CA server produksi tersedia dan memiliki prosedur rotasi teruji agar tidak mengunci akses pengguna. Ketiga, **signing key debug** pada `build.gradle.kts` (`RSK-06`) diterima khusus untuk build CI praktikum demi mematuhi aturan larangan menaruh keystore produksi ke dalam repository Git.
