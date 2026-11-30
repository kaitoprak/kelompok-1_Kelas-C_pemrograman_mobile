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
        string image_path "Path gambar lokal"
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
        integer started_at "Epoch milidetik (opsional)"
        integer completed_at "Epoch milidetik (opsional)"
        integer created_at "Epoch milidetik"
        integer updated_at "Epoch milidetik"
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

## Catatan Relasi

- Satu pengguna Firebase dapat memiliki banyak entri `MEDIA_ENTRY`.
- Entitas `PUBLIC_MEDIA_ENTRY` hanya dibuat untuk entri yang berstatus
  `public` dan tidak menyimpan rating, catatan, progress, serta tanggal mulai
  atau selesai.
- `FOLLOW` adalah relasi many-to-many asimetris dan self-referencing pada
  pengguna: satu pengguna dapat mengikuti dan diikuti oleh banyak pengguna.
- `USERNAME_CLAIM` memastikan satu username hanya terhubung dengan satu UID.
- Pemindahan database lama ke Firestore tidak dilakukan otomatis.
