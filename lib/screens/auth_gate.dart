import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/data_source_controller.dart';
import '../services/auth_service.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';
import 'home_screen.dart';
import 'login_screen.dart';

/// Menentukan layar pertama sesudah layar pembuka:
/// belum masuk -> LoginScreen; sudah masuk -> buka database akun itu -> HomeScreen.
/// Bila Firebase belum dikonfigurasi, langsung ke HomeScreen (tanpa login).
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Stream<User?>? _users;
  String? _openedUid;
  Future<void>? _opening;

  @override
  void initState() {
    super.initState();
    if (AuthService.instance.isAvailable) _users = AuthService.instance.userChanges();
  }

  Future<void> _open(String uid) {
    if (_opening != null && _openedUid == uid) return _opening!;
    _openedUid = uid;
    _opening = _switchTo(uid);
    return _opening!;
  }

  Future<void> _switchTo(String uid) async {
    await DatabaseHelper.instance.useUser(uid);
    if (!mounted) return;
    // Layar yang sudah memuat data akan memuat ulang dari database akun ini.
    context.read<DataSourceController>().markDataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;
    if (!auth.isAvailable) return const HomeScreen();
    return StreamBuilder<User?>(
      stream: _users,
      initialData: auth.currentUser,
      builder: (context, snap) {
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return FutureBuilder<void>(
          future: _open(user.uid),
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const AppScaffold(
                body: Center(child: CircularProgressIndicator(color: AppColors.accent)),
              );
            }
            if (s.hasError) {
              return AppScaffold(
                body: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(child: Callout.warning(title: 'Gagal membuka data akun', body: '${s.error}')),
                ),
              );
            }
            return HomeScreen(key: ValueKey(user.uid));
          },
        );
      },
    );
  }
}

/// Lembar akun: nama, email, dan tombol keluar.
Future<void> showAccountSheet(BuildContext context) {
  final auth = AuthService.instance;
  final user = auth.currentUser;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const MicroLabel('AKUN'),
            const SizedBox(height: 8),
            Text(auth.displayName ?? '–', style: AppText.cardTitle.copyWith(fontSize: 19)),
            if (user?.email != null) ...[
              const SizedBox(height: 2),
              Text(user!.email!, style: AppText.small),
            ],
            const SizedBox(height: 14),
            const Text(
              'Riwayat latihan, tes genggam, dan target mingguan akun ini disimpan di HP ini dan terpisah dari akun lain.',
              style: AppText.bodyText,
            ),
            const SizedBox(height: 18),
            PillButton(
              label: 'Keluar',
              icon: Icons.logout_rounded,
              outlined: true,
              onPressed: () async {
                Navigator.pop(ctx);
                await auth.signOut();
                if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
              },
            ),
          ],
        ),
      ),
    ),
  );
}
