import '../../core/text/app_controls.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text/keys/listing_relist.dart';
import '../../core/text/texts_controller.dart';

import '../../services/api/api_client.dart';
import '../../services/auth/auth_messages.dart';
import '../../services/media_picker.dart';
import '../../services/sell_draft.dart';
import '../../widgets/widgets.dart';

/// Asks for a file and puts it in a sell-flow slot; a filled slot asks before
/// replacing. The backend re-checks the type and size on upload.
Future<void> pickIntoSlot(BuildContext context, String key) async {
  final draft = context.read<SellDraft>();
  if (draft.has(key)) {
    final ok = await ask(context, title: 'Replace this', body: 'You can take it again if you are not happy with it.', yes: 'Replace');
    if (!ok || !context.mounted) return;
  }
  final picked = await context.read<MediaPicker>().pick(SellDraft.kindOf(key));
  if (picked == null || !context.mounted) return;
  if (picked.file == null) return showToast(context, picked.error!);
  draft.setFile(key, picked.file!);
  showToast(context, 'Added.');
}

/// What to tell a seller when the backend refuses a listing request
/// (backend spec 010 codes), in the English source wording.
/// A stop or a pause: what staff wrote for customers, in the language of the app
/// (`details.message {en, ar}`); null for any other refusal (backend spec 019 US7).
String? controlRefusalMessage(ApiException e) {
  if (e.code != 'category_stopped' && e.code != 'platform_stopped' && e.code != 'category_paused') return null;
  final details = e.extra['details'];
  final words = details is Map ? ControlMessage.fromJson(details['message']).text(arabic: arabicDates) : '';
  return words.isNotEmpty ? words : e.message;
}

/// A refused relist: who may bring the piece back, else the usual listing refusals.
String relistErrorMessage(BuildContext context, ApiException e) {
  if (e.code != 'listing_not_relistable') return listingErrorMessage(e);
  return context.kr((e.extra['details'] as Map?)?['reason'] == 'taken_down_by_staff' ? ListingRelistKeys.takenDownByDahab : ListingRelistKeys.notRelistable);
}

String listingErrorMessage(ApiException e) {
  final controlled = controlRefusalMessage(e);
  if (controlled != null) return controlled;
  switch (e.code) {
    case 'seller_suspended':
      return 'This account is suspended. Contact us for help.';
    case 'photo_required':
      return 'Add at least one photo of the piece.';
    case 'branch_options_required':
      return 'Choose at least one branch you can bring the piece to.';
    case 'ownership_declaration_required':
      return 'Confirm ownership to list the piece.';
    case 'gold_needs_karat_weight':
      return 'Gold needs a karat and a weight.';
    case 'listing_not_editable':
    case 'illegal_listing_transition':
      return 'This listing has moved on, so that is no longer possible. Open My listings to see where it is.';
    case 'karat_disabled':
      return 'Dahab is not accepting this karat right now.';
    case 'upload_token_invalid':
      return 'The files took too long to send. Try again.';
    case 'not_found':
      return 'This listing is no longer available.';
    case 'validation_failed':
      // A file the backend refused on upload: the app checks type, size and photo size first,
      // so this is a photo smaller than the backend's minimum (dahab-listings.photo_min_side_px).
      if (e.fieldError('file') != null) return 'One of your photos is too small. Use photos at least 800 pixels wide and tall, then try again.';
      if (e.fieldError('ownership_legal_doc_id') != null) return 'The declaration text changed. Read it again and confirm.';
      if (e.fieldError('description') != null) return 'Add a little more detail before continuing.';
      if (e.fieldError('piece_type_id') != null || e.fieldError('karat_code') != null) {
        return 'Dahab is not accepting this kind of piece right now. Go back and choose again.';
      }
      if (e.fieldErrors.keys.any((k) => k.startsWith('branch_option_ids'))) {
        return 'One of the branches is no longer available. Choose again.';
      }
      return 'Check the details and try again.';
  }
  return authErrorMessage(e);
}

