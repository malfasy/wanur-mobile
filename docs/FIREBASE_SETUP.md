# Setup Firebase untuk login

Kode login sudah ada di branch `feature/login`. Yang perlu kamu lakukan tinggal membuat proyek Firebase dan menghubungkannya. Selama langkah ini belum dikerjakan, aplikasi tetap jalan seperti sebelumnya, tanpa layar login.

## 1. Firebase Console

1. Buka https://console.firebase.google.com, lalu **Add project**. Beri nama, misalnya `wanur`. Google Analytics boleh dimatikan.
2. Masuk ke **Build → Authentication → Get started**.
3. Tab **Sign-in method → Email/Password → Enable → Save**. Opsi "Email link" tidak perlu dinyalakan.

## 2. Hubungkan aplikasi (di laptop, sekali saja)

Jalankan di terminal VS Code:

```powershell
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
```

Kalau perintah `flutterfire` tidak dikenali, tambahkan `%LOCALAPPDATA%\Pub\Cache\bin` ke PATH, lalu buka ulang terminal.

Lalu di folder proyek:

```powershell
flutterfire configure --platforms=android
```

Pilih proyek `wanur`. Perintah ini:
- menimpa `lib/firebase_options.dart` dengan konfigurasi proyekmu,
- membuat `android/app/google-services.json`,
- mendaftarkan aplikasi Android `com.example.flutter_application_1` di proyek Firebase.

Setelah itu:

```powershell
flutter pub get
flutter run
```

## 3. Cek

1. Setelah layar pembuka, muncul layar **Selamat datang**. Ketuk **Belum punya akun? Daftar**, isi nama, email, dan kata sandi (minimal 6 karakter).
2. Beranda menyapa dengan nama, dan ada ikon akun di kanan atas. Ikon itu membuka nama, email, dan tombol **Keluar**.
3. Di Firebase Console → Authentication → **Users**, akun baru harus muncul.
4. Daftar akun kedua, impor profil simulasi berbeda, lalu ganti-ganti akun. Riwayat tiap akun harus terpisah.

## Cara kerjanya

- `lib/services/auth_service.dart`: inisialisasi Firebase, masuk, daftar, lupa kata sandi, keluar, dan pesan error bahasa Indonesia.
- `lib/screens/auth_gate.dart`: sesudah layar pembuka, menampilkan `LoginScreen` bila belum masuk, atau membuka database akun lalu `HomeScreen` bila sudah masuk.
- `lib/screens/login_screen.dart`: layar masuk dan daftar.
- `DatabaseHelper.useUser(uid)`: tiap akun memakai file SQLite sendiri (`wanur_<uid>.db`). Data tetap tersimpan di HP, tidak dikirim ke cloud. Login di HP lain tidak membawa riwayat dari HP ini.
- Ringkasan terapis (PDF) sekarang mencantumkan nama dan email pasien.
- Data lama sebelum ada login (`rehab_history.db`) tidak dihapus, tapi tidak tampil di akun mana pun. Data simulasi bisa diimpor ulang dari Pengaturan Pengembang.
- Izin `INTERNET` ditambahkan ke manifest utama. Sebelumnya izin ini hanya ada di build debug, sehingga di APK release game web dan login tidak akan bisa terhubung.

## Kalau ada masalah

- **`flutterfire` diblokir Windows** (seperti `flutter test` dulu): isi `lib/firebase_options.dart` secara manual. Di Firebase Console → Project settings → Your apps → Add app → Android, isi package name `com.example.flutter_application_1`, lalu unduh `google-services.json`. Ambil nilainya dan ganti isi file dengan:

  ```dart
  import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

  class DefaultFirebaseOptions {
    static FirebaseOptions get currentPlatform => const FirebaseOptions(
          apiKey: '...',            // client[0].api_key[0].current_key
          appId: '...',             // client[0].client_info.mobilesdk_app_id
          messagingSenderId: '...', // project_info.project_number
          projectId: '...',         // project_info.project_id
          storageBucket: '...',     // project_info.storage_bucket
        );
  }
  ```

- **Build Gradle gagal setelah `flutterfire configure`** karena plugin `com.google.gms.google-services`: login tetap jalan tanpa plugin itu, karena konfigurasi dibaca dari `firebase_options.dart`. Hapus baris plugin tersebut dari `android/settings.gradle.kts` dan `android/app/build.gradle.kts`, lalu build ulang.
- **"Login email dan kata sandi belum diaktifkan"**: ulangi langkah 1.3.
- **"Tidak ada koneksi internet"**: masuk dan daftar butuh internet. Di emulator, pastikan emulator bisa membuka situs web.
