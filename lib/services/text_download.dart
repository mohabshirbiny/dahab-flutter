/// Saves a file: the browser downloads it on web; a phone keeps it and opens
/// it in a viewer.
library;

export 'text_download_stub.dart'
    if (dart.library.js_interop) 'text_download_web.dart'
    if (dart.library.io) 'text_download_io.dart';
