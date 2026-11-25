# MyShelf — Panduan Demo Presentasi

Perkiraan durasi: 10–15 menit demo, lalu tanya jawab.

## 1. Persiapan (sehari sebelum)

1. **Perangkat**: HP Android (fisik lebih baik daripada emulator, karena
   kamera dan push), USB debugging aktif, internet stabil. Siapkan juga
   hotspot cadangan.
2. **Build**: dari folder proyek jalankan
   ```sh
   flutter pub get
   flutter run -d <device-id> --dart-define-from-file=env.json
   ```
   Pakai mode debug; release butuh keystore. `env.json` opsional (TMDB).
3. **Dua akun uji** yang **emailnya sudah diverifikasi**:
   - Akun A (penyaji), misalnya `demo.a@...`, dengan username `demo_a`.
   - Akun B (teman), misalnya `demo.b@...`, dengan username `demo_b`.
     Akun ini sudah punya 2–3 entri **Public**.

   Login sekali dengan masing-masing akun sebelum hari H.
4. **Akun ketiga sekali pakai** untuk demo hapus akun. Jangan pakai akun A
   atau B.
5. **Buku fisik** dengan barcode ISBN untuk demo scan, atau ISBN cadangan
   untuk diketik: `9780441172719` (Dune).
6. **Firebase Console** sudah terbuka di laptop (Messaging) untuk demo push.
   Salin token perangkat dari Profile → *Announcements and updates* (ikon
   salin).
7. **Terminal** di laptop sudah berada di folder proyek, untuk demo test.

> Catatan: demo memakai project Firebase yang ada (`book-checklist-c4a96`).
> Rules terbaru di repository **belum di-deploy** (keputusan pemilik), jadi
> pembatasan yang terlihat saat demo berasal dari UI aplikasi. Rules terbaru
> dibuktikan lewat test emulator (bagian 3).

## 2. Skenario demo (urutan disarankan)

| # | Langkah | Yang ditunjukkan |
|---|---|---|
| 1 | Buka aplikasi, pilih **New to MyShelf? Create an account**, isi password `abc123` | Kebijakan password: "Use at least 8 characters." |
| 2 | Login dengan akun A | Navigasi 5 tab (Home, Books, Movies, Series, Profile) |
| 3 | Books → tambah buku, ketik "Dune", pilih saran katalog | Isi otomatis dari Open Library |
| 4 | Di form, ketuk ikon **Scan ISBN barcode** dan arahkan ke barcode | Scan kamera (izin kamera diminta di sini). Jika ditolak, muncul layar petunjuk |
| 5 | Atur status *Currently reading*, total dan halaman dibaca, rating, Visibility **Public**, lalu simpan | Validasi form dan *optimistic save* (langsung tampil) |
| 6 | Buka detail entri → **Update pages read** → **Mark as read** | Aksi cepat, tanggal selesai terisi otomatis ("Marked as completed") |
| 7 | Search → **My shelf** (filter jenis/status/genre), **Online catalog**, **People** → cari `demo_b` | Tiga mode pencarian |
| 8 | Buka profil `demo_b` → Follow → lihat rak publiknya (**Load more** bila banyak) | Fitur sosial dan pagination |
| 9 | Salin satu entri publik B ke rak sendiri | Salin entri |
| 10 | Kembali ke Home | Feed "From people you follow" |
| 11 | (Opsional) Matikan Wi-Fi/data, ubah satu entri | Banner *Offline* / *Saving changes…*, data tetap tersimpan, lalu sinkron saat online |
| 12 | Profile → **Export a backup**, **Share shelf summary**, ganti tema (Dark/Light/System), set **Reading and watching reminder** | Fitur pendukung |
| 13 | Firebase Console → Messaging → *Send test message* ke token perangkat, dengan custom data `route` = `/profile` | Push muncul; mengetuknya membuka Profile |
| 14 | (Opsional) Login dengan akun ketiga → Profile → **Delete account** → isi password | Dialog penjelasan, re-auth, semua data terhapus, kembali ke layar login |

Tips:

- Jika katalog lambat, lanjutkan dengan mengetik judul manual; aplikasi
  menampilkan pesan ramah dan tombol coba lagi.
- Akun yang belum verifikasi email bisa dipakai untuk menunjukkan kartu
  **Verify your email**, serta tombol Follow dan Public yang dibatasi.

## 3. Demo teknis (2–3 menit, di terminal)

```sh
flutter analyze                     # No issues found!
flutter test                        # +208: All tests passed!
npm ci --prefix firestore-tests
firebase emulators:exec --only firestore,storage --project demo-myshelf-rules \
  "npm test --prefix firestore-tests"   # tests 81, pass 81, fail 0
```

Poin yang bisa dijelaskan sambil menunggu:

- Test rules berjalan di **emulator lokal** (project `demo-`), tidak pernah
  menyentuh database asli.
- Contoh rule: pengguna lain tidak bisa membaca atau menulis rak pribadi;
  username unik; follow hanya atas nama sendiri; email harus terverifikasi
  untuk profil publik.
- Buka `firestore.rules` dan salah satu test negatif di
  `firestore-tests/rules.test.js`.
- `.github/workflows/myshelf-ci.yml`: CI tanpa secret dan tanpa deploy.

## 4. Persiapan tanya jawab

| Pertanyaan | Jawaban singkat |
|---|---|
| Kenapa Riverpod? | State terpusat, mudah di-test (provider bisa di-override), dan async state (loading/error/data) eksplisit |
| Bagaimana data aman? | Firestore Security Rules: akses berdasarkan UID, validasi skema, diuji 81 test emulator |
| Kenapa hapus akun tanpa Cloud Functions? | Cloud Functions butuh paket Blaze. Penghapusan dari aplikasi tetap aman (izin pengguna sendiri, re-auth) dan bisa diulang jika gagal di tengah |
| Bagaimana jika offline? | Firestore menyimpan perubahan di cache; banner menunjukkan status, lalu data tersinkron otomatis |
| Bagaimana jika satu dokumen rusak? | Dilewati dan dicatat di log (tanpa isi data); entri lain tetap tampil |
| Kenapa belum dirilis? | Belum ada keystore release, iOS belum di-build, rules belum di-deploy, belum diuji di perangkat fisik (lihat FINAL_PROJECT_REPORT §7) |
| Apa yang belum ada? | Notifikasi otomatis berbasis server, pagination di feed Home, refactor lanjutan form entri |

## 5. Rencana cadangan

| Masalah saat demo | Tindakan |
|---|---|
| Tidak ada internet | Tunjukkan rak yang sudah tersimpan (cache offline) dan banner *Offline*; lanjut ke demo test di terminal |
| Push tidak muncul | Jelaskan alurnya dan tunjukkan status di Profile; push bergantung pada Google Play services dan jaringan |
| Kamera bermasalah | Ketik ISBN manual |
| Login gagal | Cek koneksi; gunakan akun cadangan |
| Build gagal di laptop presentasi | Pasang APK debug yang sudah dibuat sebelumnya (`build/app/outputs/flutter-apk/app-debug.apk`) |
