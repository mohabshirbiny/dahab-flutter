import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/i18n/i18n.dart';
import '../core/text/texts_controller.dart';
import '../core/theme/tokens.dart';
import '../routing/nav.dart';
import '../routing/routes.dart';
import 'buttons.dart';
import 'd_icon.dart';
import '../services/auth/auth_controller.dart';
import '../services/inbox_controller.dart';
import '../services/saved_controller.dart';
import 'dahab_logo.dart';
import 'mock_flag.dart';

/// One screen inside the phone: top bar, scrolling body, bottom tabs —
/// the `.top` / `.body` / `.tabs` layout of the prototype. Which chrome
/// shows is decided by the screen id, exactly like `go()` in the HTML.
class AppPage extends StatelessWidget {
  const AppPage({super.key, required this.id, required this.child, this.padded = true, this.title, this.scroll = true, this.bottomPadding = 22});

  /// Screen id from [R].
  final String id;
  final Widget child;

  /// Wrap the body in the standard 16px `.pad`.
  final bool padded;

  /// Overrides the title from [R.titles].
  final String? title;
  final bool scroll;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final showTop = id != R.splash;
    final showTabs = !R.auth.contains(id);
    Widget body = padded ? Padding(padding: const EdgeInsets.all(DLayout.pad), child: child) : child;
    if (scroll) {
      body = SingleChildScrollView(
        padding: EdgeInsets.only(bottom: bottomPadding),
        child: body,
      );
    }
    return Material(
      color: DColors.paper,
      child: Column(
        children: [
          if (showTop) _TopBar(id: id, title: title),
          if (mockScreens.contains(id)) const MockScreenBanner(),
          if (showTop) const _StoppedBanner(),
          Expanded(child: body),
          if (showTabs) _TabBar(current: id),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.id, this.title});

  final String id;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final isHome = id == R.home;
    final canPop = GoRouter.of(context).canPop();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: const BoxDecoration(
        color: DColors.white,
        border: Border(bottom: BorderSide(color: DColors.line)),
      ),
      child: SizedBox(
        height: 26,
        child: Row(
          children: [
            if (canPop) ...[
              Tappable(
                onTap: context.back,
                child: Semantics(
                  label: 'Back',
                  button: true,
                  child: const DIcon('arrow-left', size: 19, color: DColors.ink2),
                ),
              ),
              const SizedBox(width: 10),
            ],
            if (isHome)
              const DahabLogo(width: 84, height: 24)
            else
              Expanded(
                child: Text(
                  context.t(title ?? R.titles[id] ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                ),
              ),
            if (isHome) const Spacer(),
            const SizedBox(width: 10),
            // Backend spec 017: saved pieces and their count, then the inbox and its unread count.
            const _SavedIcon(),
            const SizedBox(width: 14),
            const _Bell(),
          ],
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.current});

  final String current;

  static const _tabs = [
    (R.home, 'home', 'Home'),
    (R.browse, 'search', 'Browse'),
    (R.sell1, 'plus', 'Sell'),
    (R.orders, 'clipboard-list', 'Orders'),
    (R.account, 'user', 'Account'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: DColors.white,
        border: Border(top: BorderSide(color: DColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final (id, icon, label) in _tabs)
              Expanded(
                child: _Tab(icon: icon, label: label, on: id == current, onTap: () => id == R.sell1 ? context.trySell() : context.nav(id)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.icon, required this.label, required this.on, required this.onTap});

  final String icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = on ? DColors.ink : DColors.ink3;
    return Tappable(
      onTap: onTap,
      child: Semantics(
        selected: on,
        button: true,
        child: Container(
          padding: const EdgeInsets.only(top: 10, bottom: 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: on ? DColors.ink : Colors.transparent, width: 2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DIcon(icon, size: 20, color: color),
              const SizedBox(height: 2),
              Text(
                context.t(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.phone` — on wide screens the app sits in a centred 390px phone with
/// rounded corners and a shadow; at 430px and below it fills the viewport.
/// The framed phone is for a desktop browser only: on a wide phone or tablet
/// (a foldable's inner screen) the app fills the screen with no frame and its
/// content keeps to [DLayout.wideContentWidth] in the middle.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child, this.darkSystemBars = false, this.framedOnWide = kIsWeb});

  final Widget child;

  /// The screen on show is dark (the splash): the phone's status and
  /// navigation bars take its colour, with light icons.
  final bool darkSystemBars;

  /// Wide screens show the framed phone (the web) rather than the
  /// full-screen layout with the content in the middle (Android, iOS).
  final bool framedOnWide;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: DColors.desk,
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth <= DLayout.fullBleedBreakpoint) {
            return _SystemBars(
              dark: darkSystemBars,
              child: ColoredBox(color: DColors.paper, child: child),
            );
          }
          if (!framedOnWide) {
            return _SystemBars(
              dark: darkSystemBars,
              child: _CentredContent(dark: darkSystemBars, child: child),
            );
          }
          final height = (c.maxHeight - 40).clamp(0.0, DLayout.phoneHeight);
          final width = (c.maxWidth - 24).clamp(0.0, DLayout.phoneWidth);
          return Center(
            child: Container(
              width: width,
              height: height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: DColors.paper,
                borderRadius: BorderRadius.circular(DRadius.phone),
                boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 40, offset: Offset(0, 12))],
              ),
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(size: Size(width, height), padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The app on a wide phone or tablet: the screen's background fills the
/// display and the content keeps to [DLayout.wideContentWidth] in the middle,
/// edged by a thin line, so the screens are not stretched across it.
class _CentredContent extends StatelessWidget {
  const _CentredContent({required this.dark, required this.child});

  final bool dark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: dark ? DColors.ink : DColors.paper,
      child: LayoutBuilder(
        builder: (context, c) {
          final width = c.maxWidth.clamp(0.0, DLayout.wideContentWidth);
          return Center(
            child: Container(
              width: width,
              height: c.maxHeight,
              color: DColors.paper,
              foregroundDecoration: dark
                  ? null
                  : const BoxDecoration(
                      border: Border.symmetric(vertical: BorderSide(color: DColors.line)),
                    ),
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .removePadding(removeLeft: true, removeRight: true)
                    .removeViewPadding(removeLeft: true, removeRight: true)
                    .copyWith(size: Size(width, c.maxHeight)),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// On a phone the app is drawn edge to edge: keep the screens clear of the
/// status bar at the top and the navigation bar at the bottom, and paint those
/// strips white (like the top bar and the tabs) or ink on a dark screen.
/// On the web the system padding is zero, so nothing changes there.
class _SystemBars extends StatelessWidget {
  const _SystemBars({required this.dark, required this.child});

  final bool dark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final bar = dark ? DColors.ink : DColors.white;
    final icons = dark ? Brightness.light : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icons,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: bar,
        systemNavigationBarIconBrightness: icons,
      ),
      child: ColoredBox(
        color: bar,
        child: Padding(
          padding: EdgeInsets.only(top: padding.top, bottom: padding.bottom),
          child: MediaQuery.removePadding(context: context, removeTop: true, removeBottom: true, child: child),
        ),
      ),
    );
  }
}

/// The header bell with the unread count (backend spec 017 FR-032).
class _Bell extends StatefulWidget {
  const _Bell();

  @override
  State<_Bell> createState() => _BellState();
}

class _BellState extends State<_Bell> {
  @override
  void initState() {
    super.initState();
    if (context.read<AuthController>().isSignedIn) context.read<InboxController>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = context.watch<AuthController>().isSignedIn;
    final unread = signedIn ? context.watch<InboxController>().unread : 0;
    return Tappable(
      onTap: () => context.nav(signedIn ? R.inbox : R.login),
      child: Semantics(
        label: unread > 0 ? '${context.t('Notifications')}, ${context.t('$unread unread')}' : context.t('Notifications'),
        button: true,
        child: SizedBox(
          width: 22,
          height: 22,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Center(child: DIcon('bell', size: 18, color: DColors.ink2)),
              if (unread > 0)
                PositionedDirectional(
                  top: -4,
                  end: -6,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    height: 14,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: DColors.bad, borderRadius: BorderRadius.circular(7)),
                    child: Text(
                      unread > 9 ? '9+' : '$unread',
                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white, height: 1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The header heart with the number of saved pieces in green (backend spec 017 FR-040).
class _SavedIcon extends StatefulWidget {
  const _SavedIcon();

  @override
  State<_SavedIcon> createState() => _SavedIconState();
}

class _SavedIconState extends State<_SavedIcon> {
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read again whenever the customer signs in; forget everything on sign-out.
    final signedIn = context.watch<AuthController>().isSignedIn;
    if (signedIn == _wasSignedIn) return;
    _wasSignedIn = signedIn;
    final saved = context.read<SavedController>();
    if (signedIn) {
      saved.refresh();
    } else {
      saved.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = context.watch<AuthController>().isSignedIn;
    final count = signedIn ? context.watch<SavedController>().count : 0;
    return Tappable(
      onTap: () => context.nav(signedIn ? R.saved : R.login),
      child: Semantics(
        label: count > 0 ? '${context.t('Saved pieces')}, $count' : context.t('Saved pieces'),
        button: true,
        child: SizedBox(
          width: 22,
          height: 22,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(child: DIcon('heart', size: 18, color: count > 0 ? DColors.ok : DColors.ink2)),
              if (count > 0)
                PositionedDirectional(
                  top: -4,
                  end: -6,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    height: 14,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: DColors.ok, borderRadius: BorderRadius.circular(7)),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white, height: 1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Dahab is paused for a short while": shown on every screen while everything is stopped
/// (backend spec 019 US7, D5). The words are staff's, in the customer's language.
class _StoppedBanner extends StatelessWidget {
  const _StoppedBanner();

  @override
  Widget build(BuildContext context) {
    final texts = Provider.of<TextsController?>(context);
    final controls = texts?.controls;
    if (controls == null || !controls.stopped) return const SizedBox.shrink();
    final arabic = context.isArabic;
    final words = controls.stopMessage.text(arabic: arabic);
    return Container(
      width: double.infinity,
      color: DColors.bad,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Text(
        words.isNotEmpty ? words : context.tr('Dahab is paused for a short while. Your money and pieces are safe.'),
        style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.5),
      ),
    );
  }
}
