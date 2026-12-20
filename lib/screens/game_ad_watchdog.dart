/// Skrip yang disuntikkan ke halaman game (saat halaman mulai dan selesai
/// dimuat; skrip menjaga dirinya supaya hanya terpasang sekali per halaman).
///
/// Dua masalah SDK iklan GameDistribution di WebView yang membuat game lama
/// atau gagal dimuat setelah "Play Now":
///
/// 1. Sebelum iklan pertama, SDK menunggu `fetch` ke pub.headerlift.com/opphb.
///    Isi jawabannya tidak dibaca, tapi di sebagian jaringan request ini
///    menggantung 75 sampai 110 s. Setelah 4 s request ini dianggap sudah
///    dijawab, jadi alur iklan berjalan seperti biasa. (Dibuat gagal malah
///    membuat SDK mengira ada ad blocker.)
/// 2. Penyedia AdSense (`adsbygoogle.push({type, adBreakDone})`) bisa tidak
///    pernah memanggil `adBreakDone`, sehingga game menunggu selamanya. Bila
///    dalam 5 s tidak ada jawaban dan tidak ada iframe iklan besar yang tampil,
///    `adBreakDone` dipanggil dengan status 'timeout'. Ini meniru timeout 5 s
///    bawaan SDK (`adsenseTimeout`) yang tidak aktif untuk game ini. Iklan yang
///    benar-benar tampil ditunggu sampai 90 s.
///
/// Pesan log diawali `[WanurAd]` dan diteruskan ke debugPrint.
const String kGameAdWatchdogJs = r'''
(function () {
  if (window.__wanurAdWatchdog) return;
  window.__wanurAdWatchdog = true;
  var TIMEOUT_MS = 5000;
  var MAX_WAIT_MS = 90000;

  // Request yang hanya ditunggu SDK (isinya tidak dibaca) tapi bisa menggantung
  // sangat lama di sebagian jaringan. Setelah 4 s dianggap sudah dijawab.
  var SLOW_URLS = [/^https:\/\/pub\.headerlift\.com\/opphb/];
  var SLOW_MS = 4000;
  var origFetch = window.fetch;
  if (typeof origFetch === 'function') {
    window.fetch = function (input) {
      var url = typeof input === 'string' ? input : (input && input.url) || '';
      var p = origFetch.apply(window, arguments);
      if (!SLOW_URLS.some(function (re) { return re.test(url); })) return p;
      var answered = false;
      p.then(function () { answered = true; }, function () { answered = true; });
      return Promise.race([p, new Promise(function (resolve) {
        setTimeout(function () {
          if (answered) return;
          console.log('[WanurAd] ' + url.split('?')[0] + ' tidak menjawab dalam ' + SLOW_MS + ' ms, dilewati');
          resolve(new Response('', { status: 200 }));
        }, SLOW_MS);
      })]);
    };
  }

  function adVisible() {
    var vw = window.innerWidth, vh = window.innerHeight;
    var frames = document.getElementsByTagName('iframe');
    for (var i = 0; i < frames.length; i++) {
      var r = frames[i].getBoundingClientRect();
      var st = window.getComputedStyle(frames[i]);
      if (st.display !== 'none' && st.visibility !== 'hidden' && Number(st.opacity) > 0 &&
          r.width >= vw * 0.5 && r.height >= vh * 0.5) return true;
    }
    return false;
  }

  function wrap(cfg) {
    if (!cfg || typeof cfg !== 'object' || typeof cfg.adBreakDone !== 'function' || cfg.__wanur) return cfg;
    cfg.__wanur = true;
    var settled = false, timedOut = false, t0 = Date.now();
    ['beforeAd', 'afterAd', 'beforeReward', 'adDismissed', 'adViewed'].forEach(function (k) {
      var fn = cfg[k];
      if (typeof fn !== 'function') return;
      cfg[k] = function () {
        if (timedOut) return;
        if (k === 'beforeAd' || k === 'beforeReward') settled = true;
        return fn.apply(this, arguments);
      };
    });
    var done = cfg.adBreakDone;
    cfg.adBreakDone = function () {
      if (timedOut) return;
      settled = true;
      return done.apply(this, arguments);
    };
    function check() {
      if (settled) return;
      if (adVisible() && Date.now() - t0 < MAX_WAIT_MS) {
        setTimeout(check, TIMEOUT_MS);
        return;
      }
      timedOut = true;
      console.log('[WanurAd] iklan tidak merespons dalam ' + (Date.now() - t0) + ' ms, game dilanjutkan');
      done({ breakType: cfg.type, breakName: cfg.name || '', breakFormat: 'interstitial', breakStatus: 'timeout' });
    }
    setTimeout(check, TIMEOUT_MS);
    return cfg;
  }

  function guard(q) {
    if (!q || (typeof q !== 'object' && typeof q !== 'function') || q.__wanurGuard) return q;
    return new Proxy(q, {
      get: function (t, k) {
        if (k === '__wanurGuard') return true;
        if (k === 'push') {
          return function () {
            var args = Array.prototype.map.call(arguments, wrap);
            return t.push.apply(t, args);
          };
        }
        return Reflect.get(t, k);
      }
    });
  }

  var current = guard(window.adsbygoogle);
  Object.defineProperty(window, 'adsbygoogle', {
    configurable: true,
    get: function () { return current; },
    set: function (v) { current = guard(v); }
  });
})();
''';
