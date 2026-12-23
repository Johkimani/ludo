import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

class PwaInstall {
  static final List<void Function()> _listeners = <void Function()>[];
  static bool _listening = false;

  static JSObject? get _api {
    final JSAny? value = web.window.getProperty('ludoPwa'.toJS);
    if (value == null || value.isUndefinedOrNull) return null;
    return value as JSObject;
  }

  static bool _bool(String name) {
    final JSAny? value = _api?.getProperty(name.toJS);
    if (value == null || value.isUndefinedOrNull) return false;
    return (value as JSBoolean).toDart;
  }

  static bool get supported => true;
  static bool get canInstall => _bool('canInstall');
  static bool get isIosInstall => _bool('isIosInstall');
  static bool get installed => _bool('installed');

  static Future<bool> promptInstall() async {
    final JSAny? fn = _api?.getProperty('promptInstall'.toJS);
    if (fn == null || fn.isUndefinedOrNull) return false;
    final JSFunction callable = fn as JSFunction;
    final JSAny? result = callable.callAsFunction(_api);
    if (result == null || result.isUndefinedOrNull) return false;
    final JSPromise<JSBoolean> promise = result as JSPromise<JSBoolean>;
    final JSBoolean value = await promise.toDart;
    return value.toDart;
  }

  static void _notify(JSAny _) {
    for (final void Function() listener in List<void Function()>.of(_listeners)) {
      listener();
    }
  }

  static void addListener(void Function() listener) {
    _listeners.add(listener);
    if (_listening) return;
    _listening = true;
    web.window.addEventListener('ludo-pwa-changed', _notify.toJS);
  }

  static void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }
}
