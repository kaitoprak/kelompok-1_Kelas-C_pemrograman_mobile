# MyShelf Push Server (Gratis di Vercel)

Serverless API kecil untuk mengirim push notification FCM otomatis saat **Pengguna A** mem-follow **Pengguna B**, tanpa perlu upgrade Firebase ke Blaze Plan.

## Cara Deploy (Gratis di Vercel)

### 1. Ambil Service Account Key dari Firebase
1. Buka **Firebase Console** → project `book-checklist-c4a96`.
2. Klik ikon gerigi (**Project settings**) → tab **Service accounts**.
3. Klik **Generate new private key** → file `.json` akan terunduh.
   *(Jangan pernah commit file ini ke Git!)*

### 2. Deploy ke Vercel
1. Buat akun gratis di [vercel.com](https://vercel.com) (bisa login pakai GitHub).
2. Buat project baru dan arahkan **Root Directory** ke `Proyek/Book Checklist/push-server` (atau deploy via CLI: `npx vercel` dari dalam folder `push-server`).
3. Di menu **Settings → Environment Variables** di Vercel, tambahkan:
   - **Key:** `FIREBASE_SERVICE_ACCOUNT_JSON`
   - **Value:** isi penuh file `.json` Service Account dari langkah 1 (boleh langsung JSON mentah atau hasil encode base64).
4. Klik **Deploy** (atau **Redeploy** setelah menambah environment variable).
5. Salin URL hasil deploy Vercel, misalnya:
   ```
   https://myshelf-push.vercel.app
   ```

### 3. Hubungkan ke Aplikasi Flutter
Tambahkan `PUSH_SERVER_URL` ke file `env.json` di root proyek Flutter:

```json
{
  "TMDB_API_KEY": "...",
  "PUSH_SERVER_URL": "https://myshelf-push.vercel.app"
}
```

Lalu build ulang APK atau jalankan ulang aplikasi:

```sh
flutter build apk --release --dart-define-from-file=env.json
```

Sekarang setiap kali Pengguna A menekan **Follow** ke Pengguna B, HP B akan langsung menerima **pop-up push notification** meskipun aplikasi B sedang tertutup total.
