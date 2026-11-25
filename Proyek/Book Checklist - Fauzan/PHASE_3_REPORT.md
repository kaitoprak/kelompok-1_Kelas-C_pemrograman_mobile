# MyShelf — Laporan Fase 3

Release preparation, iOS readiness, production security & quality.

Tanggal: 25 November 2026. Branch: `Fauzan`. Belum ada commit, push, atau
deploy. Tidak ada data atau konfigurasi Firebase production yang disentuh.

## 1. Executive Summary

Semua work package Fase 3 sudah dikerjakan dan diuji di lokal: Android
release, iOS, hapus akun, security rules, Storage, notifikasi, real-time dan
pagination, refactor, serta CI.

- **Test Flutter:** 203 lulus (141 lama, 62 baru).
- **Test rules:** 81 lulus (70 lama, 11 baru), terdiri dari 69 Firestore dan
  12 Storage.
- **Pemeriksaan lain:** `flutter analyze` dan format bersih, build Android
  debug lulus, dan build Android release (unsigned, dengan R8) berhasil.
- **Validasi lokal:** pemeriksaan konfigurasi dan validasi workflow CI lulus.

Aplikasi **belum siap rilis**. Masih ada empat blocker:

1. Belum ada release Android yang ditandatangani, karena keystore belum
   dibuat oleh pemilik.
2. Build iOS belum pernah dijalankan, karena tidak ada macOS.
3. Rules dan index belum di-deploy.
4. Push notification, App Check, dan real-time belum diuji di perangkat
   fisik.

## 2. Repository Audit (sebelum perubahan)

| Temuan | Bukti |
|---|---|
| Baseline sesuai laporan Fase 2 | 141 test Flutter lulus, 70 test rules lulus, analyze bersih, config check PASS |
| `dart format .` gagal di Windows | `PathNotFoundException` pada path panjang di `build/`. Semua file Dart ada di `lib`, `test`, `integration_test`, dan `tool`, jadi cek per folder cakupannya sama |
| R8 sudah aktif untuk release | `FlutterPlugin.kt` menyetel `isMinifyEnabled = true` dan `isShrinkResources = true` |
| Permission Android | Semua berasal dari plugin yang dipakai (lihat README "Permission Android") |
| iOS belum lengkap | Tidak ada `NSCameraUsageDescription` (scan ISBN akan crash), entitlements, Background Modes, maupun Podfile |
| Konflik notifikasi | `DailyReminderService` dan `PushNotificationService` sama-sama memanggil `initialize()` pada plugin singleton yang sama, sehingga callback tap saling menimpa |
| Tidak ada handler background | `onBackgroundMessage` tidak dipakai, dan tap notifikasi lokal yang membuka aplikasi dari keadaan tertutup tidak ditangani |
| Preferensi bocor antar akun | `profile_name` dan `daily_reminder_time` bersifat global |
| Pengingat tidak dibersihkan | Pengingat tetap terjadwal setelah sign out dan hapus akun |
| Batasan desain | Fake lama di test meng-`implements FirestoreMediaRepository` tanpa `noSuchMethod`. Real-time dipasang di lapisan terpisah agar test lama tidak rusak |

Keputusan pemilik proyek yang diambil di awal fase:

- Entitlement push iOS ditambahkan sekarang.
- `public_media` tidak diwajibkan terverifikasi.
- Kode SQLite dipertahankan dan didokumentasikan.

## 3. Implemented Changes

### Priority 1: Android release
- Signing dibaca dari `android/key.properties`. Jika file itu tidak ada,
  Gradle memakai environment variable `MYSHELF_UPLOAD_*`.
- Pesan error hanya menyebut **nama** pengaturan yang kurang, tidak pernah
  nilainya.
- Flag verifikasi `-Pmyshelf.allowUnsignedRelease=true` menghasilkan APK
  release tanpa tanda tangan. APK ini tidak bisa diunggah dan tidak pernah
  memakai debug key.
