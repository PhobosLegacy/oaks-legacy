import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Only Safari's engine on iOS has `navigator.standalone`.
bool get isInstalledOnIos {
  final standalone =
      (web.window.navigator as JSObject).getProperty<JSAny?>('standalone'.toJS);
  return standalone.isA<JSBoolean>() && (standalone as JSBoolean).toDart;
}
