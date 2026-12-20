import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../data/data_source_controller.dart';
import '../data/sim_profile.dart';
import '../logic/session_recorder.dart';
import '../providers/glove_provider.dart';
import '../services/training_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';
import 'game_ad_watchdog.dart';

/// Layar latihan. Membuka game di WebView dan merekam sesi otomatis:
/// sesi mulai saat layar dibuka dan berakhir saat layar ditutup atau setelah
/// 120 s tanpa tekanan. Timer di layar baru berjalan sejak tekanan pertama
/// (saat mulai bermain), bukan sejak layar dibuka. Key event tetap diteruskan
/// ke game tanpa perubahan (lihat MainActivity.dispatchKeyEvent).
class GameWebViewScreen extends StatefulWidget {
  const GameWebViewScreen({super.key});

  /// Magic Tiles 3 langsung dari server GameDistribution. Halaman
  /// onlinegames.io/magic-tiles-3 hanya membungkus URL ini dalam iframe lintas
  /// domain, sehingga [kGameAdWatchdogJs] tidak bisa disuntikkan ke game.
  static const gameUrl = 'https://html5.gamedistribution.com/58deefb8f63943dcbc5093070b9b5777/';
  static const keyCounterAsset = 'assets/test/key_counter.html';

  @override
  State<GameWebViewScreen> createState() => _GameWebViewScreenState();
}

class _GameWebViewScreenState extends State<GameWebViewScreen> {
  late final WebViewController controller;
  late final SessionRecorder _recorder;
  late final DataSourceController _sources;
  late final bool _keyCounter;
  bool isLoading = true;
  String? _simKeymap;
  double? _simProgress;
  Timer? _clock;

  /// Mode demo: jari (pointer) yang sedang menekan layar -> huruf jalur game.
  final Map<int, String> _demoPointers = {};
  final GlobalKey _demoAreaKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _sources = context.read<DataSourceController>();
    final glove = context.read<GloveProvider>();
    final scope = _sources.scope;
    final profileId = _sources.useSim ? _sources.simProfileId : null;
    _keyCounter = _sources.useKeyCounter;

    _recorder = SessionRecorder(
      source: _sources.current,
      keymapProvider: () => _simKeymap ?? glove.keymapString,
      saver: (raw, ind) async {
        await TrainingRepository.instance.saveSession(raw, ind, source: scope, profileId: profileId);
        _sources.markDataChanged();
        debugPrint('[SessionRecorder] sesi tersimpan: ${ind.totalPresses} tekanan, '
            '${ind.activeMin.toStringAsFixed(2)} menit aktif, berakhir: ${ind.endReason}');
      },
    )..start();
    // Perbarui jam sesi di layar tiap detik.
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            // Sedini mungkin: SDK sudah memanggil opphb sekitar 1 s setelah halaman dibuka.
            _injectAdWatchdog();
            if (mounted) setState(() => isLoading = true);
          },
          onPageFinished: (_) {
            _injectAdWatchdog(); // cadangan; skrip hanya terpasang sekali per halaman
            if (mounted) setState(() => isLoading = false);
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Gagal memuat game: ${error.description}')),
            );
          },
        ),
      )
      ..setOnConsoleMessage((m) {
        if (m.message.startsWith('[WanurAd]')) debugPrint(m.message);
      });
    if (_keyCounter) {
      controller.loadFlutterAsset(GameWebViewScreen.keyCounterAsset);
    } else {
      controller.loadRequest(Uri.parse(GameWebViewScreen.gameUrl));
    }
  }

  void _injectAdWatchdog() {
    if (_keyCounter) return;
    controller.runJavaScript(kGameAdWatchdogJs).catchError((Object e) {
      debugPrint('[Game] gagal memasang penjaga iklan: $e');
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    if (_sources.useSim) _sources.sim.stopPlayback();
    // Sesi berakhir saat layar ditutup. Penyimpanan berjalan di latar.
    _recorder.stop().whenComplete(_recorder.dispose);
    super.dispose();
  }

  /// Mode demo: ketukan di layar latihan dipetakan ke 4 jalur (kiri ke kanan =
  /// telunjuk, tengah, manis, kelingking) lalu dikirim sebagai tekanan keypad.
  void _demoPointerDown(PointerDownEvent e) {
    final box = _demoAreaKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.width <= 0) return;
    final keymap = context.read<GloveProvider>().keymapString;
    if (keymap.length < 4) return;
    // Posisi dihitung dari koordinat layar (logis) terhadap area game, bukan dari
    // localPosition, supaya tidak terpengaruh cara platform view meneruskan sentuhan.
    final screen = MediaQuery.of(context);
    var global = e.position;
    if (global.dx > screen.size.width + 1 || global.dy > screen.size.height + 1) {
      global = global / screen.devicePixelRatio; // posisi terlapor dalam piksel fisik
    }
    final x = box.globalToLocal(global).dx;
    final lane = (x / box.size.width * 4).floor().clamp(0, 3);
    final char = keymap[lane];
    debugPrint('[Demo] ketuk x=${x.toStringAsFixed(0)} dari ${box.size.width.toStringAsFixed(0)} '
        '(pos=${e.position.dx.toStringAsFixed(0)}, local=${e.localPosition.dx.toStringAsFixed(0)}) -> jalur ${lane + 1} ($char)');
    _demoPointers[e.pointer] = char;
    _sources.demo.tap(char, down: true);
  }

  void _demoPointerUp(PointerEvent e) {
    final char = _demoPointers.remove(e.pointer);
    if (char != null) _sources.demo.tap(char, down: false);
  }

  Future<void> _playSim() async {
    final choice = await showModalBottomSheet<(int, double)>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => _SimPlaySheet(profileId: _sources.simProfileId),
    );
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final profile = await SimProfile.loadAsset(SimProfile.assetName(_sources.simProfileId));
    final candidates = profile.sessions.where((s) => s.keys.isNotEmpty).toList();
    if (candidates.isEmpty) return;
    final s = candidates[choice.$1 < candidates.length ? choice.$1 : candidates.length - 1];
    _simKeymap = s.keymap;
    setState(() => _simProgress = 0);
    messenger.showSnackBar(SnackBar(
        content: Text('Memutar sesi ${Fmt.dayDate(DateTime.fromMillisecondsSinceEpoch(s.openMs))} '
            'dengan kecepatan ${choice.$2.toStringAsFixed(0)}x')));
    await _sources.sim.playSession(s, speed: choice.$2, onProgress: (p) {
      if (mounted && (p - (_simProgress ?? 0)).abs() > 0.01) setState(() => _simProgress = p);
    });
    if (mounted) setState(() => _simProgress = null);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: RoundIconButton(Icons.close_rounded,
                tooltip: 'Selesai latihan', onTap: () => Navigator.pop(context)),
          ),
        ),
        title: Column(children: [
          Text(_keyCounter ? 'Penghitung tombol (uji FR6)' : 'Latihan jari'),
          const Text('Sesi direkam otomatis',
              style: TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w500)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: RoundIconButton(Icons.refresh_rounded, tooltip: 'Muat ulang', onTap: controller.reload),
          ),
        ],
      ),
      body: Column(children: [
        ValueListenableBuilder<LiveSessionStatus>(
          valueListenable: _recorder.status,
          builder: (context, st, _) => _SessionStrip(status: st, simProgress: _simProgress),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Stack(children: [
              if (_sources.useDemo)
                Listener(
                  key: _demoAreaKey,
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: _demoPointerDown,
                  onPointerUp: _demoPointerUp,
                  onPointerCancel: _demoPointerUp,
                  child: WebViewWidget(controller: controller),
                )
              else
                WebViewWidget(controller: controller),
              if (isLoading)
                const Center(child: CircularProgressIndicator(color: AppColors.accent)),
            ]),
          ),
        ),
      ]),
      floatingActionButton: _sources.useSim && _simProgress == null
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.dark,
              foregroundColor: Colors.white,
              onPressed: _playSim,
              icon: const Icon(Icons.play_circle_outline_rounded),
              label: const Text('Putar sesi simulasi'),
            )
          : null,
    );
  }
}

