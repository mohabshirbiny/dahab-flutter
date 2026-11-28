/// Non-web fallback (used by `flutter test` on the VM).
Future<bool> downloadText(String filename, String text) async => false;

/// Non-web fallback for a downloaded file (backend spec 016 PDFs).
Future<bool> downloadBytes(String filename, List<int> bytes, String mime) async => false;
