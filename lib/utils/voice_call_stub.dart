class VoiceCall {
  static bool get supported => false;
  static bool get joined => false;
  static bool get signalingJoined => false;
  static String? get signalingError => null;
  static bool get muted => false;
  static bool get speaking => false;
  static double get level => 0.0;
  static bool get connected => false;
  static int get connectedPeerCount => 0;
  static int get mutedPeerCount => 0;
  static bool get turnAvailable => false;
  static List<String> get peers => const [];
  static String get peerStatusSummary => '';
  static void setSend(void Function(Map<String, dynamic> message) send) {}
  static void addListener(void Function() listener) {}
  static void removeListener(void Function() listener) {}
  static Future<void> join(String clientId) async {}
  static Future<bool> resync() async => false;
  static Future<void> leave() async {}
  static Future<void> toggleMute() async {}
  static Future<void> handleSignal(Map<String, dynamic> msg) async {}
}
