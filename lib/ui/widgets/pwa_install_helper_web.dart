import 'dart:js_interop';
import 'dart:js_interop_unsafe';

JSObject? get _pwaBridge {
  final val = globalContext.getProperty('__baigorporPwa'.toJS);
  if (val.isUndefinedOrNull) return null;
  return val as JSObject;
}

bool _callBool(String methodName) {
  final bridge = _pwaBridge;
  if (bridge == null) return false;
  try {
    final res = bridge.callMethod(methodName.toJS);
    if (res.isUndefinedOrNull) return false;
    return (res as JSBoolean).toDart;
  } catch (_) {
    return false;
  }
}

bool isPwaStandalone() => _callBool('isStandalone');
bool isPwaInstalled() => _callBool('isInstalled');
bool canPromptPwaInstall() => _callBool('canPrompt');
bool isMobileIosSafariContext() => _callBool('isIos');
bool isMobileInAppBrowser() => _callBool('isInAppBrowser');

Future<String> triggerPwaInstallPrompt() async {
  final bridge = _pwaBridge;
  if (bridge == null) return 'unavailable';
  try {
    final promise = bridge.callMethod('promptInstall'.toJS) as JSPromise;
    final res = await promise.toDart;
    if (res.isUndefinedOrNull) return 'dismissed';
    return (res as JSString).toDart;
  } catch (_) {
    return 'unavailable';
  }
}

void subscribePwaInstallChange(void Function() onChange) {
  final bridge = _pwaBridge;
  if (bridge == null) return;
  try {
    bridge.callMethod('subscribe'.toJS, onChange.toJS);
  } catch (_) {
    // ignore
  }
}
