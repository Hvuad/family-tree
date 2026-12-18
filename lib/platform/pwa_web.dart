import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// The browser's install prompt, through `window.pwa` (web/index.html).
class Pwa {
  static JSObject? get _pwa => globalContext['pwa'] as JSObject?;

  static bool _ask(String name) {
    final p = _pwa;
    if (p == null) return false;
    return (p.callMethod<JSBoolean?>(name.toJS))?.toDart ?? false;
  }

  static bool get supported => _pwa != null;
  static bool get installed => _ask('installed');
  static bool get canInstall => _ask('canInstall');
  static bool get isIos => _ask('isIos');

  /// 'accepted', 'dismissed' or 'unavailable'.
  static Future<String> install() async {
    final p = _pwa;
    if (p == null) return 'unavailable';
    final r = await p.callMethod<JSPromise<JSString>>('install'.toJS).toDart;
    return r.toDart;
  }
}
