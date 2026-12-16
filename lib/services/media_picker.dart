import 'package:file_picker/file_picker.dart';

import 'api/api_client.dart' show UploadFile;
import 'image_size.dart';

/// What a listing file is for. The limits mirror the backend's
/// (`config/dahab-listings.php`, spec 010), which re-checks every upload.
enum MediaKind {
  photo('listing_photo', ['jpg', 'jpeg', 'png', 'webp'], 8),
  video('listing_video', ['mp4', 'mov', 'webm'], 50),
  invoice('listing_invoice', ['jpg', 'jpeg', 'png', 'webp', 'pdf'], 8),
  certificate('stone_certificate', ['jpg', 'jpeg', 'png', 'webp', 'pdf'], 8),

  /// Spec 014: a photo with a report, and the ID of the person collecting.
  disputePhoto('dispute_photo', ['jpg', 'jpeg', 'png', 'webp'], 8),
  proxyId('proxy_id', ['jpg', 'jpeg', 'png', 'webp'], 8),

  /// Backend testing fixes: a photo of the customer's own ID, sent again
  /// (`dahab-identity.allowed_mimes`, `max_upload_kb` 8192).
  identity('identity', ['jpg', 'jpeg', 'png', 'webp'], 8),

  /// Spec 009: the proof of a wallet top-up (required since the testing notes of 2026-10-21).
  topupReceipt('topup_receipt', ['jpg', 'jpeg', 'png', 'webp', 'pdf'], 8);

  const MediaKind(this.purpose, this.extensions, this.maxMegabytes);

  /// The shortest side a listing photo may have, in pixels. Mirrors the backend's
  /// `dahab-listings.photo_min_side_px`, which refuses smaller ones on upload.
  static const photoMinSide = 800;

  /// The `purpose` of `POST /customer/me/uploads`.
  final String purpose;
  final List<String> extensions;
  final int maxMegabytes;
}

/// The outcome of asking the customer for a file: the file, or why not.
class PickedMedia {
  const PickedMedia.file(UploadFile this.file) : error = null;
  const PickedMedia.refused(String this.error) : file = null;

  final UploadFile? file;

  /// An English sentence to show (translated by the caller).
  final String? error;
}

/// Asks the customer for a file. An interface so widget tests can hand the
/// sell flow a file without a platform file dialog.
abstract interface class MediaPicker {
  /// Null when the customer closed the dialog without choosing.
  Future<PickedMedia?> pick(MediaKind kind);
}

/// The real picker: the platform's file dialog.
class FilePickerMediaPicker implements MediaPicker {
  const FilePickerMediaPicker();

  @override
  Future<PickedMedia?> pick(MediaKind kind) async {
    final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: kind.extensions);
    if (picked == null) return null;

    final ext = (picked.extension ?? '').toLowerCase();
    if (!kind.extensions.contains(ext)) {
      return PickedMedia.refused(switch (kind) {
        MediaKind.photo || MediaKind.disputePhoto || MediaKind.proxyId || MediaKind.identity => 'Use a JPG, PNG or WEBP photo.',
        MediaKind.video => 'Use an MP4, MOV or WEBM video.',
        _ => 'Use a photo (JPG, PNG, WEBP) or a PDF.',
      });
    }

    final bytes = await picked.readAsBytes();
    if (bytes.length > kind.maxMegabytes * 1024 * 1024) {
      return PickedMedia.refused(kind == MediaKind.video ? 'That video is larger than 50 MB.' : 'That file is larger than 8 MB.');
    }

    final refused = refusePhotoSize(kind, bytes);
    if (refused != null) return PickedMedia.refused(refused);

    return PickedMedia.file(UploadFile(field: 'file', filename: picked.name, bytes: bytes, contentType: contentTypeOf(ext)));
  }

  /// Why a listing photo is too small to sell with, or null. An unreadable header
  /// is let through: the backend measures every upload.
  static String? refusePhotoSize(MediaKind kind, List<int> bytes) {
    if (kind != MediaKind.photo) return null;
    final size = imageSizeOf(bytes);
    if (size == null) return null;
    final shorter = size.width < size.height ? size.width : size.height;
    return shorter < MediaKind.photoMinSide ? photoTooSmall : null;
  }

  static const photoTooSmall = 'This photo is too small. Use one at least 800 pixels wide and tall; a photo taken with your phone camera is fine.';

  static String contentTypeOf(String ext) => switch (ext) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    'mp4' => 'video/mp4',
    'mov' => 'video/quicktime',
    'webm' => 'video/webm',
    _ => 'image/jpeg',
  };
}
