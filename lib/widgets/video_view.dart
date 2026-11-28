/// Plays a downloaded video inside the page (a listing's video on the piece page).
/// Web plays it in a `<video>`; a phone plays it with the platform's player.
library;

export 'video_view_stub.dart'
    if (dart.library.js_interop) 'video_view_web.dart'
    if (dart.library.io) 'video_view_io.dart';
