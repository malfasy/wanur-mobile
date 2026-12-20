import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Masuk dan daftar akun (email dan kata sandi, atau akun Google; Firebase Authentication).
/// Sesudah berhasil, AuthGate otomatis membuka Beranda untuk akun tersebut.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_register && _name.text.trim().isEmpty) return 'Isi nama kamu.';
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) return 'Isi email yang valid.';
    if (_password.text.length < 6) return 'Kata sandi minimal 6 karakter.';
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final problem = _validate();
    if (problem != null) {
      setState(() {
        _error = problem;
        _info = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      if (_register) {
        await AuthService.instance.register(name: _name.text, email: _email.text, password: _password.text);
      } else {
        await AuthService.instance.signIn(_email.text, _password.text);
      }
      // Tidak perlu navigasi: AuthGate mendengar perubahan login.
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _error = 'Isi email dulu, lalu ketuk "Lupa kata sandi?" lagi.';
        _info = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await AuthService.instance.sendPasswordReset(email);
      if (mounted) setState(() => _info = 'Tautan untuk mengganti kata sandi sudah dikirim ke $email.');
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await AuthService.instance.signInWithGoogle();
      // Berhasil: AuthGate pindah ke Beranda. Dibatalkan: tetap di layar ini.
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20, color: AppColors.muted),
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.6),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image.asset('assets/logo_aja.png', height: 52),
                    const SizedBox(height: 20),
                    MicroLabel(_register ? 'AKUN BARU' : 'MASUK'),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: _register ? 'Buat' : 'Selamat', style: const TextStyle(color: AppColors.ink)),
                        TextSpan(
                            text: _register ? ' akun.' : ' datang.',
                            style: const TextStyle(color: AppColors.accentDeep)),
                      ]),
                      style: AppText.title,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Setiap akun punya riwayat latihan, tes genggam, dan progres sendiri.',
                      style: AppText.bodyText,
                    ),
                    const SizedBox(height: 22),
                    if (_register) ...[
                      TextField(
                        controller: _name,
                        enabled: !_busy,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        decoration: _decoration('Nama', Icons.person_outline_rounded),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _email,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: _decoration('Email', Icons.mail_outline_rounded),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: _hidePassword,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                      decoration: _decoration(
                        'Kata sandi',
                        Icons.lock_outline_rounded,
                        suffix: IconButton(
                          tooltip: _hidePassword ? 'Tampilkan' : 'Sembunyikan',
                          icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              size: 20, color: AppColors.muted),
                          onPressed: () => setState(() => _hidePassword = !_hidePassword),
                        ),
                      ),
                    ),
                    if (!_register)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _busy ? null : _resetPassword,
                          child: const Text('Lupa kata sandi?'),
                        ),
                      )
                    else
                      const SizedBox(height: 16),
                    if (_error != null) ...[
                      Callout.warning(title: _error!),
                      const SizedBox(height: 12),
                    ],
                    if (_info != null) ...[
                      Callout(title: _info!),
                      const SizedBox(height: 12),
                    ],
                    PillButton(
                      label: _busy ? 'Memproses…' : (_register ? 'Daftar' : 'Masuk'),
                      icon: _register ? Icons.person_add_alt_1_rounded : Icons.login_rounded,
                      dark: true,
                      onPressed: _busy ? null : _submit,
                    ),
                    const SizedBox(height: 14),
                    const Row(children: [
                      Expanded(child: Divider(color: AppColors.line)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text('atau', style: AppText.small),
                      ),
                      Expanded(child: Divider(color: AppColors.line)),
                    ]),
                    const SizedBox(height: 14),
                    PillButton(
                      label: 'Masuk dengan Google',
                      icon: Icons.g_mobiledata_rounded,
                      outlined: true,
                      onPressed: _busy ? null : _google,
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _register = !_register;
                                  _error = null;
                                  _info = null;
                                }),
                        child: Text(_register ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Masuk dan daftar memerlukan internet. Sesudah masuk, logbook dan dashboard tetap bisa dipakai tanpa internet.',
                      style: AppText.small,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
