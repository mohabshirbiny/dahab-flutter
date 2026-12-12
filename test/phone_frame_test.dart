import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dahab_app/core/theme/tokens.dart';
import 'package:dahab_app/widgets/app_shell.dart';

/// What the screens are given as their size, read from inside the frame.
Size? _seen;

Widget _app({required bool framedOnWide}) => MaterialApp(
  builder: (context, child) => PhoneFrame(framedOnWide: framedOnWide, child: child!),
  home: Builder(
    builder: (context) {
      _seen = MediaQuery.sizeOf(context);
      return const SizedBox.expand(key: Key('screen'));
    },
  ),
);

void main() {
  // A foldable's inner screen, open: wider than the 430 full-bleed limit.
  Future<void> wide(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(700, 900);
    addTearDown(tester.view.reset);
  }

  testWidgets('a wide phone fills the screen with the content in the middle', (tester) async {
    await wide(tester);
    await tester.pumpWidget(_app(framedOnWide: false));

    final box = tester.getRect(find.byKey(const Key('screen')));
    expect(box.width, DLayout.wideContentWidth);
    expect(box.height, 900);
    expect(box.center.dx, 350);
    expect(_seen, const Size(DLayout.wideContentWidth, 900));
  });

  testWidgets('a wide browser keeps the framed phone', (tester) async {
    await wide(tester);
    await tester.pumpWidget(_app(framedOnWide: true));

    final box = tester.getRect(find.byKey(const Key('screen')));
    expect(box.width, DLayout.phoneWidth);
    expect(box.height, DLayout.phoneHeight);
  });

  testWidgets('a narrow phone fills the screen either way', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(framedOnWide: false));

    expect(tester.getRect(find.byKey(const Key('screen'))).width, 390);
  });
}