- Permission dan R8 diaudit, dan proses backup keystore didokumentasikan.

### Priority 2: iOS
- `NSCameraUsageDescription` ditambahkan. Mode background hanya
  `remote-notification`.
- `Runner.entitlements` (`aps-environment`) dipakai oleh konfigurasi Debug,
  Release, dan Profile.
- Layar scan menangani izin kamera yang ditolak atau ditolak permanen
  (petunjuk ke Settings, tombol coba lagi, input manual) serta perangkat yang
  tidak mendukung scan. Izin hanya diminta saat layar scan dibuka.

### Priority 3: hardening hapus akun
- Pengingat dibatalkan, preferensi akun dihapus, dan cache gambar dikosongkan
  setelah akun terhapus (`LocalSessionCleaner`).
- Kebijakan file lokal dijelaskan di dialog: backup yang diekspor dan foto
  cover lama tidak dihapus.
- Bucket Storage yang belum disiapkan tidak lagi memblokir penghapusan akun.
  Error jaringan tetap menghentikan proses dan bisa diulang.

### Priority 4: security Firebase
- Fungsi `verified()` di `firestore.rules` mewajibkan email terverifikasi
  untuk membuat atau mengubah profil, membuat username, dan membuat follow.
- Unfollow, hapus akun, membaca data, dan seluruh rak pribadi tetap bisa
  dipakai akun yang belum terverifikasi. `public_media` tidak dibatasi.
- App Check diaudit: debug provider hanya di build debug, Play Integrity di
  Android release, dan App Attest dengan fallback DeviceCheck di iOS. Tidak
  ada token di kode, dan tidak ada enforcement.

### Priority 5: Storage
- Storage tetap mati secara default.
- Logika cover dipisah ke `edit_entry/cover_handling.dart`.
- Test ditambahkan untuk upload gagal, file invalid atau terlalu besar,
  penghapusan file milik orang lain, Storage dimatikan, penggantian cover
  yang gagal, dan penghapusan cover yang gagal.

### Priority 6: notifikasi
- `LocalNotifications` menjadi satu-satunya pemilik plugin, diinisialisasi
  sekali, dengan satu aliran tap dan penanganan tap yang membuka aplikasi.
- Tap pengingat membuka Home.
- `firebaseMessagingBackgroundHandler` menangani pesan data-only.
- Pengingat dijadwalkan ulang saat login tanpa dialog izin, dibatalkan saat
  sign out, dan tidak pernah terduplikasi.

### Priority 7: real-time dan pagination
- Rak pribadi kini memakai `snapshots(includeMetadataChanges)`, dengan banner
  status *Saving changes… / Offline / Could not sync*.
- Rak publik memakai pagination kursor (`startAfterDocument`, 30 per halaman,
  tombol **Load more**). Jika index belum ada, aplikasi kembali ke query lama.

### Priority 8: kualitas kode
- `edit_entry_screen.dart` turun dari 1.279 ke 1.112 baris. Logika form, cover,
  dan widget pembantu dipindah ke `lib/features/edit_entry/`. Perilakunya
  dijaga oleh 12 test validasi lama.
- Preferensi kini disimpan per UID, dengan migrasi nilai lama.
- Kode SQLite dibiarkan dan didokumentasikan sebagai kode lama.

### CI
- `tool/ci/validate_ci.dart` memvalidasi workflow tanpa akses jaringan.
- `check_config.sh` diperluas: release Android, iOS, dan password di file
  yang ter-commit.
- Format check kini mencakup `tool/`.

## 4. Modified Files

