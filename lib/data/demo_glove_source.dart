import 'dart:async';
import 'dart:math';

import 'glove_data_source.dart';

/// Glove virtual untuk merekam video demo tanpa perangkat.
///
/// - Tekanan keypad berasal dari keyboard sungguhan (keyboard laptop di emulator,
///   atau keyboard Bluetooth/USB di HP) lewat EventChannel yang sama dengan glove,
///   ditambah ketukan pada jalur game di layar latihan ([tap]).
/// - Gaya genggam disintesis: bacaan diam sekitar 0,3 kg*, naik sesaat setiap ada
///   tekanan, dan naik penuh saat layar Tes Genggam berada di fase "Genggam kuat".
/// - Status koneksi selalu tersambung.
///
/// Hanya tersedia di build debug/profile (lihat DataSourceController.devFeatures).
/// Data yang direkam disimpan dengan source = 'demo', terpisah dari data glove nyata.
class DemoGloveSource extends GloveDataSource {
  final _keys = StreamController<KeyPress>.broadcast();
  final _force = StreamController<ForceSample>.broadcast();
  final _conn = StreamController<bool>.broadcast();
  final _rng = Random(11);

  StreamSubscription<KeyPress>? _keyboard;
  Timer? _timer;
  bool _gripping = false;
  int _gripStartMs = 0;
  double _gripPeakRaw = 12000;
  double _pulseRaw = 0;

  @override
  String get id => 'demo';

  @override
  Stream<KeyPress> get keyEvents => _keys.stream;

  @override
  Stream<ForceSample> get forceSamples => _force.stream;

  @override
  Stream<bool> get connectionState => _conn.stream;

  @override
  bool get isConnected => true;

  void activate() {
    _keyboard ??= KeyEventChannel.stream.listen(_onKey);
    _timer ??= Timer.periodic(const Duration(milliseconds: 500), (_) => _emit());
  }

  void deactivate() {
    _keyboard?.cancel();
    _keyboard = null;
    _timer?.cancel();
    _timer = null;
    _gripping = false;
    _pulseRaw = 0;
  }

  void _onKey(KeyPress k) {
    if (_keys.isClosed) return;
    _keys.add(k);
    if (k.isDown && k.char.isNotEmpty) {
      _pulseRaw = min(_pulseRaw + 2500 + _rng.nextDouble() * 2500, 9000);
    }
  }

  /// Tekanan dari ketukan layar pada jalur game ([char] = huruf jari pada keymap).
  void tap(String char, {required bool down}) {
    _onKey(KeyPress(char: char, isDown: down, tMs: DateTime.now().millisecondsSinceEpoch));
  }

  @override
  void hintGripPhase(bool gripping) {
    if (gripping && !_gripping) {
      _gripStartMs = DateTime.now().millisecondsSinceEpoch;
      _gripPeakRaw = 10000 + _rng.nextDouble() * 5000;
    }
    _gripping = gripping;
  }

  void _emit() {
    if (_force.isClosed) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    var v = 300 + _rng.nextDouble() * 50 - 25 + _pulseRaw;
    if (_gripping) {
      final x = ((now - _gripStartMs) / 5000).clamp(0.0, 1.0).toDouble();
      v += _gripPeakRaw * pow(sin(pi * min(1.0, x * 1.15)), 0.6) + _rng.nextDouble() * 80 - 40;
    }
    _pulseRaw *= 0.5;
    _force.add(ForceSample(raw: v.round(), tMs: now));
  }

  void dispose() {
    deactivate();
    _keys.close();
    _force.close();
    _conn.close();
  }
}
