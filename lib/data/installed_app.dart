import 'package:oaks_legacy/data/installed_app_other.dart'
    if (dart.library.js_interop) 'package:oaks_legacy/data/installed_app_web.dart'
    as platform;

/// True when the app was opened from an iPhone's or iPad's home screen.
bool get isInstalledOnIos => platform.isInstalledOnIos;