| File | Tujuan |
|---|---|
| `android/app/build.gradle.kts` | Signing lewat env var, flag unsigned untuk verifikasi |
| `ios/Runner/Info.plist`, `ios/Runner/Runner.entitlements` (baru), `ios/Runner.xcodeproj/project.pbxproj` | Izin kamera, mode background, entitlement push |
| `firestore.rules` | `verified()` untuk profil, username, dan follow |
| `lib/data/local_notifications.dart` (baru) | Pemilik tunggal plugin notifikasi |
| `lib/data/push_notification_service.dart`, `lib/data/daily_reminder_service.dart` | Memakai hub, handler background, jadwal ulang tanpa dialog izin |
| `lib/data/user_preferences.dart`, `lib/data/local_session_cleaner.dart` (baru) | Preferensi per UID, pembersihan lokal |
| `lib/data/media_shelf_watcher.dart` (baru), `lib/features/shell/sync_status_banner.dart` (baru), `lib/features/shell/app_shell.dart` | Real-time dan status sinkron |
| `lib/data/social_repository.dart`, `lib/providers/social_providers.dart`, `lib/features/social/user_profile_screen.dart` | Pagination |
| `lib/data/cover_storage.dart`, `lib/data/firestore_media_repository.dart` | Toleransi bucket yang tidak ada, parser dipakai bersama |
| `lib/features/edit_entry_screen.dart`, `lib/features/edit_entry/*` (baru) | Refactor |
| `lib/features/barcode_scanner_screen.dart` | Penanganan izin kamera |
| `lib/features/account/account_widgets.dart`, `lib/features/profile_screen.dart`, `lib/features/push_route_listener.dart`, `lib/main.dart`, `lib/providers/app_providers.dart` | Wiring |
| `integration_test/support/fake_social_repository.dart` | Tambahan method `publicShelfPage` yang diwajibkan interface (perilaku lama tidak berubah) |
| `firestore-tests/rules.test.js` | 11 test verifikasi. Fixture `db(uid)` kini default terverifikasi (lihat §9) |
| 7 file test Dart baru | 62 test |
| `tool/ci/check_config.sh`, `tool/ci/validate_ci.dart` (baru), `.github/workflows/myshelf-ci.yml`, `pubspec.yaml/.lock` (`yaml` sebagai dev dependency, versi yang sudah terkunci) | CI |
| `README.md`, `PHASE_3_REPORT.md` | Dokumentasi |

`ERD.md` tidak berubah karena struktur data Firestore tidak berubah.

## 5. Security Improvements

- **Rules kini menegakkan verifikasi email** untuk identitas publik. Ada
  4 test negatif yang terbukti gagal terhadap rules Fase 2, jadi test-test ini
  benar-benar menguji celahnya.
- **Tidak ada kebocoran antar akun di perangkat yang sama**: preferensi
  dipisah per UID, dan pengingat dibatalkan saat sign out.
- **Route dari payload notifikasi selalu divalidasi**, termasuk dari
  notifikasi lokal dan pesan background. URL eksternal ditolak.
- **CI memeriksa secret**: file keystore atau key, private key, password
  signing literal, debug token App Check, permission token, dan perintah
  deploy.
- **Release tidak pernah memakai debug key**, dan R8 tetap aktif.

Risiko yang tersisa:
- `public_media` hanya dibatasi di UI (keputusan produk).
- App Check belum di-enforce.
- Password policy server-side belum diatur.
- Token FCM yang sudah tidak aktif belum dibersihkan dari server.

## 6. Android Readiness

| Pemeriksaan | Hasil |
|---|---|
| Build debug | **PASS** (`√ Built build\app\outputs\flutter-apk\app-debug.apk`) |
| Release tanpa signing | **Gagal dengan jelas** (sesuai harapan), dengan pesan *neither android/key.properties nor the MYSHELF_UPLOAD_\* environment variables are set* |
| Release dengan env var tidak lengkap | **Gagal dengan jelas** (sesuai harapan), dengan pesan *... is incomplete (missing: storeFile, storePassword, keyPassword)* |
| Release unsigned + R8 | **PASS**. `minifyReleaseWithR8` berjalan pada build 21:41 (5m18s). Build ulang dengan kode final (22:06) memakai ulang output R8 yang up-to-date karena kode Java/Kotlin plugin tidak berubah. `keytool`: *Not a signed jar file*. Salinan menyesatkan di `flutter-apk/app-release.apk` sudah dihapus |
| Release ditandatangani | **BLOCKED**. Keystore belum ada, dan pembuatan keystore uji sudah ditolak di Fase 1 |
| `applicationId` | `com.myshelf.my_shelf`, belum ada keputusan final |