class _SessionStrip extends StatelessWidget {
  final LiveSessionStatus status;
  final double? simProgress;
  const _SessionStrip({required this.status, this.simProgress});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final playing = status.active && status.firstPressMs != null;
    final elapsed = playing ? now - status.firstPressMs! : 0;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: AppColors.dark, borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: playing ? AppColors.accent : Colors.white24,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            playing
                ? 'Merekam · ${Fmt.clock(elapsed)} · ${status.presses} tekanan'
                : status.active
                    ? 'Siap · timer mulai saat kamu mulai bermain'
                    : 'Menunggu tekanan · sesi baru dimulai saat tombol ditekan',
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        if (simProgress != null)
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              value: simProgress,
              strokeWidth: 3,
              color: AppColors.lime,
              backgroundColor: Colors.white12,
            ),
          )
        else if (status.savedCount > 0)
          Tag('${status.savedCount} tersimpan', bg: Colors.white12, fg: Colors.white70),
      ]),
    );
  }
}

class _SimPlaySheet extends StatefulWidget {
  final int profileId;
  const _SimPlaySheet({required this.profileId});

  @override
  State<_SimPlaySheet> createState() => _SimPlaySheetState();
}

class _SimPlaySheetState extends State<_SimPlaySheet> {
  double _speed = 1;
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Putar sesi simulasi', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Profil ${widget.profileId} · ${kSimProfileNames[widget.profileId] ?? ''}',
              style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 18),
          const MicroLabel('Sesi ke-'),
          const SizedBox(height: 8),
          Segmented<int>(
            items: const [(0, '1'), (1, '2'), (2, '3'), (3, '4')],
            value: _index,
            onChanged: (v) => setState(() => _index = v),
          ),
          const SizedBox(height: 16),
          const MicroLabel('Kecepatan'),
          const SizedBox(height: 8),
          Segmented<double>(
            items: const [(1.0, '1x (waktu nyata)'), (5.0, '5x'), (20.0, '20x')],
            value: _speed,
            onChanged: (v) => setState(() => _speed = v),
          ),
          const SizedBox(height: 10),
          const Text(
            'Event diberi timestamp waktu sekarang, jadi pada kecepatan > 1x durasi yang tercatat ikut lebih pendek. '
            'Untuk impor data dengan timestamp asli, pakai Pengaturan Pengembang.',
            style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          PillButton(label: 'Putar', onPressed: () => Navigator.pop(context, (_index, _speed))),
        ]),
      ),
    );
  }
}
