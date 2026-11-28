/// Opens a listing's video, certificate or invoice: a new browser tab on web,
/// the phone's own app (viewer, browser, Maps, dialler) on Android and iOS.
library;

export 'media_tab_stub.dart'
    if (dart.library.js_interop) 'media_tab_web.dart'
    if (dart.library.io) 'media_tab_io.dart';
