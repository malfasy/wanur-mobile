import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Login per pengguna dengan Firebase Authentication (email dan kata sandi).
///
/// Data latihan tetap disimpan di HP (SQLite), tetapi tiap akun memakai file
/// database sendiri (lihat DatabaseHelper.useUser), sehingga riwayat dan progres
/// satu pengguna tidak tercampur dengan pengguna lain di HP yang sama.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  bool _ready = false;

  /// false bila Firebase belum dikonfigurasi (`flutterfire configure` belum
  /// dijalankan). Aplikasi lalu berjalan tanpa login seperti versi sebelumnya.
  bool get isAvailable => _ready;

  Future<void> init() async {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      _ready = true;
    } catch (e) {
      _ready = false;
      debugPrint('[Auth] Firebase belum siap, aplikasi berjalan tanpa login: $e');
    }
  }

  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Berubah saat masuk, keluar, dan saat profil (nama) diperbarui.
  Stream<User?> userChanges() => _auth.userChanges();

  User? get currentUser => _ready ? _auth.currentUser : null;

  /// Nama tampilan; email bila nama kosong.
  String? get displayName {
    final u = currentUser;
    if (u == null) return null;
    final n = u.displayName?.trim();
    if (n != null && n.isNotEmpty) return n;
    return u.email;
  }

  /// Kata pertama dari nama, untuk sapaan di Beranda.
  String? get firstName {
    final n = currentUser?.displayName?.trim();
    if (n == null || n.isEmpty) return null;
    return n.split(RegExp(r'\s+')).first;
  }

  /// Label pengguna untuk ringkasan terapis, misalnya "Malfa (malfa@contoh.com)".
  String? get patientLabel {
    final u = currentUser;
    if (u == null) return null;
    final n = u.displayName?.trim();
    final e = u.email;
    if (n != null && n.isNotEmpty && e != null) return '$n ($e)';
    return (n != null && n.isNotEmpty) ? n : e;
  }

  Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> register({required String name, required String email, required String password}) async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    await cred.user?.updateDisplayName(name.trim());
    await cred.user?.reload();
  }

  Future<void> sendPasswordReset(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _auth.signOut();

  /// Pesan kesalahan dalam bahasa Indonesia.
  static String message(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'Format email tidak valid.';
        case 'user-disabled':
          return 'Akun ini dinonaktifkan.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
        case 'INVALID_LOGIN_CREDENTIALS':
          return 'Email atau kata sandi salah.';
        case 'email-already-in-use':
          return 'Email ini sudah terdaftar. Silakan masuk.';
        case 'weak-password':
          return 'Kata sandi terlalu lemah. Pakai minimal 6 karakter.';
        case 'too-many-requests':
          return 'Terlalu banyak percobaan. Coba lagi beberapa menit lagi.';
        case 'network-request-failed':
          return 'Tidak ada koneksi internet. Masuk dan daftar memerlukan internet.';
        case 'operation-not-allowed':
          return 'Login email dan kata sandi belum diaktifkan di Firebase Console.';
      }
      return e.message ?? 'Terjadi kesalahan (${e.code}).';
    }
    return 'Terjadi kesalahan: $e';
  }
}
