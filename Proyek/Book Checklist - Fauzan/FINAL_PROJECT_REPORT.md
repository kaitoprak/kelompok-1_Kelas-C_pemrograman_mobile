# MyShelf — Laporan Akhir Proyek

Mata kuliah Pemrograman Mobile, Kelompok 1, Kelas C.

> **Status: NOT READY FOR PRODUCTION.** Aplikasi ini stabil, teruji, dan
> siap didemonstrasikan, tetapi belum siap dirilis ke Play Store maupun App
> Store (alasannya ada di §7).

## 1. Ringkasan

MyShelf adalah aplikasi Flutter untuk mencatat buku, film, dan series dalam
satu "rak": status, progres halaman atau episode, rating, catatan, dan
tanggal. Data judul bisa diisi otomatis dari katalog online. Aplikasi juga
punya fitur sosial: username, follow, rak publik, dan feed.

Backend memakai Firebase:

- **Authentication**: login dengan email dan password.
- **Cloud Firestore**: database utama, dilindungi security rules yang diuji
  otomatis.
- **Cloud Messaging**: push notification.
- **Storage**: untuk cover gambar. Sudah disiapkan tetapi mati secara
  default.

## 2. Fitur utama

| Area | Fitur |
|---|---|
| Rak | Tambah, ubah, dan hapus entri buku, film, atau series; status, progres, rating bintang, catatan, tanggal mulai dan selesai; tandai selesai; update progres cepat |
| Katalog | Saran judul dan metadata dari Open Library, TMDB (cadangan Wikipedia), dan TVmaze; scan ISBN dengan kamera |
| Pencarian | Cari di rak sendiri (filter jenis, status, genre, urut rating), di katalog online, dan cari orang |
| Sosial | Username unik, follow dan unfollow, rak publik orang lain (dengan pagination), salin entri ke rak sendiri, feed di Home |
| Akun | Registrasi dengan kebijakan password, verifikasi email, reset password, hapus akun beserta seluruh datanya |
| Lainnya | Push notification, pengingat harian, backup JSON, bagikan ringkasan rak, tema gelap/terang/sistem, status sinkron (*offline* / *saving*) |

## 3. Arsitektur

```
lib/
  domain/     model murni (MediaEntry, model sosial, kebijakan password)
  data/       repository Firestore, katalog, auth, notifikasi, storage,
              hapus akun, preferensi per akun
  providers/  state Riverpod (rak real-time, sosial, verifikasi, dll.)
  features/   layar (Home, rak, Search, form entri, detail, Profile, sosial,
              akun) dan shell navigasi (go_router)
  core/       tema, widget bersama, utilitas
```

- **State management**: Riverpod 3. Penyimpanan rak bersifat *optimistic*,
  dengan rollback jika server menolak.
- **Data real-time**: rak pribadi mendengarkan `snapshots()` Firestore,
  sehingga perubahan dari perangkat lain muncul tanpa refresh.
- **Ketahanan data**: dokumen Firestore yang rusak dilewati, tidak membuat
  seluruh rak gagal dimuat, dan tidak pernah ditulis ulang atau dihapus.
- **Diagram data**: [`ERD.md`](ERD.md).

## 4. Keamanan

- **Security rules Firestore**:
  - Setiap pengguna hanya bisa mengakses rak pribadinya.
  - Skema 23 field divalidasi, dan `type`/`created_at` tidak bisa diubah.
  - Salinan publik hanya bisa dibuat atas nama sendiri, dengan `shared_at`
    dari waktu server.
  - Username dijamin unik.
  - Follow hanya bisa dibuat atas nama sendiri.
  - Identitas publik (profil, username, follow) mewajibkan email
    terverifikasi.
- **Storage rules**:
  - Hanya pemilik yang bisa mengakses folder cover-nya.
  - Hanya JPEG, PNG, atau WebP, maksimal 2 MB.
  - File tidak bisa ditimpa.
- **Hapus akun**: berjalan di aplikasi dengan izin pengguna itu sendiri,
  diawali re-autentikasi. Prosesnya idempoten dan bisa diulang, dan akun Auth
  baru dihapus paling akhir.
- **Kebersihan repository**:
  - Release Android tidak pernah memakai debug key.
  - Tidak ada secret di repository, dan CI memeriksanya.
  - App Check aktif tanpa enforcement.
- **Pesan error**: tidak lagi menampilkan teks teknis exception.

## 5. Pengujian (hasil akhir, dijalankan 25 November 2026)

| Pemeriksaan | Hasil |
|---|---|
| `flutter test` | **208 lulus**, 0 gagal (unit, widget, E2E headless) |
| Test rules Firestore + Storage (Firebase Emulator, project `demo-`) | **81 lulus**, 0 gagal |
| `flutter analyze` | Tidak ada masalah |
| Format (`lib test integration_test tool`) | Bersih |
| Pemeriksaan konfigurasi dan secret (`tool/ci/check_config.sh`) | PASS |
| Validasi workflow CI (`tool/ci/validate_ci.dart`) | PASS |
| Build Android debug | Berhasil |
| Build Android release unsigned + R8 (Fase 3) | Berhasil (unsigned, khusus verifikasi) |
| GitHub Actions | Belum pernah berjalan (belum di-push) |
| Build iOS, perangkat fisik | Belum dijalankan |

Cara menjalankan semua pemeriksaan: README bagian "Pengujian".

## 6. Perjalanan proyek

| Fase | Fokus |
|---|---|
| Audit | Penilaian awal: kualitas kode baik; blocker ada di signing, hapus akun, iOS, dan celah rules |
| Fase 1 | Signing release Android, perbaikan celah `public_media`, test rules |
| Fase 2 | Hapus akun, skema rak pribadi, `getAll()` tahan data rusak, verifikasi email, kebijakan password, App Check, Storage, optimasi query, CI |
| Fase 3 | Persiapan release, iOS, rules verifikasi email, perbaikan notifikasi, real-time, pagination, refactor, preferensi per akun |
| Finalisasi | Pesan error ramah, halaman *not found* dan reset navigasi saat sign out, pembersihan kode tidak terpakai, ERD diperbarui, dokumen presentasi |

Rincian per fase ada di [`PHASE_3_REPORT.md`](PHASE_3_REPORT.md) dan README.

## 7. Batasan dan alasan NOT READY FOR PRODUCTION

- Belum ada release Android yang ditandatangani (keystore belum dibuat), dan
  `applicationId` belum final.
- iOS belum pernah di-build; butuh macOS dan Apple Developer Program.
- Rules dan index terbaru belum di-deploy ke Firebase.
- Push notification, App Check, dan status sinkron belum diuji di perangkat
  fisik.
- Workflow CI belum pernah berjalan di GitHub.
- Kode SQLite lama masih ada (dipertahankan atas keputusan pemilik; dipakai
  oleh satu test lama).
- `edit_entry_screen.dart` masih besar (sekitar 1.100 baris), terutama karena
  logika pencarian katalog.
- Tidak ada server atau Cloud Functions, sehingga notifikasi otomatis
  (misalnya saat ada follower baru) dan pembersihan token FCM di server belum
  ada.
