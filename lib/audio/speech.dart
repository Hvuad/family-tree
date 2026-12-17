import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads kinship terms aloud with the system text-to-speech.
///
/// Teochew and Hainanese readings are written in Thai script, so the Thai
/// voice pronounces them close to the real sound (no system has a Teochew or
/// Hainanese voice). Chinese characters are not spoken: a Mandarin voice
/// would give the wrong dialect.
class Speaker {
  Speaker._();
  static final instance = Speaker._();

  /// Turned off in tests. Also off on Linux, which flutter_tts doesn't support.
  static bool available = true;

  /// What was asked to be spoken, newest last (for tests).
  final List<String> history = [];

  /// The text being spoken now, or null.
  final speaking = ValueNotifier<String?>(null);

  FlutterTts? _tts;
  Timer? _fallbackStop;

  bool get _supported => available && (kIsWeb || defaultTargetPlatform != TargetPlatform.linux);

  Future<FlutterTts?> _engine() async {
    if (!_supported) return null;
    if (_tts != null) return _tts;
    try {
      final t = FlutterTts();
      await t.setLanguage('th-TH');
      await t.setSpeechRate(kIsWeb ? .8 : .42);
      await t.setPitch(1.05);
      t.setCompletionHandler(_done);
      t.setCancelHandler(_done);
      t.setErrorHandler((_) => _done());
      return _tts = t;
    } catch (_) {
      available = false;
      return null;
    }
  }

  void _done() {
    _fallbackStop?.cancel();
    speaking.value = null;
  }

  /// Text as it should be spoken: "ม๊า / อาบ๊อ" → "ม๊า, อาบ๊อ"; drops the
  /// "~" / "?" markers and "—".
  static String clean(String text) => text
      .replaceAll(RegExp(r'\s*/\s*'), ', ')
      .replaceAll(RegExp(r'[~?—]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Speaks [text]; tapping again while it plays stops it.
  Future<void> speak(String text) async {
    final say = clean(text);
    if (say.isEmpty) return;
    if (speaking.value == say) {
      await stop();
      return;
    }
    history.add(say);
    if (history.length > 50) history.removeAt(0);
    speaking.value = say;
    // Some platforms never report completion: clear the state anyway.
    _fallbackStop?.cancel();
    _fallbackStop = Timer(Duration(milliseconds: 1500 + say.length * 180), _done);
    final t = await _engine();
    if (t == null) return;
    try {
      await t.stop();
      await t.speak(say);
    } catch (_) {
      _done();
    }
  }

  Future<void> stop() async {
    _done();
    try {
      await _tts?.stop();
    } catch (_) {}
  }
}
