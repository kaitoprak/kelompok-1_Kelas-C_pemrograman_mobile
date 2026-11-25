# MyShelf

MyShelf adalah aplikasi Flutter untuk mencatat buku, film, dan series yang
dibaca dan ditonton dalam satu rak: lengkap dengan status, progres halaman atau
episode, rating, catatan, dan data otomatis dari katalog online. Akun memakai
Firebase Authentication, dan rak setiap pengguna disimpan di Cloud Firestore.

> **Status: NOT READY FOR PRODUCTION.** Proyek kuliah yang stabil untuk
> demonstrasi. Ringkasan akhir ada di
> [`FINAL_PROJECT_REPORT.md`](FINAL_PROJECT_REPORT.md), panduan presentasi di
> [`DEMO_GUIDE.md`](DEMO_GUIDE.md), dan riwayat fase di
> [`PHASE_3_REPORT.md`](PHASE_3_REPORT.md).

## Fitur

- **Dashboard Home**: jumlah koleksi, item yang sedang berjalan, serta yang
  baru ditambahkan dan baru selesai.
- **Rak buku, film, dan series**: tambah, ubah, hapus, beri rating bintang,
  catat progres halaman/episode, serta tanggal mulai dan selesai.
- **Isi otomatis dari katalog online**: saran judul dan metadata dari Open
  Library (buku), TMDB dengan cadangan Wikipedia (film), dan TVmaze (series).
- **Scan ISBN**: isi data buku dengan memindai barcode memakai kamera.
- **Pencarian**: cari di rak sendiri (filter jenis, status, genre, urutkan
  menurut rating), di katalog online, atau cari pengguna lain.
- **Tahan offline**: pencarian katalog punya batas waktu, pesan error yang ramah,
  dan tombol coba lagi; penyimpanan bersifat *optimistic* (langsung tampil,
  dibatalkan otomatis bila Firestore menolak).
- **Validasi form yang ketat**: angka tidak boleh negatif, progres tidak boleh
  melebihi total, tahun rilis dan tanggal harus masuk akal, URL gambar harus
  http/https.
- **Fitur sosial tanpa Cloud Functions**: username unik, cari orang di
  Search → People, follow/unfollow, lihat rak publik orang lain, salin entri ke
  rak sendiri, dan feed "From people you follow" di Home. Hanya entri yang
  ditandai **Public** yang terlihat; catatan, rating, dan progres tetap privat.
