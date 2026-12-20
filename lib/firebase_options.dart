// Konfigurasi Firebase proyek `wanur-mobile` (diisi dari android/app/google-services.json).
// Bila nanti menjalankan `flutterfire configure`, file ini akan ditimpa dengan isi yang setara.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Firebase belum dikonfigurasi untuk web.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError('Firebase baru dikonfigurasi untuk Android.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAfTblRfSZmcDxm1goi9Qaxb_a1nGaxHIE',
    appId: '1:535223274374:android:b6ff914090bea8d539fa07',
    messagingSenderId: '535223274374',
    projectId: 'wanur-mobile',
    storageBucket: 'wanur-mobile.firebasestorage.app',
  );

  /// OAuth client ID tipe web (client_type 3 di google-services.json).
  /// Dipakai sebagai serverClientId untuk login Google.
  static const String googleWebClientId =
      '535223274374-lt9cvdbuc6nmu8csvk3150i14rhi6n15.apps.googleusercontent.com';
}
