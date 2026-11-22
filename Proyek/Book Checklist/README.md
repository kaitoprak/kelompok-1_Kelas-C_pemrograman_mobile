# MyShelf

MyShelf is a Flutter app for tracking books, movies, and TV series. Accounts use
Firebase Authentication, and each user's shelf is stored in their own Firestore
subcollection.

## Run

Use Flutter 3.47 or newer. Create a Firebase project and enable the
Email/Password sign-in provider and Firestore. Android is configured with
`android/app/google-services.json`; if you use a different Firebase project,
replace this file with that project's Android app configuration. Then run:

```sh
flutter pub get
flutter run
```

For complete movie searches and posters, create a TMDB API key and put it in a
local `env.json` (gitignored; copy `env.example.json`):

```json
{ "TMDB_API_KEY": "<your-tmdb-api-key>" }
```

In VS Code, press F5 (the `MyShelf` launch configuration loads `env.json`
automatically). From a terminal:

```sh
flutter run --dart-define-from-file=env.json
```

Keep the key out of source control. Movie search falls back to Wikipedia when
TMDB is unavailable or has no matching results; without a key, only that
limited fallback is used. TMDB is free for non-commercial use with attribution;
the required logo and notice are shown in the Profile screen's About section.

For iOS and web, provide `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`,
`FIREBASE_MESSAGING_SENDER_ID`, and the platform app ID (`FIREBASE_IOS_APP_ID`
or `FIREBASE_WEB_APP_ID`) as `--dart-define` values. Web can also use
`FIREBASE_AUTH_DOMAIN`. These are public client configuration values; never
put service-account credentials in the app.

Deploy the Firestore rules before using the app. Personal shelves remain
restricted to their owner at `users/{uid}/media/{entryId}`. Existing shelves in
the old SQLite database are not transferred automatically; export a backup
before switching an existing installation to Firebase.

With the Firebase CLI installed, first confirm the selected project is the
intended Firebase project. Deploy the rules and indexes:

```sh
firebase use <project-id>
firebase deploy --only firestore:rules,firestore:indexes
```

Firebase Authentication supports account creation, sign-in, password reset,
and sign-out. Shelf data is isolated by authenticated account.

## Features

- Home dashboard with activity counts, in-progress items, and recent additions/completions
- Create, edit, search, filter, sort, rate with stars, and delete books, movies,
  and series
- Get live title suggestions and metadata from Open Library, TMDB, Wikipedia
  (movie fallback), and TVmaze; TMDB movie search requires an API key
- Page and episode progress tracking with completion dates
- Optimistic saves that update the shelf immediately and roll back if Firestore
  rejects a write
- Dark, light, and system appearance preferences
- JSON backup shared through the platform share sheet
- Firebase email/password authentication and per-account Firestore authorization
- Friends without Cloud Functions: pick a unique username, find people in
  Search → People, follow/unfollow, browse someone's public shelf (only items
  marked Public; notes, ratings, and progress stay private), copy an item to
  your own shelf, and see "From people you follow" on Home

## Structure

- `lib/domain` — media types and statuses
- `lib/data` — Firebase authentication, Firestore repositories, and catalog service
- `lib/providers` — Riverpod state and preferences
- `lib/core` — theme tokens and shared widgets
- `lib/features` — dashboard, libraries, profile, and item flows
- `lib/features/social` — public profiles, follow lists, and social widgets
- `integration_test` — end-to-end integration test scenarios
- `firestore-tests` — security-rules tests for `firestore.rules`
- [`ERD.md`](ERD.md) — model entitas dan relasi data MyShelf

## Testing (Pengujian)

Jalankan perintah berikut untuk memvalidasi kualitas kode dan memastikan seluruh pengujian lulus:

### 1. Static Analysis

Pastikan tidak ada issue atau warning:

```sh
flutter analyze
```

### 2. Unit & Widget Tests

Jalankan seluruh pengujian unit dan widget (termasuk versi *headless* dari
skenario end-to-end di `test/app_flow_integration_test.dart`):

```sh
flutter test
```

Perintah ini tidak membutuhkan perangkat, akun Firebase, maupun koneksi internet.

### 3. Integration Tests (End-to-End Tests)

`integration_test/app_test.dart` menjalankan alur utama pengguna pada perangkat
sungguhan: inisialisasi aplikasi → navigasi semua tab → pencarian katalog online
(termasuk kondisi *offline*) → validasi form → simpan entri baru → entri muncul
di rak Books. Skenario lengkapnya ada di
`integration_test/support/user_journey.dart`.

Pengujian ini **hermetis**: memakai `MyShelfApp` dan router asli, tetapi akun
Firebase diganti pengguna palsu, Firestore diganti rak *in-memory*, dan API
katalog (Open Library/TMDB/TVmaze) diganti respons tiruan. Jadi tidak ada akun
yang dibuat, tidak perlu Firebase Emulator, dan hasilnya selalu sama.

Prasyarat: satu perangkat Android/iOS (fisik atau emulator) yang terhubung.

```sh
# 1. Lihat perangkat yang tersedia dan salin device-id-nya
flutter devices

# 2. Jalankan seluruh integration test di perangkat tersebut
flutter test integration_test -d <device-id>

# Atau hanya satu berkas
flutter test integration_test/app_test.dart -d <device-id>
```

Catatan:

- Aplikasi debug akan di-*build* dan dipasang di perangkat; build pertama bisa
  memakan waktu beberapa menit.
- Target desktop (`-d windows`) belum bisa dipakai karena proyek ini belum
  memiliki folder `windows/`. Target web (`-d chrome`) tidak didukung oleh
  `flutter test`; untuk web gunakan `flutter drive` dengan ChromeDriver.
- Jika tidak ada perangkat, `flutter test` (langkah 2) tetap menjalankan
  skenario yang sama secara *headless*.

### 4. Firestore Rules Tests

`firestore-tests/rules.test.js` menguji `firestore.rules` (profil, keunikan
username, follow, rak pribadi/publik) terhadap Firestore Emulator, jadi tidak
menyentuh database asli. Prasyarat: Node.js, Java 21+, dan Firebase CLI.

```sh
npm install --prefix firestore-tests
firebase emulators:exec --only firestore --project demo-myshelf-rules   "npm test --prefix firestore-tests"
```

Setelah rules diubah dan tesnya lulus, deploy ke project Firebase:

```sh
firebase deploy --only firestore:rules
```
