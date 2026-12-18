/// Not the web: there is nothing to install.
class Pwa {
  static bool get supported => false;
  static bool get installed => false;
  static bool get canInstall => false;
  static bool get isIos => false;

  /// 'accepted', 'dismissed' or 'unavailable'.
  static Future<String> install() async => 'unavailable';
}
