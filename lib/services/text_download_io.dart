import 'dart:convert';

import 'device_files.dart';

/// Phone version (Android, iOS): the file is kept in the app's documents
/// folder and opened in a viewer, from which the customer can save or share it.
Future<bool> downloadText(String filename, String text) async {
  try {
    final file = await writeAppFile(filename, utf8.encode(text), keep: true);
    return await openAppFile(file, 'text/plain');
  } catch (_) {
    return false;
  }
}

/// Phone version of saving a file the backend sent (a statement, invoice or credit note PDF).
Future<bool> downloadBytes(String filename, List<int> bytes, String mime) async {
  try {
    final file = await writeAppFile(filename, bytes, keep: true);
    return await openAppFile(file, mime);
  } catch (_) {
    return false;
  }
}
