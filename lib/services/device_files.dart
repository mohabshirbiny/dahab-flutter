import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Phone side of opening a file the backend sent (Android, iOS): the bytes are
/// written to the app's own folder and handed to an app that can show them
/// (a PDF viewer, the gallery, a video player). Nothing needs a permission:
/// the folder is the app's, and the viewer gets read access to this one file.

/// Writes [bytes] under the app's cache folder and returns the file.
Future<File> writeAppFile(String filename, List<int> bytes, {bool keep = false}) async {
  final base = keep ? await getApplicationDocumentsDirectory() : await getTemporaryDirectory();
  final dir = Directory('${base.path}${Platform.pathSeparator}dahab');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  final file = File('${dir.path}${Platform.pathSeparator}${_safeName(filename)}');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

/// Opens [file] in another app. False when no app on the phone can show it.
Future<bool> openAppFile(File file, String contentType) async {
  final result = await OpenFilex.open(file.path, type: contentType.split(';').first.trim());
  return result.type == ResultType.done;
}

/// A file name for [contentType] when the caller has none.
String fileNameFor(String contentType) {
  final type = contentType.split(';').first.trim().toLowerCase();
  final ext = switch (type) {
    'application/pdf' => 'pdf',
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    'image/heic' => 'heic',
    'video/mp4' => 'mp4',
    'video/quicktime' => 'mov',
    'video/webm' => 'webm',
    _ => 'bin',
  };
  return 'file-${DateTime.now().millisecondsSinceEpoch}.$ext';
}

String _safeName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  return cleaned.isEmpty ? 'file' : cleaned;
}
