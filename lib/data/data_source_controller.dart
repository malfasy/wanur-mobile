import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/glove_provider.dart';
import 'glove_data_source.dart';
import 'demo_glove_source.dart';
import 'real_glove_source.dart';
import 'simulated_glove_source.dart';

/// Memilih sumber data aktif (glove nyata atau simulasi) dan menyimpan opsi
/// Pengaturan Pengembang. Layar membaca data dengan `scope` yang sama dengan
/// sumber aktif, jadi data simulasi tidak tercampur dengan data glove nyata.
class DataSourceController extends ChangeNotifier {
  static const _kMode = 'wanur_data_source';
  static const _kDevUnlocked = 'wanur_dev_unlocked';
  static const _kKeyCounter = 'wanur_use_key_counter';
  static const _kSimProfile = 'wanur_sim_profile';
  static const _kDemo = 'wanur_demo_mode';

  /// Fitur pengembang (mode simulasi, mode demo, halaman uji FR6, Pengaturan
  /// Pengembang) hanya ada di build debug dan profile. Di APK release semuanya
  /// mati dan aplikasi hanya memakai glove nyata.
  static const bool devFeatures = !kReleaseMode;

  final GloveProvider glove;
  late final RealGloveSource real = RealGloveSource(glove);
  final SimulatedGloveSource sim = SimulatedGloveSource();
  final DemoGloveSource demo = DemoGloveSource();

  bool _useSim = false;
  bool _useDemo = false;
  bool _devUnlocked = false;
  bool _useKeyCounter = false;
  int _simProfileId = 1;

  /// Naik setiap kali data logbook berubah (sesi/tes disimpan, impor, hapus),
  /// supaya layar yang terbuka memuat ulang.
  int dataVersion = 0;

  DataSourceController(this.glove) {
    glove.bindKeyStream(real.keyEvents);
  }

  bool get useSim => _useSim;

  /// Mode demo: glove virtual yang selalu tersambung, untuk merekam video.
  bool get useDemo => _useDemo;

  /// true bila sumber aktif bukan glove nyata (simulasi atau demo).
  bool get virtualGlove => _useSim || _useDemo;
  bool get devUnlocked => devFeatures && (kDebugMode || _devUnlocked);
  bool get useKeyCounter => devFeatures && _useKeyCounter;
  int get simProfileId => _simProfileId;
  GloveDataSource get current => _useSim ? sim : (_useDemo ? demo : real);

  /// Nilai kolom `source` di database untuk sumber aktif.
  String get scope => _useSim ? 'sim' : (_useDemo ? 'demo' : 'real');

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _useSim = devFeatures && (p.getBool(_kMode) ?? false);
    _useDemo = devFeatures && !_useSim && (p.getBool(_kDemo) ?? false);
    _devUnlocked = devFeatures && (p.getBool(_kDevUnlocked) ?? false);
    _useKeyCounter = devFeatures && (p.getBool(_kKeyCounter) ?? false);
    _simProfileId = p.getInt(_kSimProfile) ?? 1;
    _apply();
    notifyListeners();
  }

  void _apply() {
    if (_useSim) {
      sim.activate();
    } else {
      sim.deactivate();
    }
    if (_useDemo) {
      demo.activate();
    } else {
      demo.deactivate();
    }
    glove.bindKeyStream(current.keyEvents);
  }

  Future<void> setUseSim(bool v) async {
    if (!devFeatures) return;
    _useSim = v;
    if (v) _useDemo = false;
    _apply();
    dataVersion++;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kMode, _useSim);
    await p.setBool(_kDemo, _useDemo);
  }

  Future<void> setUseDemo(bool v) async {
    if (!devFeatures) return;
    _useDemo = v;
    if (v) _useSim = false;
    _apply();
    dataVersion++;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kMode, _useSim);
    await p.setBool(_kDemo, _useDemo);
  }

  Future<void> setDevUnlocked(bool v) async {
    _devUnlocked = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool(_kDevUnlocked, v);
  }

  Future<void> setUseKeyCounter(bool v) async {
    _useKeyCounter = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool(_kKeyCounter, v);
  }

  Future<void> setSimProfileId(int id) async {
    _simProfileId = id;
    notifyListeners();
    (await SharedPreferences.getInstance()).setInt(_kSimProfile, id);
  }

  void markDataChanged() {
    dataVersion++;
    notifyListeners();
  }

  @override
  void dispose() {
    sim.dispose();
    demo.dispose();
    super.dispose();
  }
}
