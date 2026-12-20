# Firebase: login email dan Google

Proyek Firebase: `wanur-mobile`. Aplikasi Android terdaftar dengan package name `wanur.mobile`.

## Yang sudah ada di kode

- `android/app/google-services.json` dari Firebase Console.
- `lib/firebase_options.dart` berisi konfigurasi yang sama (dipakai `Firebase.initializeApp`).
- Plugin Gradle `com.google.gms.google-services` 4.6.0 di `android/settings.gradle.kts` dan `android/app/build.gradle.kts`.
- `applicationId` diganti dari `com.example.flutter_application_1` menjadi `wanur.mobile` supaya cocok dengan Firebase. Namespace Kotlin tidak berubah.
- Paket Dart: `firebase_core`, `firebase_auth`, `google_sign_in`. Library Firebase Android (BoM, firebase-auth) ikut terpasang otomatis lewat plugin Flutter, jadi baris `implementation(platform("com.google.firebase:firebase-bom:..."))` dan `firebase-analytics` dari Console **tidak perlu** ditambahkan.

Karena `applicationId` berubah, HP akan menganggapnya aplikasi baru. Aplikasi lama (`com.example.flutter_application_1`) beserta datanya tetap ada sampai di-uninstall. Data simulasi bisa diimpor ulang dari Pengaturan Pengembang.

## Langkah di Firebase Console

### 1. Email dan kata sandi

**Build → Authentication → Sign-in method → Email/Password → Enable → Save.**

### 2. Google

**a. Ambil SHA-1 laptop.** Build debug dan release (`flutter build apk --release`) di proyek ini sama-sama ditandatangani dengan debug keystore laptopmu, jadi cukup satu SHA-1. Jalankan di PowerShell:

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```

Bila Android Studio terpasang di lokasi lain, atau `keytool` sudah ada di PATH, cukup:

```powershell
keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```

Cara lain, dari folder proyek: `cd android` lalu `.\gradlew signingReport`, cari baris `SHA1` pada variant `debug`.

Salin nilai di baris **SHA1:** (format `AB:CD:12:...`, 20 pasang huruf/angka).

**b. Daftarkan SHA-1.** **Project settings (ikon gerigi) → General → Your apps → aplikasi Android `wanur.mobile` → Add fingerprint →** tempel SHA-1 → **Save**.

**c. Aktifkan Google.** **Authentication → Sign-in method → Add new provider → Google → Enable**, pilih email dukungan proyek → **Save**.

**d. Unduh ulang `google-services.json`** dari Project settings → Your apps, lalu timpa `android/app/google-services.json`. File baru berisi OAuth client Android untuk SHA-1 tadi. `lib/firebase_options.dart` tidak perlu diubah.

## Menjalankan

```powershell
flutter clean
flutter pub get
flutter run
```

Setelah layar pembuka muncul layar **Selamat datang** dengan pilihan:
- **Masuk** atau **Belum punya akun? Daftar** (email dan kata sandi),
- **Masuk dengan Google**.

Akun yang berhasil masuk muncul di **Authentication → Users**.

## Catatan

- Tiap akun punya file database sendiri di HP (`wanur_<uid>.db`). Riwayat tidak ikut pindah bila login di HP lain.
- APK dari GitHub Actions ditandatangani keystore server, bukan laptopmu, jadi login Google tidak jalan di APK itu kecuali SHA-1 server juga didaftarkan. Untuk dibagikan, buat APK di laptop dengan `flutter build apk --release`.
- Login Google di emulator butuh system image "Google APIs" atau "Google Play" dan akun Google yang ditambahkan di emulator. Login email jalan di semua emulator.
- Pesan "Login Google gagal (...)": hampir selalu karena SHA-1 belum didaftarkan, `google-services.json` belum diunduh ulang, atau provider Google belum diaktifkan.
- Pesan "Metode login ini belum diaktifkan": ulangi langkah 1 atau 2c.