Catatan: `./gradlew assembleRelease` yang dijalankan langsung setelah build
debug sempat gagal, karena `GeneratedPluginRegistrant.java` masih memuat
plugin dev `integration_test`. Ini bukan bug proyek. README kini memakai
`flutter build apk --release -P...`.

## 7. iOS Readiness

**Belum terverifikasi: tidak ada macOS/Xcode.** Tidak ada build iOS yang
dijalankan. Yang sudah dilakukan hanya perubahan konfigurasi, dengan
pemeriksaan berikut:

- Kedua file plist ter-parse dengan valid (`plistlib`).
- `check_config.sh` memastikan `NSCameraUsageDescription` ada, mode
  background hanya `remote-notification`, dan entitlement dipakai di
  3 konfigurasi.
- Podfile belum ada; Flutter akan membuatnya pada build iOS pertama.

Langkah manual ada di README bagian "Setup iOS" (butuh Apple Developer
Program berbayar).

## 8. Firebase Configuration Requirements (manual, oleh pemilik)

1. **Deploy** `firestore.rules` dan `firestore.indexes.json`. Rilis aplikasi
   versi ini lebih dulu (lihat §12).
2. **Password policy** di Console: mulai dengan mode Notify.
3. **App Check**: daftarkan aplikasi (SHA-256 dari Play Console, Team ID
   Apple), daftarkan debug token developer, pantau metrik, lalu enforce per
   layanan setelah disetujui.
4. **APNs key** untuk FCM iOS.
5. **Storage** (opsional): paket Blaze, aktifkan Storage, deploy
   `storage.rules`, lalu build dengan `USE_FIREBASE_STORAGE=true`.

## 9. Test Results

| Test | Hasil | Bukti |
|---|---|---|
| `flutter pub get --enforce-lockfile` | PASS | `Got dependencies!` |
| Format (`lib test integration_test tool`) | PASS | `Formatted 82 files (0 changed)` |
| `dart format .` | NOT RUN (lingkungan) | Gagal di Windows karena path panjang `build/` (lihat §2) |
| `flutter analyze` | PASS | `No issues found!` |
| `flutter test` | PASS 203 / FAIL 0 | `+203: All tests passed!` |
| Firestore + Storage rules (emulator) | PASS 81 / FAIL 0 | `ℹ tests 81 ℹ pass 81 ℹ fail 0` |
| Config check | PASS | `Configuration checks: PASS` |
| Validasi workflow CI | PASS | `CI configuration: PASS` |
| Build Android debug | PASS | Lihat §6 |
| Build Android release (unsigned, R8) | PASS | Lihat §6 |
| Build Android release (ditandatangani) | BLOCKED | Belum ada keystore |
| Build iOS | NOT RUN | Tidak ada macOS |
| GitHub Actions | NOT RUN | Belum di-push |
| Perangkat fisik (push, App Check, kamera, real-time) | NOT RUN | — |

Perubahan pada test lama, dicatat secara transparan:

- Fixture `db(uid)` di `rules.test.js` kini membuat pengguna **terverifikasi**
  secara default (`email_verified: true`). Ini diperlukan karena syarat
  verifikasi yang baru. Isi test lama tidak diubah, dan pengguna yang belum
  terverifikasi kini diuji lewat `unverifiedDb`.
- `FakeSocialRepository` mendapat method `publicShelfPage` (wajib dari
  interface).
- Tidak ada test yang dihapus atau dilemahkan.

## 10. Known Issues

- iOS belum pernah di-build atau diuji. Push dan pesan background belum diuji
  di perangkat.