/// One sentence per buy-request refusal (backend spec 011).
String buyRequestErrorMessage(ApiException e) {
  final controlled = controlRefusalMessage(e);
  if (controlled != null) return controlled;
  switch (e.code) {
    case 'promo_code_invalid':
      return switch ((e.extra['details'] as Map?)?['reason']) {
        'not_your_code' => 'This code belongs to another account.',
        'wrong_product' => 'This code is for a different kind of piece.',
        'already_used' => 'You have already used this code.',
        'not_started' => 'This code is not open yet.',
        'ended' => 'This code has ended.',
        'not_approved' => 'This piece is not approved for market makers.',
        'too_new' => 'This piece has not been listed long enough yet.',
        'cap_reached' => 'This code has reached its limit for the month.',
        _ => 'This code is not active.',
      };
    case 'price_moved':
      final fresh = (e.extra['details'] as Map?)?['current_price'] as String?;
      return fresh == null ? 'The price has changed. Check it and send again.' : 'The price is now ${moneyOf(fresh)}. Check it and send again.';
    case 'price_unavailable':
      return 'This piece cannot be priced right now. Try again in a few minutes.';
    case 'already_in_queue':
      return 'You already have a request on this piece.';
    case 'balance_due_first':
      return 'Finish your open order first: pay the balance or answer the new price.';
    case 'cannot_buy_own_listing':
      return 'This is your own piece.';
    case 'listing_not_purchasable':
      return 'This piece cannot be requested now.';
    case 'deposit_agreement_required':
      return 'The deposit terms changed. Read them again and send.';
    case 'not_in_queue':
      return 'This request is no longer in the queue.';
    case 'not_queue_head':
    case 'queue_empty':
      return 'The line has changed. It has been refreshed.';
    case 'lab_not_available':
      return 'This lab is not taking pieces right now. Choose another.';
    case 'certificate_lab_required':
      return 'Choose the lab that issued the certificate.';
    case 'other_lab_name_required':
      return 'Write the name of the lab that issued the certificate.';
    case 'branch_not_in_lab':
      return 'Choose an open branch of the same lab.';
    case 'branch_not_in_options':
      return 'That branch is not available any more. Choose another.';
    case 'buyer_suspended':
      return 'This buyer cannot be accepted right now. You can decline the request.';
    case 'branch_hours_unavailable':
      return 'The deadline at this branch cannot be worked out. Choose another branch.';
    case 'insufficient_funds':
      return 'Your wallet does not cover the deposit. Add funds first.';
  }
  return listingErrorMessage(e);
}

/// A photo the API streams (a listing photo). Public market photos need no
/// session; the owner's own media does ([auth]). Falls back to the paper tile
/// while loading and when the file cannot be shown.
class ApiImage extends StatefulWidget {
  const ApiImage({super.key, required this.path, this.auth = false, this.height = 96, this.iconSize = 26, this.fit = BoxFit.cover});

  final String? path;
  final bool auth;
  final double height;
  final double iconSize;

  /// How the photo fills its box: cropped (the default) or whole ([BoxFit.contain], the full-screen viewer).
  final BoxFit fit;

  /// Forget the photos kept between screens (tests that count photo requests).
  @visibleForTesting
  static void forgetRecent() => _ApiImageState._recent.clear();

  @override
  State<ApiImage> createState() => _ApiImageState();
}

class _ApiImageState extends State<ApiImage> {
  // A small memory of recent photos, so scrolling a grid does not refetch.
  static final _recent = <String, Future<Uint8List>>{};
  static const _keep = 60;

  Future<Uint8List>? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ApiImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path || old.height != widget.height) _load();
  }

  /// Listing media (`…/media/{id}`) comes in a smaller copy (backend
  /// listing-photo-sizes): `thumb` for cards and lists, `large` for the piece
  /// page and the viewer. The backend ignores it for anything but a photo.
  String? get _sizedPath {
    final path = widget.path;
    if (path == null || path.isEmpty || !path.contains('/media/') || path.contains('size=')) return path;
    final size = widget.height <= 120 ? 'thumb' : 'large';
    return '$path${path.contains('?') ? '&' : '?'}size=$size';
  }

  void _load() {
    final path = _sizedPath;
    if (path == null || path.isEmpty) return _bytes = null;
    final client = context.read<ApiClient>();
    _bytes = _recent.putIfAbsent(path, () {
      if (_recent.length >= _keep) _recent.remove(_recent.keys.first);
      Future<Uint8List> fetch() => client.getBytes(path, auth: widget.auth).then((r) => Uint8List.fromList(r.bytes));
      final f = fetch().catchError((Object _) => Future.delayed(const Duration(milliseconds: 1500), fetch));
      f.catchError((Object _) {
        _recent.remove(path);
        return Uint8List(0);
      });
      return f;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      height: widget.height,
      color: DColors.paper,
      alignment: Alignment.center,
      child: DIcon('diamond', size: widget.iconSize, color: DColors.line2),
    );
    if (_bytes == null) return tile;
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.isEmpty) return tile;
        final bytes = snap.data!;
        // Decode at the pixels the box shows, not the photo's own size: drawing a
        // large photo scaled down at paint time leaves thin edges jagged on the web.
        // A fixed height answers an IntrinsicHeight parent (the cards) without asking the LayoutBuilder.
        final sized = LayoutBuilder(
          builder: (context, box) {
            ImageProvider image = MemoryImage(bytes);
            if (box.hasBoundedWidth && box.maxWidth > 0) {
              final contain = widget.fit == BoxFit.contain;
              // The viewer decodes at twice the box so a zoom stays sharp.
              final scale = MediaQuery.devicePixelRatioOf(context) * (contain ? 2 : 1);
              final height = box.hasBoundedHeight ? box.maxHeight : widget.height;
              image = ResizeImage(
                image,
                width: (box.maxWidth * scale).round(),
                height: contain && height.isFinite && height > 0 ? (height * scale).round() : null,
                policy: ResizeImagePolicy.fit,
              );
            }
            return Image(image: image, height: widget.height, width: double.infinity, fit: widget.fit, gaplessPlayback: true, errorBuilder: (_, _, _) => tile);
          },
        );
        return widget.height.isFinite ? SizedBox(height: widget.height, child: sized) : sized;
      },
    );
  }
}
