import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum Sfx { tap, pop, coin, correct, wrong, levelup, grow, whoosh, flip }

/// Fire-and-forget sound effects. A small pool lets sounds overlap.
class SfxPlayer {
  SfxPlayer._();
  static final instance = SfxPlayer._();

  bool enabled = true;

  /// Tests set this to false so no audio plugin is touched.
  static bool available = true;

  /// Every sound requested, newest last (for tests).
  final List<Sfx> history = [];

  late final _pool = List.generate(4, (_) => AudioPlayer());
  int _next = 0;

  Future<void> init() async {
    if (!available) return;
    for (final p in _pool) {
      try {
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setPlayerMode(PlayerMode.lowLatency);
      } catch (_) {}
    }
  }

  void play(Sfx s, {double volume = 0.8}) {
    if (!enabled) return;
    history.add(s);
    if (history.length > 50) history.removeAt(0);
    if (!available) return;
    final p = _pool[_next];
    _next = (_next + 1) % _pool.length;
    p.stop().then((_) => p.play(AssetSource('sfx/${s.name}.wav'), volume: volume)).catchError((Object e) {
      debugPrint('sfx ${s.name}: $e');
    });
  }
}

void sfx(Sfx s) => SfxPlayer.instance.play(s);
