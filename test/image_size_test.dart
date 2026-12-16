import 'package:dahab_app/services/image_size.dart';
import 'package:dahab_app/services/media_picker.dart';
import 'package:flutter_test/flutter_test.dart';

/// Backend listing-photo-sizes: a listing photo is at least 800 px on its shorter
/// side. The app reads the size from the header and refuses a smaller photo at once.

List<int> png(int w, int h) => [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // signature
  0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, // IHDR
  w >> 24, (w >> 16) & 255, (w >> 8) & 255, w & 255,
  h >> 24, (h >> 16) & 255, (h >> 8) & 255, h & 255,
  8, 2, 0, 0, 0,
];

/// SOI, an APP1 segment (as phones write EXIF), then a baseline frame.
List<int> jpeg(int w, int h) => [
  0xFF, 0xD8,
  0xFF, 0xE1, 0, 6, 0x45, 0x78, 0x69, 0x66, // APP1 "Exif", length 6
  0xFF, 0xC0, 0, 17, 8, h >> 8, h & 255, w >> 8, w & 255, 3, ...List.filled(9, 0),
];

List<int> webpExtended(int w, int h) => [
  ...'RIFF'.codeUnits,
  0,
  0,
  0,
  0,
  ...'WEBP'.codeUnits,
  ...'VP8X'.codeUnits,
  10,
  0,
  0,
  0,
  0,
  0,
  0,
  0,
  (w - 1) & 255,
  ((w - 1) >> 8) & 255,
  ((w - 1) >> 16) & 255,
  (h - 1) & 255,
  ((h - 1) >> 8) & 255,
  ((h - 1) >> 16) & 255,
];

void main() {
  test('reads the size of a PNG, a JPEG after its EXIF block and an extended WebP', () {
    expect(imageSizeOf(png(1234, 567)), (width: 1234, height: 567));
    expect(imageSizeOf(jpeg(4032, 3024)), (width: 4032, height: 3024));
    expect(imageSizeOf(webpExtended(500, 900)), (width: 500, height: 900));
  });

  test('gives no size for anything else, or a cut-off header', () {
    expect(imageSizeOf('%PDF-1.4'.codeUnits), isNull);
    expect(imageSizeOf(jpeg(900, 900).sublist(0, 12)), isNull);
    expect(imageSizeOf(const []), isNull);
  });

  test('refuses a listing photo smaller than 800 px on its shorter side', () {
    expect(FilePickerMediaPicker.refusePhotoSize(MediaKind.photo, jpeg(500, 500)), FilePickerMediaPicker.photoTooSmall);
    expect(FilePickerMediaPicker.refusePhotoSize(MediaKind.photo, png(2000, 799)), FilePickerMediaPicker.photoTooSmall);
    expect(FilePickerMediaPicker.refusePhotoSize(MediaKind.photo, png(800, 800)), isNull);
    expect(FilePickerMediaPicker.refusePhotoSize(MediaKind.photo, jpeg(4032, 3024)), isNull);
  });

  test('lets an unreadable header through, and never measures other files', () {
    expect(FilePickerMediaPicker.refusePhotoSize(MediaKind.photo, const [1, 2, 3]), isNull);
    expect(FilePickerMediaPicker.refusePhotoSize(MediaKind.identity, png(300, 300)), isNull);
    expect(FilePickerMediaPicker.refusePhotoSize(MediaKind.invoice, png(300, 300)), isNull);
  });
}
