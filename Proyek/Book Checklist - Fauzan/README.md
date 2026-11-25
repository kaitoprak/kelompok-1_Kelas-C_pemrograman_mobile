# MyShelf

MyShelf adalah aplikasi Flutter untuk mencatat buku, film, dan series yang
dibaca dan ditonton dalam satu rak: lengkap dengan status, progres halaman atau
episode, rating, catatan, dan data otomatis dari katalog online. Akun memakai
Firebase Authentication, dan rak setiap pengguna disimpan di Cloud Firestore.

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
- **Lainnya**: pengingat harian, backup rak ke file JSON, berbagi ringkasan rak,
  serta tema gelap, terang, atau mengikuti sistem.

## Prasyarat

- Flutter 3.47 atau lebih baru (Dart SDK ^3.13)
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
| Versi release (lebih cepat, tanpa hot reload) | `flutter run --release -d <device-id> --dart-define-from-file=env.json` |
| Build APK untuk dibagikan | `flutter build apk --release --dart-define-from-file=env.json` |

Hasil APK ada di `build/app/outputs/flutter-apk/app-release.apk`.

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

### Deploy rules

Deploy `firestore.rules` sebelum aplikasi dipakai, dan setiap kali rules
diubah. Pastikan dulu project yang terpilih memang project yang dimaksud:

```sh
firebase use <project-id>
firebase deploy --only firestore:rules,firestore:indexes
```

Data dari database SQLite versi lama tidak dipindahkan otomatis. Ekspor backup
dulu sebelum memindahkan instalasi lama ke Firebase.

## Push notification

Push notification memakai Firebase Cloud Messaging (FCM) dan saat ini aktif
di **Android**. Untuk iOS, unggah APNs key di Firebase Console → Project
settings → Cloud Messaging, lalu aktifkan capability *Push Notifications* di
Xcode. Web dan desktop tidak menerima push.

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
| `test` | Test unit dan widget, termasuk skenario E2E versi *headless* |
| `integration_test` | Test end-to-end di perangkat sungguhan |
| `firestore-tests` | Test security rules terhadap Firestore Emulator |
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

### 4. Test security rules Firestore

`firestore-tests/rules.test.js` menguji `firestore.rules` (profil, keunikan
username, follow, rak pribadi dan publik) terhadap Firestore Emulator, jadi tidak
menyentuh database asli.

```sh
npm install --prefix firestore-tests
firebase emulators:exec --only firestore --project demo-myshelf-rules \
  "npm test --prefix firestore-tests"
```

Setelah rules diubah dan semua test lulus, deploy ke project Firebase:

```sh
firebase deploy --only firestore:rules
```

## Pemecahan masalah

| Gejala | Penyebab dan solusi |
|---|---|
| `adb devices` kosong atau `unauthorized` | Aktifkan USB debugging (dan *Install via USB* di HP OPPO), pakai kabel data, lalu ketuk **Allow** di HP. |
| Build gagal karena *core library desugaring* | Sudah diaktifkan di `android/app/build.gradle.kts`; jalankan `flutter clean` lalu build ulang. |
| Build crash dengan pesan *insufficient memory* atau disk penuh | Build Android memakai banyak RAM sehingga `pagefile.sys` membesar. Kosongkan drive sistem, arahkan `GRADLE_USER_HOME` ke drive lain, atau pindahkan pagefile. |
| Menyimpan entri atau fitur sosial ditolak (`permission-denied`) | Rules di Firebase belum versi terbaru; jalankan `firebase deploy --only firestore:rules`. |
| Pencarian film terbatas dan tanpa poster | `env.json` belum berisi `TMDB_API_KEY`, atau aplikasi tidak dijalankan dengan `--dart-define-from-file=env.json`. |
