import 'package:web/web.dart' as web;

String? readStoredValue(String key) {
  try {
    return web.window.localStorage.getItem(key);
  } catch (_) {
    return null;
  }
}

void writeStoredValue(String key, String value) {
  try {
    web.window.localStorage.setItem(key, value);
  } catch (_) {
    // Ignore storage quota/privacy-mode errors.
  }
}