- **Push notification** (Firebase Cloud Messaging): pengumuman dari Firebase
  Console ke semua pengguna, dan notifikasi yang bisa membuka layar tertentu
  saat diketuk. Lihat [Push notification](#push-notification).
- **Keamanan akun**: verifikasi email (fitur sosial terbuka setelah
  terverifikasi), kebijakan password untuk akun baru, App Check, dan hapus
  akun beserta seluruh datanya. Lihat [Keamanan akun](#keamanan-akun) dan
  [Hapus akun](#hapus-akun).
- **Lainnya**: pengingat harian, backup rak ke file JSON, berbagi ringkasan rak,
  serta tema gelap, terang, atau mengikuti sistem.

## Prasyarat

- Flutter 3.47.2 (versi yang dipakai CI; Dart SDK ^3.13)
- Perangkat Android (fisik atau emulator) dengan USB debugging aktif
- Project Firebase dengan **Email/Password sign-in** dan **Cloud Firestore**
  aktif
- Opsional: API key [TMDB](https://www.themoviedb.org/settings/api) untuk
  pencarian film yang lengkap
- Untuk deploy dan menguji rules: Node.js, Java 21+, dan Firebase CLI

## Menjalankan aplikasi

### 1. Ambil dependency

```sh
flutter pub get
```

### 2. Konfigurasi Firebase

Android sudah dikonfigurasi lewat `android/app/google-services.json` (project
`book-checklist-c4a96`). Kalau memakai project Firebase lain, ganti file itu
dengan konfigurasi aplikasi Android dari project Anda.

Untuk iOS dan web, berikan `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`,
`FIREBASE_MESSAGING_SENDER_ID`, dan app ID platformnya (`FIREBASE_IOS_APP_ID`
atau `FIREBASE_WEB_APP_ID`) sebagai `--dart-define`. Web juga bisa memakai
`FIREBASE_AUTH_DOMAIN`. Nilai-nilai ini adalah konfigurasi klien yang memang
publik; jangan pernah memasukkan kredensial *service account* ke aplikasi.

### 3. API key TMDB (opsional)

Salin `env.example.json` menjadi `env.json`, lalu isi key Anda:

```json
{ "TMDB_API_KEY": "<api-key-tmdb-anda>" }
```

`env.json` sudah masuk `.gitignore`, jadi key tidak ikut ter-commit. Tanpa key,
pencarian film tetap jalan dengan cadangan Wikipedia yang hasilnya lebih
terbatas. TMDB gratis untuk penggunaan non-komersial dengan atribusi; logo dan
keterangannya tampil di bagian About pada layar Profile.

### 4. Jalankan

Sambungkan HP Android, pastikan `adb devices` menampilkan status `device`, lalu:

```sh
flutter devices                                   # salin device-id
flutter run -d <device-id> --dart-define-from-file=env.json
```

Di VS Code cukup pilih perangkat di status bar lalu tekan **F5**: konfigurasi
`MyShelf` di `.vscode/launch.json` otomatis memuat `env.json` (ada juga
`MyShelf (release)`).

| Kebutuhan | Perintah |
|---|---|
| Versi debug (hot reload) | `flutter run -d <device-id> --dart-define-from-file=env.json` |
| Build APK debug untuk dicoba | `flutter build apk --debug --dart-define-from-file=env.json` |
| Versi atau build release | Butuh upload keystore; lihat [Build release Android](#build-release-android) |

Build debug tidak butuh konfigurasi signing apa pun. Semua build **release**
(`flutter run --release`, `flutter build apk --release`, `flutter build
appbundle`) wajib memakai upload keystore dan akan **gagal** dengan pesan
`Release signing is not configured` bila `android/key.properties` belum ada.
Release tidak lagi ditandatangani dengan debug key.

## Build release Android

### 1. Buat upload keystore (sekali saja, oleh pemilik proyek)

Jalankan di luar folder repo, misalnya di folder pribadi. `keytool` ikut
terpasang bersama JDK (Android Studio menyertakannya di
`<Android Studio>/jbr/bin`).

```sh
keytool -genkeypair -v \
  -keystore ~/keys/myshelf-upload.jks \
  -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

`keytool` akan menanyakan password keystore, password key, dan data pemilik
sertifikat. Simpan file `.jks` dan kedua password di tempat aman (misalnya
password manager) dan **buat cadangannya**. Kalau keystore hilang, Anda harus
meminta reset upload key lewat Google Play Console.

Jangan pernah meng-commit keystore atau password-nya. `key.properties`,
`*.jks`, dan `*.keystore` sudah masuk `.gitignore` (root dan `android/`).

### 2. Buat `android/key.properties`

```properties
storeFile=C:/Users/<nama>/keys/myshelf-upload.jks
storePassword=<password keystore>
keyAlias=upload
keyPassword=<password key>
```

- `storeFile` boleh path absolut atau path relatif terhadap folder `android/`.
  Di Windows, pakai `/` atau `\\` sebagai pemisah folder.
- Keempat nilai wajib ada. Jika ada yang kosong atau file keystore tidak
  ditemukan, build release berhenti dan menyebutkan **nama** pengaturan yang
  kurang (nilainya tidak pernah dicetak ke log).

Cek bahwa file itu tidak ikut ter-commit:

```sh
git check-ignore -v android/key.properties   # harus menampilkan aturan .gitignore
```

### 3. Build

```sh
# Android App Bundle untuk Google Play
flutter build appbundle --release --dart-define-from-file=env.json

# APK untuk dibagikan langsung
flutter build apk --release --dart-define-from-file=env.json
```

Hasilnya ada di `build/app/outputs/bundle/release/app-release.aab` dan
`build/app/outputs/flutter-apk/app-release.apk`. Naikkan `version` di
`pubspec.yaml` (misalnya `1.0.1+2`) setiap kali mengunggah ke Play Console;
angka setelah `+` adalah `versionCode` dan harus selalu naik.

Untuk memastikan APK ditandatangani dengan upload key (bukan debug key):

```sh
keytool -printcert -jarfile build/app/outputs/flutter-apk/app-release.apk
```

Sertifikat yang tampil harus sama dengan data yang Anda isi saat membuat
keystore, bukan `CN=Android Debug`.

Saat pertama kali mengunggah ke Play Console, aktifkan **Play App Signing**:
Google menyimpan app signing key, sedangkan keystore di atas hanya menjadi
upload key.

### 4. Alternatif: environment variables (CI atau mesin build)

Jika `android/key.properties` **tidak ada**, Gradle membaca:

| Variabel | Isi |
|---|---|
| `MYSHELF_UPLOAD_STORE_FILE` | Path keystore (absolut, atau relatif terhadap `android/`) |
| `MYSHELF_UPLOAD_STORE_PASSWORD` | Password keystore |
| `MYSHELF_UPLOAD_KEY_ALIAS` | Alias key, misalnya `upload` |
| `MYSHELF_UPLOAD_KEY_PASSWORD` | Password key |

Di GitHub Actions, isi variabel ini dari *repository secrets* dan tulis
keystore dari secret base64 ke file sementara. Langkah itu **sengaja tidak
ada** di workflow saat ini: CI tidak membangun release. Jika salah satu nilai
kosong, build berhenti dan hanya menyebut nama variabel yang kurang.

### 5. Verifikasi release tanpa keystore (R8)

Untuk memastikan build release (dengan R8: minify + shrink resources, yang
otomatis aktif dari Flutter) bisa dikompilasi di mesin tanpa upload key:

```sh
flutter build apk --release -Pmyshelf.allowUnsignedRelease=true
```

Pakai `flutter build`, bukan `./gradlew assembleRelease` langsung: Gradle
saja tidak meregenerasi `GeneratedPluginRegistrant.java`, sehingga setelah
build debug ia masih memuat plugin dev (`integration_test`) dan kompilasi
release gagal.

Hasilnya **tidak ditandatangani** (`keytool -printcert -jarfile ...` menjawab
*Not a signed jar file*), tidak bisa dipasang, dan tidak bisa diunggah.
**Perhatian:** Flutter tetap menyalinnya sebagai
`build/app/outputs/flutter-apk/app-release.apk`; hapus salinan itu setelah
verifikasi agar tidak tertukar dengan release asli. Flag ini tidak pernah
memakai debug key. Jangan menaruhnya di `gradle.properties`; CI memeriksa
hal itu.

### 6. Backup keystore

- Simpan minimal dua salinan `.jks` di tempat terpisah (misalnya password
  manager dan penyimpanan offline terenkripsi) beserta kedua password-nya.
- Jika Play App Signing aktif dan upload key hilang, minta *upload key reset*
  di Play Console (Setup → App signing). Tanpa Play App Signing, keystore
  yang hilang berarti aplikasi tidak bisa diperbarui lagi.
- Catat SHA-256 sertifikat upload key (`keytool -list -v -keystore ...`);
  nilai ini juga dibutuhkan untuk App Check (Play Integrity).

### Permission Android

Semua permission di manifest hasil merge berasal dari fitur yang dipakai:

| Permission | Sumber |
|---|---|
| `INTERNET`, `ACCESS_NETWORK_STATE` | Firebase, katalog online |
| `CAMERA` | `mobile_scanner` (scan ISBN; diminta saat layar scan dibuka) |
| `POST_NOTIFICATIONS` | Push dan pengingat harian (Android 13+) |
| `RECEIVE_BOOT_COMPLETED` | Menjadwalkan ulang pengingat setelah HP restart |
| `VIBRATE` | `flutter_local_notifications` |
| `WAKE_LOCK`, `c2dm.permission.RECEIVE`, `READ_GSERVICES` | Firebase Cloud Messaging / Google Play services |

Tidak ada permission lokasi, kontak, penyimpanan, atau alarm tepat
(`SCHEDULE_EXACT_ALARM`); pengingat memakai jadwal *inexact*.

## Setup iOS

Belum pernah di-build dari repository ini (butuh macOS dan Xcode); langkah di
bawah belum terverifikasi secara nyata.

Sudah disiapkan di repository:

- `NSCameraUsageDescription` dan `NSPhotoLibraryUsageDescription` di
  `ios/Runner/Info.plist`. Izin kamera diminta saat layar scan dibuka. Jika
  ditolak, layar scan menjelaskan cara mengaktifkannya di Settings dan
  menawarkan input manual.
- `UIBackgroundModes` hanya berisi `remote-notification` (untuk pesan FCM
  data-only). Tidak ada background fetch atau processing.
- `ios/Runner/Runner.entitlements` dengan `aps-environment`, dipakai oleh
  konfigurasi Debug, Release, dan Profile (`CODE_SIGN_ENTITLEMENTS`). Nilainya
  `development`; Xcode memakai `production` dari provisioning profile
  distribusi saat archive ke App Store/TestFlight.
- Bundle ID `com.myshelf.myShelf` (lihat [Identitas aplikasi](#identitas-aplikasi)).

Langkah manual (pemilik proyek, butuh **Apple Developer Program berbayar**;
akun gratis tidak bisa signing dengan entitlement push):

1. Apple Developer → Identifiers: buat App ID untuk bundle ID final, aktifkan
   **Push Notifications** (dan **App Attest** untuk App Check).
2. Keys: buat APNs Auth Key (.p8), lalu unggah di Firebase Console → Project
   settings → Cloud Messaging → Apple app configuration (beserta Key ID dan
   Team ID).
3. Daftarkan aplikasi iOS di Firebase; isi `FIREBASE_IOS_APP_ID` (dan nilai
   lain di [Konfigurasi Firebase](#2-konfigurasi-firebase)) sebagai
   `--dart-define`.
4. Di Xcode (`ios/Runner.xcworkspace`): pilih Team pada Signing &
   Capabilities. Capability *Push Notifications* dan *Background Modes →
   Remote notifications* akan terbaca dari file di atas.
5. Jalankan `flutter build ios --release`. Podfile/Swift Package dibuat
   otomatis oleh Flutter pada build iOS pertama; periksa bahwa
   `IPHONEOS_DEPLOYMENT_TARGET` (15.0) memenuhi minimum Firebase SDK.
6. Uji di iPhone fisik: scan ISBN (izin diberikan dan ditolak), notifikasi
   foreground/background/terminated, serta tap notifikasi yang membuka layar.

## Identitas aplikasi

| Platform | Identifier | Lokasi |
|---|---|---|
| Android | `com.myshelf.my_shelf` | `applicationId` dan `namespace` di `android/app/build.gradle.kts`, package `MainActivity.kt`, `package_name` di `android/app/google-services.json` |
| iOS | `com.myshelf.myShelf` | `PRODUCT_BUNDLE_IDENTIFIER` di `ios/Runner.xcodeproj/project.pbxproj` (target Runner; `RunnerTests` memakai akhiran `.RunnerTests`) |

Perbedaan penulisan ini bawaan `flutter create`: bundle identifier iOS tidak
boleh memakai `_`, sehingga `my_shelf` menjadi `myShelf`. Kedua identifier
**belum diubah** dan sengaja dibiarkan sampai pemilik proyek menetapkan
identifier final, karena:

- Identifier Android sudah terdaftar di project Firebase `book-checklist-c4a96`
  (`google-services.json`). Jika diubah, daftarkan aplikasi Android baru di
  Firebase Console dengan package name baru, unduh `google-services.json`
  yang baru, lalu ganti `applicationId`, `namespace`, dan folder/package
  `MainActivity.kt`.
- Identifier iOS dipakai saat mendaftarkan aplikasi iOS di Firebase (nilai
  `FIREBASE_IOS_APP_ID`) dan di Apple Developer (App ID, APNs).
- Setelah aplikasi terbit di Google Play atau App Store, identifier **tidak
  bisa diganti lagi**. Gunakan domain yang benar-benar dimiliki tim (reverse
  domain), misalnya `id.ac.<kampus>.myshelf`.

## Pemeriksaan sebelum rilis

- [ ] `android/key.properties` dan upload keystore tersedia di mesin build
- [ ] `version` di `pubspec.yaml` sudah dinaikkan
- [ ] `firestore.rules` terbaru sudah di-deploy (lihat [Deploy rules](#deploy-rules))
- [ ] `flutter analyze`, `flutter test`, dan test rules semuanya lulus (CI hijau)
- [ ] `firestore.rules`, `firestore.indexes.json` (dan `storage.rules` bila Storage aktif) sudah di-deploy

## Firestore

### Struktur data

| Koleksi | Isi | Bisa dibaca oleh |
|---|---|---|
| `users/{uid}/media/{entryId}` | Rak pribadi lengkap | Hanya pemilik |
| `users/{uid}/devices/{token}` | Token FCM perangkat untuk push notification | Hanya pemilik |
| `public_media/{uid}_{entryId}` | Salinan entri Public, tanpa rating, catatan, progres, dan tanggal | Semua pengguna yang login |
| `profiles/{uid}` | Username dan nama tampilan | Semua pengguna yang login |
| `usernames/{username}` | Penanda username sudah dipakai (menjamin unik) | Semua pengguna yang login |
| `follows/{followerId}_{followeeId}` | Relasi follow | Semua pengguna yang login |

Diagram relasi lengkap ada di [`ERD.md`](ERD.md).

### Aturan `public_media`

Salinan publik ditulis oleh `FirestoreMediaRepository.save()`
(`lib/data/firestore_media_repository.dart`). Rules hanya menerima tulisan
(create maupun update) yang memenuhi semua syarat berikut:

- ID dokumen berformat `{uid-pengguna-login}_{entryId}`, dengan `entryId`
  berupa 1–128 karakter alfanumerik (ID otomatis Firestore). Pengguna tidak
  bisa membuat dokumen di "ruang ID" milik orang lain, sehingga tidak bisa
  menyerobot ID lalu memblokir penyimpanan pemiliknya.
- `owner_id` sama dengan UID pengguna yang login. Update hanya boleh oleh
  pemilik dokumen yang sudah ada, dan pemilik tidak bisa dipindahkan.
- Field-nya persis 12 dan semuanya wajib ada: `owner_id`, `type`, `title`,
  `creator`, `image_url`, `genre`, `release_year`, `duration_minutes`,
  `synopsis`, `total_seasons`, `total_episodes`, `shared_at`. Field privat
  (rating, catatan, progres) ditolak.
- Tipe data: `type` salah satu dari `book`/`movie`/`series`; `title` string
  1–250 karakter; `creator`, `image_url`, `genre` string; `synopsis` string
  maksimal 5000 karakter; `release_year` integer atau `null`;
  `duration_minutes`, `total_seasons`, `total_episodes` integer ≥ 0.
- `shared_at` harus sama dengan `request.time`, artinya hanya
  `FieldValue.serverTimestamp()` yang diterima. Waktu masa depan atau masa
  lalu yang dikirim dari klien ditolak.

Aturan baca (semua pengguna yang login) dan hapus (hanya pemilik; menghapus
dokumen yang tidak ada diizinkan) tidak berubah.

### Aturan `users/{uid}/media` (rak pribadi)

Dokumen harus persis berisi 23 field dari `MediaEntry.toMap()`
(`lib/domain/media_entry.dart`, tanpa `id` karena `id` adalah ID dokumen).
Rules menolak field yang tidak dikenal atau yang hilang, serta memeriksa:

| Field | Aturan |
|---|---|
| `type` | `book`, `movie`, atau `series`; tidak bisa diubah setelah dibuat |
| `title` | string 1–500 karakter |
| `creator` | string ≤ 500 · `genre` string ≤ 1000 · `image_url` string ≤ 4096 |
| `synopsis`, `notes` | string ≤ 20000 |
| `image_path` | string atau `null` (path lokal, `data:` URI, atau URL Firebase Storage) |
| `release_year` | integer atau `null` |
| `total_pages`, `pages_read`, `duration_minutes`, `total_seasons`, `total_episodes`, `current_season`, `current_episode` | integer ≥ 0 |
| `status` | salah satu dari 8 status di `MediaStatus` |
| `rating` | angka 0–5 atau `null` |
| `visibility` | `private` atau `public` |
| `started_at`, `completed_at` | integer (epoch milidetik) atau `null` |
| `created_at` | integer; tidak bisa diubah setelah dibuat |
| `updated_at` | integer |

Pemilik dokumen ditentukan oleh `{uid}` di path, sehingga entri tidak bisa
dipindahkan ke akun lain. Dokumen lama yang belum punya `created_at` atau
`type` yang valid tetap bisa diedit dan akan mendapat nilai baru.

Dokumen induk `users/{uid}` tidak pernah ditulis aplikasi. Rules hanya
mengizinkan pemiliknya membaca atau menghapusnya (dipakai saat hapus akun).

### Rak yang memuat data rusak

`FirestoreMediaRepository.getAll()` membaca dokumen satu per satu. Dokumen
yang tidak bisa dibaca dilewati, tidak diubah, dan tidak dihapus, sehingga
entri lain tetap tampil. Error jaringan atau izin tetap ditampilkan sebagai
error.

Cara menemukan dan memperbaiki dokumen yang dilewati:

1. Jalankan aplikasi dalam mode debug (`flutter run`) lalu buka rak. Untuk
   setiap dokumen yang dilewati, log menampilkan ID dokumen dan nama field
   yang bermasalah (isi datanya tidak pernah dicetak), misalnya:
   `MyShelf: skipped media document 8fK2...: field 'status' has an unknown value`.
2. Buka Firebase Console → Firestore → `users/<uid>/media/<ID dokumen>`.
3. Perbaiki field yang disebut di log sesuai tabel di atas, misalnya isi
   `status` dengan nilai yang valid, atau ubah angka yang tersimpan sebagai
   teks menjadi number.
4. Muat ulang rak di aplikasi; entri akan tampil kembali.

Dokumen yang dibuat manual di Console dengan tipe Timestamp untuk field
tanggal tetap terbaca.

### Hapus akun

Profile → **Delete account**. Pengguna membaca penjelasan apa saja yang
dihapus, lalu memasukkan password. Password ini sekaligus memenuhi syarat
Firebase *recent login*. Proses berjalan di aplikasi dengan izin pengguna
itu sendiri (tanpa akses admin) di `lib/data/account_deletion_service.dart`,
dengan urutan:

1. Re-autentikasi dengan password. Jika password salah, tidak ada data yang
   dihapus.
2. Push notification dihentikan (token perangkat dihapus).
3. Profil dan klaim username dihapus bersamaan, termasuk klaim username lama
   yang tertinggal. Setelah profil hilang, orang lain tidak bisa mulai
   mengikuti akun ini.
4. Follow, baik yang dibuat pengguna maupun yang menunjuk ke pengguna.
5. Salinan publik di `public_media`.
6. Seluruh rak `users/{uid}/media` dan token `users/{uid}/devices`.
   Subcollection dihapus satu per satu per batch, karena menghapus dokumen
   induk tidak menghapus subcollection-nya.
7. Cover di Firebase Storage (hanya jika fitur Storage aktif).
8. Dokumen induk `users/{uid}`, lalu akun Firebase Authentication paling
   akhir.

Semua pembacaan diambil dari server, bukan cache offline, dan setiap langkah
aman diulang. Jika proses berhenti di tengah, misalnya karena koneksi putus,
akun Auth masih ada dan pengguna tetap login. Dialog menjelaskan apa yang
terjadi dan menawarkan **Try again**, yang melanjutkan dari awal tanpa
merusak apa pun.

Perubahan rules yang mendukung fitur ini:

- `profiles/{uid}`: pemilik boleh menghapus profilnya, tetapi hanya bersama
  pelepasan klaim username-nya, agar tidak ada nama yang tertahan.
- `usernames/{name}`: pemilik boleh melepas klaimnya bila profilnya sudah
  dihapus. Menghapus nama yang sudah tidak ada diizinkan (no-op).
- `follows`: followee boleh menghapus follow yang menunjuk dirinya **hanya
  setelah profilnya dihapus**, yaitu saat hapus akun. Di luar itu aturan lama
  tetap berlaku: hanya follower yang bisa unfollow.

Setelah akun terhapus, `LocalSessionCleaner` membersihkan perangkat:

- Pengingat harian dibatalkan (juga saat sign out, agar tidak muncul untuk
  akun berikutnya; dijadwalkan ulang saat akun itu login lagi).
- Preferensi akun itu di perangkat (`profile_name.<uid>`,
  `daily_reminder_time.<uid>`) dihapus.
- Cache gambar cover/poster dari rak yang dihapus dikeluarkan dari cache.

Yang **tidak** dihapus, dan dijelaskan di dialog konfirmasi: backup yang
pernah diekspor atau dibagikan (berada di luar aplikasi), dan foto cover
yang disimpan versi lama di perangkat (tidak terikat ke akun, bisa milik akun
lain di perangkat yang sama). Kegagalan pembersihan lokal tidak membatalkan
penghapusan akun yang sudah selesai.

Jika fitur Storage aktif tetapi bucket belum disiapkan
(`bucket-not-found`/`project-not-found`), langkah cover dianggap kosong agar
penghapusan akun tidak terblokir selamanya. Error jaringan atau izin tetap
menghentikan proses dan bisa diulang.

### Preferensi per akun

`SharedPreferences` yang bersifat pribadi disimpan per UID
(`lib/data/user_preferences.dart`): `profile_name.<uid>` dan
`daily_reminder_time.<uid>`. Nilai lama tanpa UID dimigrasi sekali: waktu
pengingat diadopsi oleh akun pertama yang login, nama profil hanya dihapus
(bisa milik orang lain). Tema (gelap/terang) tetap berlaku untuk seluruh
perangkat.

## Keamanan akun

### Verifikasi email

- Setelah registrasi, aplikasi mengirim email verifikasi.
- Selama email belum terverifikasi, Profile menampilkan kartu **Verify your
  email** dengan tombol **Resend email** (cooldown 60 detik, ditambah batas
  `too-many-requests` dari Firebase) dan **I've verified**.
- Status dicek ulang otomatis setiap kali aplikasi kembali ke foreground.
- Akun yang belum terverifikasi tetap bisa memakai seluruh rak pribadinya.
  Yang dibatasi hanya fitur sosial: membuat atau mengubah profil publik,
  follow (unfollow tetap bisa), dan menjadikan entri **Public**. Entri yang
  sudah Public sebelumnya tetap boleh disimpan sebagai Public.
- Rules juga menegakkannya (fungsi `verified()` di `firestore.rules`, dari
  klaim `email_verified` di ID token):

  | Operasi | Belum terverifikasi |
  |---|---|
  | Membuat/mengubah `profiles/{uid}` | Ditolak |
  | Membuat `usernames/{name}` | Ditolak |
  | Membuat `follows` | Ditolak |
  | Unfollow, hapus profil/username/akun | Boleh |
  | Membaca profil, follow, rak publik | Boleh |
  | Rak pribadi `users/{uid}/media` | Boleh (penuh) |
  | `public_media` | Boleh (sengaja tidak dibatasi: ditulis dalam batch yang sama dengan rak pribadi; pembatasan ada di UI) |

  Konten publik lama tetap ada dan tetap bisa dibaca; tidak ada yang dihapus.
- Setelah email diverifikasi, aplikasi memperbarui ID token
  (`getIdToken(true)`) agar rules langsung melihat status baru.
- **Risiko deploy**: versi aplikasi sebelum Fase 2 tidak membatasi fitur
  sosial di UI. Pengguna lama yang belum verifikasi akan melihat error
  "permission denied" saat membuat profil atau follow dengan versi lama itu.
  Rilis aplikasi baru lebih dulu, baru deploy rules.

### Kebijakan password

Password baru (registrasi) minimal 8 karakter, maksimal 128, mengandung
huruf dan angka, dan tidak sama dengan alamat email
(`lib/domain/password_policy.dart`). Login **tidak** memakai aturan ini, jadi
akun lama dengan password 6 karakter tetap bisa masuk.

Validasi di aplikasi bisa dilewati oleh klien lain. Untuk penegakan di
server, buka Firebase Console → Authentication → Settings → **Password
policy**. Fitur ini mungkin mengharuskan project di-upgrade ke Firebase
Authentication with Identity Platform. Samakan aturannya (panjang minimal 8,
wajib huruf dan angka) lalu pilih mode **Notify** terlebih dahulu. Sebelum
beralih ke **Enforce**, periksa di dokumentasi Firebase bagaimana mode itu
memperlakukan akun lama yang passwordnya tidak memenuhi aturan, agar pengguna
lama tidak terkunci. Aplikasi sudah menangani error
`password-does-not-meet-requirements`.

### App Check

`lib/main.dart` mengaktifkan App Check setelah Firebase siap:

| Build | Android | iOS | Web |
|---|---|---|---|
| Debug | Debug provider | Debug provider | Hanya jika `APP_CHECK_WEB_RECAPTCHA_SITE_KEY` diisi |
| Profile/Release | Play Integrity | App Attest (fallback DeviceCheck) | reCAPTCHA v3 |

App Check **tidak memblokir apa pun** selama enforcement di Console belum
dinyalakan. Matikan sepenuhnya dengan `--dart-define=APP_CHECK=false`.
Debug token tidak pernah ditulis di kode; CI memeriksa hal ini.

Aktivasi bertahap (oleh pemilik proyek, di Firebase Console → App Check):

1. **Daftarkan aplikasi**: Android dengan Play Integrity (tambahkan SHA-256
   upload key dan app signing key dari Play Console), iOS dengan App Attest
   (butuh Team ID), web dengan reCAPTCHA v3 bila dipakai.
2. **Token debug untuk developer**: jalankan build debug, salin debug token
   yang tercetak di log (`Enter this debug secret into the allow list...`),
   lalu daftarkan di Console → App Check → Apps → *Manage debug tokens*.
   Jangan pernah membagikan token itu atau memakainya di build release.
3. **Rilis aplikasi dengan App Check aktif**, lalu pantau metrik di Console →
   App Check → APIs (Cloud Firestore, Cloud Storage) selama beberapa minggu,
   sampai hampir semua permintaan *verified*. Permintaan *unverified* biasanya
   berasal dari versi lama aplikasi.
4. **Enforce per layanan**, dimulai dari Cloud Storage bila sudah dipakai,
   lalu Cloud Firestore. Setelah enforcement aktif, versi aplikasi tanpa App
   Check tidak bisa mengakses layanan tersebut.
5. Bila muncul masalah, matikan enforcement di Console. Ini langsung berlaku
   tanpa perlu rilis ulang.

## Cover di Firebase Storage

Fitur ini **mati secara default**. Tanpa flag, cover tetap disimpan seperti
sebelumnya: sebagai file di perangkat (Android/iOS) atau `data:` URI (web) di
`image_path`. Cara ini tidak tersinkron antarperangkat.

Saat fitur aktif:

- Cover diunggah ke `users/{uid}/covers/{20 huruf/angka acak}.{jpg|png|webp}`
  ketika entri disimpan, bukan saat gambar dipilih, sehingga tidak ada file
  yatim bila form dibatalkan. `image_path` menyimpan download URL-nya.
- Jenis file dideteksi dari isi file (magic bytes), bukan dari ekstensi atau
  MIME type dari picker. Hanya JPEG, PNG, dan WebP, maksimal 2 MB.
- Cover lama baru dihapus setelah entri dengan cover pengganti berhasil
  disimpan. Jika penyimpanan gagal, cover yang baru diunggah dihapus dan
  cover lama tetap ada. Menghapus entri ikut menghapus cover-nya. Aplikasi
  hanya menghapus file di folder milik pengguna sendiri; URL lain (katalog,
  path lokal, bucket lain) diabaikan.
- Cover ditampilkan lewat `CachedNetworkImage`, sehingga tetap tampil offline
  setelah pernah dimuat.
- **Migrasi bertahap**: cover lama (file di perangkat ini atau `data:` URI)
  diunggah saat entri itu disimpan lagi oleh pemiliknya. Tidak ada migrasi
  massal. File lokal lama tidak dihapus, dan path dari perangkat lain yang
  tidak bisa dibaca dibiarkan apa adanya.
- `storage.rules`: hanya pemilik yang boleh membaca, membuat, dan menghapus
  file di `users/{uid}/covers/`. Nama file harus sesuai pola di atas, ukuran
  1 byte–2 MB, content type harus cocok dengan ekstensi, file tidak bisa
  ditimpa, dan path lain tertutup.

Langkah mengaktifkan (oleh pemilik proyek):

1. Upgrade project ke paket **Blaze**. Bucket
   `book-checklist-c4a96.firebasestorage.app` membutuhkannya.
2. Firebase Console → Storage → *Get started*.
3. Uji `storage.rules` (lihat [Pengujian](#4-test-security-rules-firestore-dan-storage)),
   lalu deploy: `firebase deploy --only storage`.
4. Build aplikasi dengan `--dart-define=USE_FIREBASE_STORAGE=true`, misalnya
   dengan menambahkan `"USE_FIREBASE_STORAGE": "true"` ke `env.json`.

Rollback:

1. Build ulang aplikasi tanpa flag (atau dengan `USE_FIREBASE_STORAGE=false`).
   Entri yang sudah memakai URL Storage tetap tampil, karena URL itu tetap
   berlaku selama file dan bucket-nya ada. Cover baru kembali disimpan
   secara lokal.
2. **Jangan** menghapus bucket atau file di Storage selama masih ada entri
   yang memakai URL-nya, karena cover entri itu akan hilang (tampil sebagai
   ikon pengganti).
3. Karena file lokal lama tidak pernah dihapus saat migrasi, entri di
   perangkat asalnya masih bisa dikembalikan dengan memilih cover lagi.
4. Catatan: saat fitur dimatikan, hapus akun tidak lagi menghapus folder
   cover pengguna. Hapus folder `users/<uid>/covers/` secara manual bila
   perlu.

## Query dan index

| Query | Urutan | Catatan |
|---|---|---|
| Rak pribadi (`users/{uid}/media`) | `updated_at` terbaru, diurutkan di aplikasi | **Real-time** (`snapshots()`); seluruh rak dimuat, tanpa `orderBy` di server agar dokumen tanpa `updated_at` tidak hilang |
| Rak publik seseorang | `shared_at` terbaru, **30 per halaman** | `where owner_id ==` + `orderBy shared_at desc` + `startAfterDocument` (tombol **Load more**) |
| Feed "From people you follow" | `shared_at` terbaru | Per 30 orang yang diikuti hanya diambil `limit` entri terbaru, lalu digabung |
| Cari pengguna | `username` (prefix) | Index otomatis satu field |

Rak publik dan feed membutuhkan composite index `public_media (owner_id ASC,
shared_at DESC)` di `firestore.indexes.json`. Deploy dengan
`firebase deploy --only firestore:indexes`. Sampai index itu aktif, Firestore
menjawab `failed-precondition`, dan aplikasi otomatis memakai query lama
tanpa urutan, sehingga tetap berfungsi. Setiap salinan publik selalu punya
`shared_at` (diwajibkan rules), jadi `orderBy` tidak menghilangkan dokumen.
Jika index belum ada, rak publik memakai satu halaman tanpa urutan (maksimal
100) tanpa halaman berikutnya, karena query tanpa urutan tidak bisa
dilanjutkan dengan aman.

### Real-time dan status sinkron

Rak pribadi mendengarkan `snapshots(includeMetadataChanges: true)`
(`lib/data/media_shelf_watcher.dart`). Perubahan dari perangkat lain muncul
tanpa refresh, dan dokumen rusak tetap dilewati seperti di `getAll()`.
Langganan ditutup otomatis saat sign out (provider di-dispose).

Garis di atas navigasi bawah menunjukkan status, dan tidak tampil saat semua
data sudah terkonfirmasi server:

| Status | Arti |
|---|---|
| *Saving changes…* | Ada perubahan yang tersimpan di perangkat tetapi belum dikonfirmasi server (`hasPendingWrites`) |
| *Offline* | Data berasal dari cache perangkat (`isFromCache`) |
| *Could not sync* | Langganan gagal (misalnya izin); data terakhir tetap tampil, ada tombol Retry |

Snackbar "Changes saved" baru muncul setelah server mengonfirmasi penulisan.
Saat offline, perubahan tetap tersimpan di perangkat dan banner menunjukkan
status *Saving changes…* sampai tersinkron.

### Pagination rak publik

- Kursor `(shared_at, ID dokumen)` lewat `startAfterDocument`, jadi tidak ada
  item yang berulang. Entri yang sudah tampil juga tidak ditampilkan dua kali
  meski data berubah.
- Entri yang dibagikan ulang (pindah ke atas) setelah halaman pertama dimuat
  baru terlihat setelah refresh (tarik ke bawah).
- Feed di Home tetap menampilkan 5 entri terbaru tanpa pagination.

## Deploy rules

Deploy `firestore.rules` sebelum aplikasi dipakai, dan setiap kali rules
diubah. Pastikan dulu project yang terpilih memang project yang dimaksud:

```sh
firebase use <project-id>
firebase deploy --only firestore:rules,firestore:indexes
```

`storage.rules` di-deploy terpisah (`firebase deploy --only storage`), dan
hanya setelah Storage diaktifkan; lihat
[Cover di Firebase Storage](#cover-di-firebase-storage). Jangan menjalankan
`firebase deploy` tanpa `--only` sebelum itu, karena perintah itu ikut
men-deploy Storage dan akan gagal.

Rules fase ini mewajibkan skema lengkap untuk rak pribadi. Deploy rules
**bersamaan** dengan rilis aplikasi versi ini atau sesudahnya; versi aplikasi
sebelumnya menulis field yang sama, jadi tetap kompatibel.

Data dari database SQLite versi lama tidak dipindahkan otomatis. Ekspor backup
dulu sebelum memindahkan instalasi lama ke Firebase.

Kode SQLite lama (`lib/data/media_repository.dart`, `lib/data/app_database.dart`,
dependency `sqflite`/`sqflite_common_ffi(_web)`, `web/sqflite_sw.js`) tidak
lagi dipakai aplikasi; hanya `test/media_repository_test.dart` yang memakainya.
Kode ini sengaja dipertahankan sampai pemilik proyek menyetujui
penghapusannya.

## Push notification

Push notification memakai Firebase Cloud Messaging (FCM). Android sudah
diuji pada fase sebelumnya; iOS sudah dikonfigurasi di repository tetapi
belum diuji (lihat [Setup iOS](#setup-ios)). Web dan desktop tidak menerima
push. Status ini **belum** production-ready sampai diuji di perangkat fisik.

Arsitektur notifikasi lokal: `LocalNotifications`
(`lib/data/local_notifications.dart`) adalah satu-satunya pemilik plugin
`flutter_local_notifications`. Plugin diinisialisasi **sekali**, dan semua
tap (push yang tampil saat aplikasi terbuka, pengingat harian, serta tap yang
membuka aplikasi dari keadaan tertutup) diteruskan ke router lewat
validasi route yang sama. Sebelumnya pengingat harian dan push masing-masing
memanggil `initialize()`, sehingga tap push berhenti bekerja setelah
pengingat diatur.

Cara kerjanya:

1. Setelah login, aplikasi meminta izin notifikasi (Android 13+), menyimpan
   token FCM perangkat di `users/{uid}/devices/{token}`, dan berlangganan
   topic `all`.
2. Saat aplikasi **terbuka**, notifikasi tetap ditampilkan. Saat aplikasi di
   **background atau tertutup**, Android yang menampilkannya.
3. Jika pesan berisi data `route`, mengetuk notifikasi membuka layar itu.
   Route yang diterima: `/home`, `/books`, `/movies`, `/series`, `/profile`,
   `/search`, `/entry/<id>`, `/user/<uid>`, `/user/<uid>/followers`, dan
   `/user/<uid>/following`. Route lain diabaikan.
4. Saat sign out, token dihapus supaya akun berikutnya di HP yang sama tidak
   menerima notifikasi akun sebelumnya.
5. Pesan **data-only** (tanpa blok `notification`) yang datang saat
   aplikasi di background atau tertutup ditangani
   `firebaseMessagingBackgroundHandler`. Pesan itu ditampilkan hanya jika
   punya data `title` atau `body`; route tetap divalidasi.
6. Pengingat harian memakai satu ID tetap, jadi menjadwalkan ulang tidak
   membuat duplikat. Mengetuknya membuka Home.

Keterbatasan background execution:

- **Android**: aplikasi yang di-*force stop* dari Settings tidak menerima
  pesan sampai dibuka lagi. Mode hemat baterai pabrikan (misalnya pada
  beberapa HP Xiaomi/OPPO) bisa menunda atau memblokir notifikasi. Pengingat
  memakai jadwal *inexact*, jadi bisa bergeser beberapa menit.
- **iOS**: pesan data-only (`content-available`) dikirim dengan prioritas
  rendah, bisa ditunda atau dibatasi oleh sistem, dan tidak dikirim jika
  pengguna menutup aplikasi dengan swipe. Untuk notifikasi yang pasti tampil,
  kirim pesan dengan blok `notification`.
- Jika izin notifikasi ditolak, push tidak tampil dan pengingat tidak bisa
  diaktifkan. Kartu di Profile menjelaskan cara mengizinkannya lagi dari
  pengaturan HP; Android 13+ dan iOS tidak menampilkan dialog izin kedua kali.

Status push ada di **Profile → Push notifications**. Jika izin ditolak, izinkan
notifikasi MyShelf di pengaturan HP lalu ketuk kartu itu untuk mencoba lagi.

### Menguji push notification

Pastikan rules terbaru sudah di-deploy (lihat [Deploy rules](#deploy-rules)),
lalu jalankan aplikasi di HP Android dan login.

**Ke satu HP (test message):**

1. Buka **Profile → Push notifications**, lalu ketuk ikon salin untuk menyalin
   token perangkat.
2. Di Firebase Console, buka **Messaging → New campaign → Notifications**, isi
   judul dan teks, lalu klik **Send test message**.
3. Tempel token tadi, klik **+**, lalu **Test**.

**Ke semua pengguna:** buat campaign yang sama, lalu di bagian *Target* pilih
**Topic** dengan nilai `all`. Untuk membuka layar tertentu saat diketuk, isi
*Additional options → Custom data* dengan key `route` dan value misalnya
`/profile`.

Coba tiga keadaan: aplikasi terbuka, di background, dan ditutup penuh.
Notifikasi harus muncul di ketiganya.

Mengirim notifikasi otomatis (misalnya saat ada follower baru) butuh server
atau Cloud Functions yang memanggil FCM HTTP v1 API dengan token di
`users/{uid}/devices`. Fitur itu belum termasuk karena Cloud Functions
memerlukan paket Blaze.

## Struktur proyek

| Folder | Isi |
|---|---|
| `lib/domain` | Model murni: `MediaEntry`, jenis dan status media, model sosial, aturan username |
| `lib/data` | Repository Firestore, layanan katalog online, autentikasi, pengingat harian, push notification |
| `lib/providers` | State Riverpod: rak, katalog, sosial, tema, preferensi |
| `lib/core` | Token tema dan widget bersama |
| `lib/features` | Layar: Home, rak, Search, form entri, detail, Profile |
| `lib/features/social` | Profil publik, daftar followers/following, widget sosial |
| `lib/features/account` | Verifikasi email, hapus akun |
| `lib/features/edit_entry` | Logika form entri (validasi, perakitan), penanganan cover, widget form |
| `test` | Test unit dan widget, termasuk skenario E2E versi *headless* |
| `integration_test` | Test end-to-end di perangkat sungguhan |
| `firestore-tests` | Test security rules Firestore dan Storage terhadap emulator |
| `tool/ci` | Pemeriksaan konfigurasi dan secret untuk CI |
| `.github/workflows` (root repo) | Pipeline CI GitHub Actions |
| [`ERD.md`](ERD.md) | Model entitas dan relasi data |

## Pengujian

### 1. Analisis statis

Pastikan tidak ada issue atau warning:

```sh
flutter analyze
```

### 2. Test unit dan widget

```sh
flutter test
```

Menjalankan seluruh test unit dan widget, termasuk versi *headless* dari
skenario end-to-end di `test/app_flow_integration_test.dart`. Tidak butuh
perangkat, akun Firebase, maupun koneksi internet.

### 3. Integration test (end-to-end)

`integration_test/app_test.dart` menjalankan alur utama pengguna di perangkat
sungguhan: inisialisasi aplikasi → navigasi semua tab → pencarian katalog online
(termasuk kondisi offline) → validasi form → simpan entri baru → entri muncul di
rak Books. Skenarionya ada di `integration_test/support/user_journey.dart`.

Test ini **hermetis**: memakai `MyShelfApp` dan router asli, tetapi akun
Firebase diganti pengguna palsu, Firestore diganti rak dan data sosial di
memori, dan API katalog diganti respons tiruan. Tidak ada akun yang dibuat,
tidak perlu Firebase Emulator, dan hasilnya selalu sama.

```sh
flutter devices                                   # salin device-id
flutter test integration_test -d <device-id>      # semua integration test
flutter test integration_test/app_test.dart -d <device-id>   # satu berkas
```

Catatan:

- Aplikasi debug akan di-*build* dan dipasang di perangkat; build pertama bisa
  memakan waktu beberapa menit. Biarkan layar HP menyala dan jangan disentuh
  selama test berjalan.
- Target desktop (`-d windows`) belum bisa dipakai karena proyek ini belum punya
  folder `windows/`. Target web (`-d chrome`) tidak didukung oleh `flutter test`;
  untuk web gunakan `flutter drive` dengan ChromeDriver.
- Tanpa perangkat, `flutter test` (langkah 2) tetap menjalankan skenario yang
  sama secara *headless*.

### 4. Test security rules Firestore dan Storage

`firestore-tests/rules.test.js` menguji `firestore.rules` (profil, keunikan
username, follow, skema rak pribadi, salinan publik `public_media`, hapus
akun, dan token perangkat). `firestore-tests/storage.rules.test.js` menguji
`storage.rules` (cover). Keduanya berjalan di emulator, jadi tidak menyentuh
database atau bucket asli.

Butuh Node.js, Java 21+, dan Firebase CLI. Jalankan dari folder proyek:

```sh
npm ci --prefix firestore-tests
firebase emulators:exec --only firestore,storage --project demo-myshelf-rules \
  "npm test --prefix firestore-tests"
```

Hanya salah satu: `npm run test:firestore --prefix firestore-tests` dengan
`--only firestore`, atau `npm run test:storage --prefix firestore-tests`
dengan `--only storage`.

Project ID berawalan `demo-` membuat Firebase CLI berjalan sepenuhnya lokal:
emulator tidak pernah terhubung ke project asli, dan tidak perlu login. Hasil
akhirnya harus `ℹ fail 0`. Baris log `PERMISSION_DENIED` di tengah output itu
normal, karena berasal dari test negatif yang memang harus ditolak.

Test `public_media` mencakup skenario positif (membuat dan memperbarui salinan
milik sendiri, batch simpan dari aplikasi, `release_year` null) dan negatif
(membuat di ruang ID atau atas nama pengguna lain, ID yang dimanipulasi,
mengambil alih dokumen orang lain, `shared_at` masa depan atau masa lalu,
tipe data salah, field hilang atau tambahan, dan pengguna yang belum login).

Setelah rules diubah dan semua test lulus, deploy ke project Firebase:

```sh
firebase deploy --only firestore:rules
```

### 5. CI (GitHub Actions)

`.github/workflows/myshelf-ci.yml` di root repo berjalan untuk setiap push
dan pull request yang menyentuh folder proyek ini. Pipeline ini tidak
membutuhkan secret, keystore, atau kredensial production, dan tidak pernah
men-deploy. Hasilnya terlihat sebagai PASS/FAIL per job di tab **Actions**.

| Job | Langkah |
|---|---|
| Flutter | `tool/ci/check_config.sh` (konfigurasi, release Android, iOS, secret), `flutter pub get --enforce-lockfile`, `dart run tool/ci/validate_ci.dart` (validasi workflow), `dart format` (cek `lib test integration_test tool`), `flutter analyze`, `flutter test` |
| Security rules | `npm ci`, test rules Firestore + Storage di emulator (`demo-myshelf-rules`) |

Versi yang dipakai CI: Flutter 3.47.2, Node.js 24, Java 21, firebase-tools
15.37.0. Menjalankan langkah yang sama secara lokal (dari folder proyek):

```sh
bash tool/ci/check_config.sh
flutter pub get --enforce-lockfile
dart run tool/ci/validate_ci.dart
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze
flutter test
npm ci --prefix firestore-tests
firebase emulators:exec --only firestore,storage --project demo-myshelf-rules \
  "npm test --prefix firestore-tests"
```

`validate_ci.dart` mem-parse workflow (paket `yaml`, tanpa akses jaringan)
dan memastikan: izin token hanya `contents: read`, tidak ada `secrets.`,
tidak ada `firebase deploy`, tidak butuh keystore, emulator memakai project
`demo-`, dan semua pemeriksaan wajib ada. `dart format .` di Windows bisa
gagal karena path panjang di `build/`; semua kode Dart ada di empat folder di
atas, jadi cakupannya sama.

Untuk menjalankan workflow utuh secara lokal dapat dipakai
[`act`](https://github.com/nektos/act) (butuh Docker): `act -j flutter` dan
`act -j rules` dari root repo.

## Pemecahan masalah

| Gejala | Penyebab dan solusi |
|---|---|
| `adb devices` kosong atau `unauthorized` | Aktifkan USB debugging (dan *Install via USB* di HP OPPO), pakai kabel data, lalu ketuk **Allow** di HP. |
| Build gagal karena *core library desugaring* | Sudah diaktifkan di `android/app/build.gradle.kts`; jalankan `flutter clean` lalu build ulang. |
| Build crash dengan pesan *insufficient memory* atau disk penuh | Build Android memakai banyak RAM sehingga `pagefile.sys` membesar. Kosongkan drive sistem, arahkan `GRADLE_USER_HOME` ke drive lain, atau pindahkan pagefile. |
| Build release gagal: `Release signing is not configured` | `android/key.properties` belum ada, ada nilai yang kosong, atau `storeFile` salah. Ikuti [Build release Android](#build-release-android). Build debug tetap bisa dipakai. |
| Sebagian entri tidak muncul di rak | Dokumennya tidak sesuai skema dan dilewati; lihat [Rak yang memuat data rusak](#rak-yang-memuat-data-rusak). |
| Tidak bisa follow, membuat profil, atau memilih Public | Email belum terverifikasi; buka Profile → **Verify your email**. Setelah verifikasi, ketuk **I've verified** agar token diperbarui. |
| Scan ISBN: "Camera access is off" | Izin kamera ditolak. Izinkan di Settings HP (Apps → MyShelf → Permissions / Settings → MyShelf) atau ketik ISBN manual. |
| Banner "Offline" atau "Saving changes…" tidak hilang | Belum ada koneksi ke Firestore; perubahan tersimpan di perangkat dan terkirim otomatis saat online. |
| Menyimpan entri atau fitur sosial ditolak (`permission-denied`) | Rules di Firebase belum versi terbaru; jalankan `firebase deploy --only firestore:rules`. |
| Pencarian film terbatas dan tanpa poster | `env.json` belum berisi `TMDB_API_KEY`, atau aplikasi tidak dijalankan dengan `--dart-define-from-file=env.json`. |
