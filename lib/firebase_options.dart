// File sementara. Jalankan `flutterfire configure` di folder proyek: perintah itu
// MENIMPA file ini dengan konfigurasi proyek Firebase kamu.
//
// Selama file ini belum ditimpa, Firebase tidak bisa diinisialisasi dan aplikasi
// berjalan seperti sebelumnya tanpa layar login (lihat AuthService.init).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Firebase belum dikonfigurasi. Jalankan `flutterfire configure` (lihat docs/FIREBASE_SETUP.md).',
    );
  }
}
