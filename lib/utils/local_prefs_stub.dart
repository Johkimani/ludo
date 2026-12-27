class LocalPrefs {
  static final Map<String, String> _memory = {};

  static String? getString(String key) => _memory[key];
  static void setString(String key, String value) {
    _memory[key] = value;
  }
}
