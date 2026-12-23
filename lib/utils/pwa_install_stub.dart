class PwaInstall {
  static bool get supported => false;
  static bool get canInstall => false;
  static bool get isIosInstall => false;
  static bool get installed => false;
  static Future<bool> promptInstall() async => false;
  static void addListener(void Function() listener) {}
  static void removeListener(void Function() listener) {}
}