- Status *pending/offline* real-time hanya diuji lewat pemetaan unit;
  `fake_cloud_firestore` tidak mensimulasikan metadata cache atau penulisan
  yang tertunda.
- Pagination: entri yang dibagikan ulang setelah halaman pertama dimuat baru
  terlihat setelah refresh. Feed Home tidak dipaginasi (5 entri).
- `edit_entry_screen.dart` masih 1.112 baris. Logika pencarian katalog masih
  di dalam screen.
- Kode SQLite yang tidak dipakai masih ada (menunggu persetujuan).
- Identifier aplikasi belum diputuskan.
- `GeneratedPluginRegistrant` membuat `./gradlew assembleRelease` langsung
  gagal setelah build debug (gunakan `flutter build`).
- Belum ada pembersihan token FCM yang tidak aktif di server, dan belum ada
  pengirim notifikasi otomatis.

## 11. Remaining Manual Tasks

1. Membuat dan mem-backup upload keystore, lalu menjalankan
   `flutter build appbundle --release`.
2. Memutuskan `applicationId` dan bundle ID final.
3. Mengerjakan setup iOS di macOS: Team, App ID dengan push, APNs key,
   `flutter build ios`.
4. Push ke GitHub dan memeriksa tab Actions.
5. Uji di perangkat fisik: push di tiga keadaan aplikasi, tap notifikasi,
   pengingat, izin kamera ditolak, mode offline, dan hapus akun.
6. Deploy rules dan index (setelah aplikasi baru dirilis).
7. Mengatur App Check, password policy, dan (opsional) Storage di Console.

## 12. Deployment Risks

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Rules `verified()` di-deploy sebelum aplikasi baru tersebar | Pengguna versi lama yang belum verifikasi mendapat *permission-denied* saat membuat profil atau follow | Rilis aplikasi baru lebih dulu, baru deploy rules |
| Skema media (Fase 2) | Klien yang menulis field lain akan ditolak | Semua versi menulis 23 field yang sama (dijaga test kontrak) |
| Index belum aktif | Rak publik dan feed tidak berurutan | Fallback otomatis ke query lama |
| App Check di-enforce terlalu cepat | Versi lama atau perangkat tanpa Play Integrity terkunci | Enforce hanya setelah metrik hampir 100% *verified* |
| Entitlement push iOS | Build iOS gagal di akun Apple gratis | Wajib Apple Developer Program |
| Storage diaktifkan tanpa Blaze | Upload cover gagal (penyimpanan dibatalkan dengan pesan jelas) | Flag tetap mati sampai Storage siap |

## 13. Rollback Procedures

- **Rules**: Firebase Console → Firestore → Rules → riwayat versi →
  pulihkan versi sebelumnya. Bisa juga dengan `git checkout <commit>
  -- firestore.rules` lalu deploy, setelah disetujui.
- **Index**: menghapus index tidak merusak apa pun karena aplikasi kembali ke
  query lama.
- **App Check**: matikan enforcement di Console; berlaku seketika.
- **Storage**: build tanpa `USE_FIREBASE_STORAGE`, dan jangan menghapus
  bucket selama masih ada URL yang dipakai (README "Cover di Firebase
  Storage").
- **Aplikasi Android**: hentikan staged rollout di Play Console. Rilis ulang
  butuh `versionCode` yang lebih tinggi.
- **Kode**: semua perubahan masih belum di-commit, sehingga mudah ditinjau
  dan dibatalkan per file.

## 14. Final Deployment Readiness

**NOT READY.** Masih ada blocker release dan verifikasi:

- Belum ada AAB yang ditandatangani.
- iOS belum pernah di-build.
- Push, App Check, dan real-time belum diuji di perangkat.
- CI belum pernah berjalan di GitHub.
- Rules dan index belum di-deploy.

Kode, rules, dan test di repository sudah dalam kondisi siap ditinjau.
