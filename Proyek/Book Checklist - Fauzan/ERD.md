# ERD MyShelf

ERD berikut memodelkan entitas data utama pada MyShelf. Penyimpanan aktif
akun adalah Firebase Authentication dan Cloud Firestore; SQLite adalah
format penyimpanan lama yang tetap ada pada implementasi repository lokal.

```mermaid
erDiagram
    FIREBASE_USER ||--o| USER_PROFILE : "memiliki"
    FIREBASE_USER ||--o{ MEDIA_ENTRY : "memiliki koleksi"
    FIREBASE_USER ||--o{ PUBLIC_MEDIA_ENTRY : "membagikan"
    FIREBASE_USER ||--o{ FOLLOW : "follower"
    FIREBASE_USER ||--o{ FOLLOW : "followee"
    FIREBASE_USER ||--o| USERNAME_CLAIM : "mengklaim"
    FIREBASE_USER ||--o{ DEVICE_TOKEN : "menerima push di"
    USERNAME_CLAIM ||--|| USER_PROFILE : "identitas username"
    MEDIA_ENTRY o|--o| PUBLIC_MEDIA_ENTRY : "disinkronkan saat public"

    FIREBASE_USER {
        string uid PK "Firebase Authentication UID"
        string email "Email akun"
        string displayName "Nama tampilan dari Auth"
    }

    USER_PROFILE {
        string uid PK "FK ke FIREBASE_USER.uid"
        string username UK "3-20 karakter, huruf kecil"
        string displayName "Nama profil"
        timestamp updatedAt "Waktu perubahan"
    }

    USERNAME_CLAIM {
        string username PK "Dokumen usernames/{username}"
        string uid FK "Pemilik username"
    }

    MEDIA_ENTRY {
        string id PK "Dokumen users/{uid}/media/{entryId}"
        string type "book atau movie atau series"
        string title "Judul"
        string creator "Penulis, sutradara, atau pembuat"
        string image_path "Cover: path lokal, data URI, atau URL Storage"
        string image_url "URL gambar"
        string genre "Genre"
        integer release_year "Tahun rilis"
        integer total_pages "Total halaman buku"
        integer pages_read "Halaman terbaca"
        integer duration_minutes "Durasi film"
        string synopsis "Sinopsis"
        integer total_seasons "Total musim"
        integer total_episodes "Total episode"
        integer current_season "Musim berjalan"
        integer current_episode "Episode berjalan"
        string status "Status perkembangan"
        real rating "Rating opsional"
        string notes "Catatan pribadi"
        string visibility "private atau public"
        timestamp started_at "Waktu mulai"
        timestamp completed_at "Waktu selesai"
        timestamp created_at "Waktu dibuat"
        timestamp updated_at "Waktu diperbarui"
    }

    PUBLIC_MEDIA_ENTRY {
        string id PK "derived: {uid}_{entryId}"
        string owner_id FK "UID pemilik"
        string type "book atau movie atau series"
        string title "Judul publik"
        string creator "Kreator"
        string image_url "URL gambar"
        string genre "Genre"
        integer release_year "Tahun rilis"
        integer duration_minutes "Durasi film"
        string synopsis "Sinopsis publik"
        integer total_seasons "Total musim"
        integer total_episodes "Total episode"
        timestamp shared_at "Waktu dibagikan"
    }

    DEVICE_TOKEN {
        string token PK "Dokumen users/{uid}/devices/{token}"
        string platform "android atau iOS"
        timestamp updatedAt "Waktu server saat disimpan"
    }

    FOLLOW {
        string id PK "derived: {followerId}_{followeeId}"
        string followerId FK "Pengguna yang mengikuti"
        string followeeId FK "Pengguna yang diikuti"
        timestamp createdAt "Waktu mengikuti"
    }
```

## Penyimpanan SQLite Lama

Database lokal `myshelf.db` memiliki satu tabel utama:

```mermaid
erDiagram
    MEDIA_ENTRIES {
        integer id PK "AUTOINCREMENT"
        string type "NOT NULL"
        string title "NOT NULL"
        string creator "NOT NULL"
        string image_path "Opsional"
        string image_url "NOT NULL"
        string genre "NOT NULL"
        integer release_year "Opsional"
        integer total_pages "Default 0"
        integer pages_read "Default 0"
        integer duration_minutes "Default 0"
        string synopsis "NOT NULL"
        integer total_seasons "Default 0"
        integer total_episodes "Default 0"
        integer current_season "Default 1"
        integer current_episode "Default 0"
        string status "NOT NULL"
        real rating "Opsional"
        string notes "NOT NULL"
        string visibility "Default private"
        integer started_at "Epoch milidetik"
        integer completed_at "Epoch milidetik"
        integer created_at "Epoch milidetik"
        integer updated_at "Epoch milidetik"
    }
```

## Lokasi Koleksi Firestore

| Entitas | Lokasi |
|---|---|
| Pengguna | `FirebaseAuth.users/{uid}` |
| Profil | `profiles/{uid}` |
| Klaim username | `usernames/{username}` |
| Rak pribadi | `users/{uid}/media/{entryId}` |
| Rak publik | `public_media/{uid_entryId}` |
| Relasi follow | `follows/{followerId_followeeId}` |
| Token push perangkat | `users/{uid}/devices/{token}` |

## Catatan Relasi

- Satu pengguna Firebase dapat memiliki banyak entri `MEDIA_ENTRY`.
- Entitas `PUBLIC_MEDIA_ENTRY` hanya dibuat untuk entri yang berstatus
  `public` dan tidak menyimpan rating, catatan, progress, serta tanggal mulai
  atau selesai.
- `FOLLOW` adalah relasi many-to-many asimetris dan self-referencing pada
  pengguna: satu pengguna dapat mengikuti dan diikuti oleh banyak pengguna.
- `USERNAME_CLAIM` memastikan satu username hanya terhubung dengan satu UID.
- Pemindahan database lama ke Firestore tidak dilakukan otomatis.
- Saat fitur Storage aktif, file cover disimpan di Firebase Storage pada
  `users/{uid}/covers/{id}.{jpg|png|webp}`, dan `image_path` berisi download
  URL-nya.
- Menghapus akun menghapus semua entitas milik pengguna di atas (lihat
  README "Hapus akun"); follow dari dan ke pengguna itu ikut terhapus.
- `DEVICE_TOKEN` hanya bisa dibaca dan ditulis pemiliknya; dihapus saat sign
  out dan saat hapus akun.

## Penyimpanan Lokal Perangkat

Selain Firestore, aplikasi menyimpan sedikit data di perangkat
(`SharedPreferences`), bukan bagian dari database:

| Key | Isi | Cakupan |
|---|---|---|
| `theme_mode` | Tema gelap/terang/sistem | Seluruh perangkat |
| `profile_name.<uid>` | Nama tampilan cadangan | Per akun |
| `daily_reminder_time.<uid>` | Jam pengingat harian (`HH:mm`) | Per akun |

Cache Firestore offline dan cache gambar dikelola oleh SDK masing-masing.
