import 'package:url_launcher/url_launcher.dart';

import 'device_files.dart';

/// Phone version of [MediaTab] (Android, iOS).
///
/// An address (a public market file, a map link, `tel:`) opens in the app the
/// phone uses for it: the browser, Maps, the dialler. A file that needs the
/// customer's session is downloaded by the caller and handed to [show], which
/// opens it in a viewer.
class MediaTab {
  MediaTab._();

  /// Never null on a phone: there are no pop-ups to block.
  static MediaTab? open([Uri? url]) {
    if (url != null) _launch(url);
    return MediaTab._();
  }

  void show(List<int> bytes, String contentType) {
    _open(bytes, contentType);
  }

  void close() {}

  static Future<void> _launch(Uri url) async {
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      // No app for it (no dialler on a tablet, say): nothing to open.
    }
  }

  static Future<void> _open(List<int> bytes, String contentType) async {
    try {
      final file = await writeAppFile(fileNameFor(contentType), bytes);
      await openAppFile(file, contentType);
    } catch (_) {
      // Nothing the customer can do about it; the screen stays as it was.
    }
  }
}
