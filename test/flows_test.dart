import 'dart:convert';

import 'package:dahab_app/core/i18n/i18n.dart';
import 'package:dahab_app/core/text/app_controls.dart';
import 'package:dahab_app/core/text/texts_controller.dart';
import 'package:dahab_app/features/shared/listing_ui.dart';
import 'package:dahab_app/services/auth/auth_controller.dart';
import 'package:dahab_app/widgets/inputs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'test_app.dart';

Future<FakeBackend> _start(WidgetTester tester, {FakeBackend? backend}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = backend ?? FakeBackend();
  final lang = (await tester.runAsync(LangController.load))!;
  await tester.pumpWidget((await tester.runAsync(() => testApp(lang, backend: api)))!);
  await tester.pump(const Duration(milliseconds: 300));
  return api;
}

/// Let HTTP futures (real async in the mock client) and animations finish.
Future<void> _settle(WidgetTester tester, [int ms = 1000]) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String text, {bool first = false}) async {
  final all = find.text(text);
  expect(all, findsWidgets, reason: 'no "$text" on screen');
  final f = first ? all.first : all.last;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

/// The text field under a `DField` with this label.
Finder _field(String label) => find.descendant(of: find.widgetWithText(DField, label), matching: find.byType(TextField)).last;

Future<void> _typeCode(WidgetTester tester, String code) async {
  final boxes = find.descendant(of: find.byType(DOtp), matching: find.byType(TextField));
  for (var i = 0; i < code.length; i++) {
    await tester.enterText(boxes.at(i), code[i]);
  }
  await tester.pump();
}

void _go(WidgetTester tester, String loc) => GoRouter.of(tester.element(find.byType(Navigator).first)).go(loc);

Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('sign in from a new device: login → SMS code → home, with device headers', (tester) async {
    final api = await _start(tester);
    await _tap(tester, 'I already have one');
    await tester.enterText(_field('Phone number'), '010 1234 4417');
    await tester.enterText(_field('Password'), 'Password-1234');
    await _tap(tester, 'Sign in');
    expect(find.text('Enter your code'), findsOneWidget);
    expect(find.textContaining('+20 10 •••• 4417'), findsOneWidget);

    final login = api.requests.firstWhere((r) => r.url.path.endsWith('/customer/auth/login'));
    expect(login.body, contains('"phone":"+201012344417"'));
    expect(login.headers['X-Device-Id'], isNotEmpty);
    expect(login.headers['X-Device-Platform'], 'web');

    await _typeCode(tester, '000000');
    await _tap(tester, 'Verify');
    expect(find.text('That code is not right. Check the message and try again.'), findsOneWidget);

    await _typeCode(tester, '123456');
    await _tap(tester, 'Verify');
    expect(find.text('What will I get for my piece?'), findsOneWidget);

    // Account now shows the real customer from the API.
    await _tap(tester, 'Account');
    expect(find.text('Mona Hassan'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('a wrong password shows the API reason; a pending account signs in and shows it is waiting', (tester) async {
    final api = await _start(tester, backend: FakeBackend()..pendingAccount = true);
    await _tap(tester, 'I already have one');
    await tester.enterText(_field('Phone number'), '1012344417');
    await tester.enterText(_field('Password'), 'wrong-one');
    await _tap(tester, 'Sign in');
    expect(find.text('The phone number or password is not right.'), findsOneWidget);

    // Backend spec 002: an unverified customer can sign in; trading waits for approval.
    await tester.enterText(_field('Password'), 'Password-1234');
    await _tap(tester, 'Sign in');
    expect(find.text('Enter your code'), findsOneWidget);
    await _typeCode(tester, '123456');
    await _tap(tester, 'Verify');
    expect(find.text('What will I get for my piece?'), findsOneWidget);
    expect(api.requests.where((r) => r.url.path.endsWith('/login')).length, 2);

    await _tap(tester, 'Account');
    // Backend testing fixes item 4: the header pill and the National ID row say the same.
    expect(find.text('Waiting for review'), findsNWidgets(2));
    await _end(tester);
  });

  // Backend spec 007 US4: a suspended customer is told plainly, never shown the staff note.
  Future<void> signIn(WidgetTester tester) async {
    await _tap(tester, 'I already have one');
    await tester.enterText(_field('Phone number'), '010 1234 4417');
    await tester.enterText(_field('Password'), 'Password-1234');
    await _tap(tester, 'Sign in');
    await _typeCode(tester, '123456');
    await _tap(tester, 'Verify');
  }

  testWidgets('a suspended customer signs in and sees why, on home and in Account', (tester) async {
    await _start(tester, backend: FakeBackend()..suspendedReason = 'off_platform_dealing');
    await signIn(tester);

    expect(find.text('Your account is suspended'), findsOneWidget);
    expect(find.textContaining('dealing outside the app'), findsOneWidget);
    expect(find.textContaining('You can still see your account'), findsOneWidget);

    await _tap(tester, 'Account');
    expect(find.text('Your account is suspended'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('an unknown suspension reason gets the general wording; an active customer sees no notice', (tester) async {
    await _start(tester, backend: FakeBackend()..suspendedReason = 'a_reason_added_later');
    await signIn(tester);
    expect(find.text('Your account is suspended'), findsOneWidget);
    expect(find.textContaining('Contact us to find out more'), findsOneWidget);
    await _end(tester);

    await _start(tester);
    await signIn(tester);
    expect(find.text('What will I get for my piece?'), findsOneWidget);
    expect(find.text('Your account is suspended'), findsNothing);
    await _end(tester);
  });

  testWidgets('a request refused as account_suspended says the account is suspended', (tester) async {
    await _start(tester, backend: FakeBackend()..refuseLoginWith = 'account_suspended');
    await _tap(tester, 'I already have one');
    await tester.enterText(_field('Phone number'), '010 1234 4417');
    await tester.enterText(_field('Password'), 'Password-1234');
    await _tap(tester, 'Sign in');
    expect(find.text('This account is suspended. Contact us for help.'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the suspended notice is in Arabic too', (tester) async {
    await _start(tester, backend: FakeBackend()..suspendedReason = 'repeated_disputes');
    await _tap(tester, 'العربية');
    await _tap(tester, 'عندي حساب بالفعل');
    await tester.enterText(_field('رقم التليفون'), '010 1234 4417');
    await tester.enterText(_field('كلمة السر'), 'Password-1234');
    await _tap(tester, 'تسجيل الدخول');
    await _typeCode(tester, '123456');
    await _tap(tester, 'تأكيد');
    expect(find.text('حسابك موقوف'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('language switch turns the app Arabic and RTL', (tester) async {
    await _start(tester);
    await _tap(tester, 'العربية');
    final heading = find.textContaining('بيع مجوهراتك');
    expect(heading, findsOneWidget);
    expect(Directionality.of(tester.element(heading)), TextDirection.rtl);
    await _end(tester);
  });

  testWidgets('registration: step 1 validates, then walks the API steps up to the ID photos', (tester) async {
    final api = await _start(tester);
    await _tap(tester, 'Create an account');
    await _tap(tester, 'Send me a code');
    expect(find.text('Fill in every field to continue.'), findsOneWidget);

    await tester.enterText(_field('Full name, as written on your ID'), 'Mona Hassan Ibrahim');
    await tester.enterText(_field('Phone number'), '010 1234 4417');
    await tester.enterText(_field('Choose a password'), 'Password-1234');
    await tester.enterText(_field('Type it again'), 'Password-1234');
    await tester.ensureVisible(find.textContaining('I have read and accept'));
    await tester.tap(find.textContaining('I have read and accept'));
    await _tap(tester, 'Send me a code');
    expect(find.text('Confirm your number'), findsOneWidget);

    await _typeCode(tester, '123456');
    await tester.enterText(_field('Email address'), 'mona.h@email.com');
    await _tap(tester, 'Continue');
    expect(find.text('Confirm your email'), findsOneWidget);

    await _typeCode(tester, '123456');
    await _tap(tester, 'Continue');
    expect(find.text('Verify your identity'), findsOneWidget);

    await _tap(tester, 'Create account');
    expect(find.text('Add the photos of your ID first.'), findsOneWidget);

    // The registration calls only (the splash also reads today's prices, backend spec 015).
    final paths = api.requests.where((r) => r.url.path.contains('/customer/auth/register/')).map((r) => r.url.path.replaceFirst('/api/v1/customer/auth/register/', '')).toList();
    expect(paths, ['start', 'verify-phone-otp', 'email', 'verify-email-otp']);
    await _end(tester);
  });

  testWidgets('guests are gated before selling and buying', (tester) async {
    await _start(tester);
    await _tap(tester, 'Look around first');
    await _tap(tester, 'Sell');
    expect(find.text('One step before you buy'), findsOneWidget);

    _go(tester, '/browse');
    await _settle(tester);
    await _tap(tester, '58,200 EGP');
    await _tap(tester, 'Send buy request');
    expect(find.text('One step before you buy'), findsOneWidget);
    await _end(tester);
  });

  // Backend spec 012: the Orders tab shows the API's orders, then the requests not accepted.
  testWidgets('orders filters narrow the carousel', (tester) async {
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(
          '0199d000-0000-7000-8000-000000000001',
          role: 'seller',
          actions: ['cancel'],
          deadline: {'kind': 'reach_branch', 'at': '2026-10-05T12:00:00+03:00', 'overdue': false},
        ),
        FakeBackend.order('0199d000-0000-7000-8000-000000000002', state: 'at_inspection', stage: 'at_igi'),
        FakeBackend.order('0199d000-0000-7000-8000-000000000003', state: 'completed', stage: 'done'),
      ]
      ..buyRequests = [FakeBackend.buyRequest('0199c000-0000-7000-8000-0000000000e1', FakeBackend.marketRingId, 'released_declined')];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/orders');
    await _settle(tester);
    expect(find.text('1 of 4'), findsOneWidget);
    expect(find.text('Bring it to IGI'), findsWidgets);
    await _tap(tester, 'Finished', first: true);
    expect(find.text('1 of 2'), findsOneWidget); // the completed order and the declined request
    await _tap(tester, 'Selling', first: true);
    expect(find.text('Nothing here'), findsOneWidget);
    await _tap(tester, 'Needs you', first: true);
    expect(find.text('1 of 1'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the seller cancels before delivering, and the buyer is refunded', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000001';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(id, role: 'seller', actions: ['cancel'], deadline: {'kind': 'reach_branch', 'at': '2026-10-05T12:00:00+03:00', 'overdue': false}),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    expect(find.text('Bring the piece to IGI'), findsOneWidget);
    await _tap(tester, 'Cancel the sale', first: true);
    expect(find.textContaining('This cancels the sale, it does not extend it.'), findsOneWidget);
    await _tap(tester, 'Cancel the sale');
    expect(api.orders.single['state'], 'cancelled_seller');
    expect(api.requests.last.headers['Idempotency-Key'], isNotNull);
    expect(find.text('You cancelled the sale. The buyer got their deposit back.'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the buyer accepts the new price, pays the balance and sees the code', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000002';
    final api = FakeBackend()
      ..wallet = {'available': '50000.0000', 'held': '11640.0000', 'total': '61640.0000', 'currency': 'EGP'}
      ..orders = [
        FakeBackend.order(
          id,
          state: 'weight_adjust_pending',
          stage: 'decide',
          actions: ['decide'],
          deadline: {'kind': 'decision', 'at': '2026-10-03T12:00:00+03:00', 'overdue': false},
          inspection: {
            'inspection_id': '0199e000-0000-7000-8000-000000000001',
            'outcome': 'weight_adjust',
            'stated_karat': 21,
            'measured_karat': 21,
            'stated_weight_g': '8.000',
            'measured_weight_g': '7.620',
            'weight_diff_pct': '-4.75',
            'measured_stone_grade': null,
            'certificate_number': 'IGI-EG-88214',
            'inspector_note': 'Light surface wear.',
            'inspected_at': '2026-10-02T13:40:00+03:00',
            'new_price': '54884.0000',
            'price_pending': false,
            'decision_needed': true,
          },
        ),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    expect(find.text('54,884 EGP'), findsOneWidget);
    expect(find.text('IGI-EG-88214'), findsOneWidget);

    await _tap(tester, 'Accept the new price');
    final decide = api.requests.singleWhere((r) => r.url.path.endsWith('/decision'));
    expect(jsonDecode(decide.body), {'accept': true, 'inspection_id': '0199e000-0000-7000-8000-000000000001'});
    expect(find.text('Pay 43,244 EGP'), findsOneWidget);

    await _tap(tester, 'Pay 43,244 EGP');
    expect(api.orders.single['state'], 'ready_to_collect');
    expect(find.text('4 8 2 9 1 3'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('a short wallet on the balance shows what is missing and leads to Add funds', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000003';
    final api = FakeBackend()
      ..wallet = {'available': '40000.0000', 'held': '11640.0000', 'total': '51640.0000', 'currency': 'EGP'}
      ..orders = [
        FakeBackend.order(
          id,
          state: 'awaiting_balance',
          stage: 'pay',
          actions: ['pay'],
          amountDue: '46560.0000',
          finalTotal: '58200.0000',
          deadline: {'kind': 'balance', 'at': '2026-10-05T10:00:00+03:00', 'overdue': false},
        ),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    await _tap(tester, 'Pay 46,560 EGP');
    expect(find.text('You need a little more'), findsOneWidget);
    expect(find.text('6,560 EGP'), findsOneWidget);
    expect(api.orders.single['state'], 'awaiting_balance');
    await _tap(tester, 'Add funds');
    expect(find.text('You need a little more'), findsNothing); // on Add funds now
    await _settle(tester);
    expect(tester.widget<TextField>(_field('How much do you want to add?')).controller!.text, '6,560');
    await _end(tester);
  });

  testWidgets('the seller puts a returned piece back on the market', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000004';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(
          id,
          role: 'seller',
          state: 'cancelled_inspection',
          stage: 'cancelled',
          actions: ['relist'],
          cancel: {'state': 'cancelled_inspection', 'at': '2026-10-02T10:00:00+03:00', 'reason_kind': 'declined'},
          deadline: {'kind': 'return', 'at': '2026-10-09T10:00:00+03:00', 'overdue': false},
          sellerReturn: {
            'return_deadline': '2026-10-09T10:00:00+03:00',
            'code_available': true,
            'can_relist': true,
            'collected_at': null,
            'relisted_at': null,
            'window_passed': false,
          },
          returnCode: '730215',
        ),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    expect(find.text('7 3 0 2 1 5'), findsOneWidget);
    await _tap(tester, 'Put it back on the market', first: true);
    await _tap(tester, 'Put it back');
    expect(api.requests.any((r) => r.url.path.endsWith('/relist')), isTrue);
    expect(find.text('The piece is back on the market.'), findsOneWidget);
    await _end(tester);
  });

  // ---- Backend spec 014: report a problem, ask for more time, someone else collects ----

  testWidgets('the buyer reports a problem with a photo; the order goes on hold and shows the report', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000005';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(
          id,
          state: 'awaiting_balance',
          stage: 'pay',
          actions: ['pay', 'report_problem'],
          amountDue: '46560.0000',
          finalTotal: '58200.0000',
          deadline: {'kind': 'balance', 'at': '2026-10-05T10:00:00+03:00', 'overdue': false},
        ),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    await _tap(tester, 'Report a problem');
    expect(find.text('What went wrong?'), findsOneWidget);

    // Nothing chosen: refused on the device, nothing sent.
    await _tap(tester, 'Send to Dahab');
    expect(find.text('Choose what went wrong and write a line or two.'), findsOneWidget);
    expect(api.requests.any((r) => r.url.path.endsWith('/disputes')), isFalse);

    await _tap(tester, 'I disagree with the inspection result');
    await tester.enterText(find.byType(TextField).first, 'The weight on the certificate is not what I saw at the branch.');
    await _tap(tester, 'Add a photo');
    expect(api.uploads, ['dispute_photo']);
    expect(find.text('Photo 1'), findsOneWidget);

    await _tap(tester, 'Send to Dahab');
    final sent = api.requests.singleWhere((r) => r.url.path.endsWith('/disputes'));
    expect(sent.headers['Idempotency-Key'], isNotNull);
    expect(jsonDecode(sent.body), {
      'reason': 'disagree_inspection',
      'detail': 'The weight on the certificate is not what I saw at the branch.',
      'photo_tokens': ['dispute_photo-token-1'],
    });
    expect(find.textContaining('Your reference is DSP-41.'), findsOneWidget);
    await _tap(tester, 'OK');

    expect(api.orders.single['state'], 'disputed');
    expect(find.text('On hold'), findsOneWidget);
    expect(find.textContaining('This order is on hold while Dahab looks into a problem.'), findsOneWidget);
    expect(find.text('The problem you reported'), findsOneWidget);
    expect(find.text('DSP-41'), findsOneWidget);
    expect(find.text('Report a problem'), findsNothing);
    await _end(tester);
  });

  testWidgets('Dahab\'s answer shows on the order once the report is resolved', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000006';
    final api = FakeBackend()
      ..orders = [
        {
          ...FakeBackend.order(
            id,
            state: 'awaiting_balance',
            stage: 'pay',
            actions: ['pay'],
            amountDue: '46560.0000',
            finalTotal: '58200.0000',
            deadline: {'kind': 'balance', 'at': '2026-10-05T11:30:00+03:00', 'overdue': false},
          ),
          'dispute': {
            'ref': 'DSP-7',
            'order_ref': 'DH-2026-000006',
            'raised_as': 'buyer',
            'reason': 'disagree_inspection',
            'detail': 'The weight looks wrong to me.',
            'photo_count': 0,
            'state': 'resolved',
            'outcome': 'resume',
            'reply': 'We checked the inspection with IGI and the result stands.',
            'opened_at': '2026-10-02T11:00:00+03:00',
            'resolved_at': '2026-10-02T12:30:00+03:00',
          },
          'dispute_outcome': 'resumed',
        },
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    expect(find.text("Dahab's answer"), findsOneWidget);
    expect(find.text('We checked the inspection with IGI and the result stands.'), findsOneWidget);
    expect(find.text('Answered'), findsOneWidget);
    expect(find.text('Pay 46,560 EGP'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the seller asks for more time and sees the request waiting', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000007';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(id, role: 'seller', actions: ['cancel', 'ask_more_time'], deadline: {'kind': 'reach_branch', 'at': '2026-10-05T12:00:00+03:00', 'overdue': false}),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    await _tap(tester, 'I need more time');
    expect(find.text('Why do you need more time?'), findsOneWidget);
    await _tap(tester, 'The branch was closed when I went');
    await tester.enterText(find.byType(TextField).first, 'It was closed on Thursday for a holiday.');
    await _tap(tester, 'Send request');

    final sent = api.requests.singleWhere((r) => r.url.path.endsWith('/extension-requests'));
    expect(sent.headers['Idempotency-Key'], isNotNull);
    expect(jsonDecode(sent.body), {'reason': 'branch_closed', 'detail': 'It was closed on Thursday for a holiday.'});
    expect(find.textContaining('You asked for more time.'), findsOneWidget);
    expect(find.text('I need more time'), findsNothing);
    await _end(tester);
  });

  // Owner notes of 2026-10-26: the seller sees what the sale pays before the buyer pays; the buyer
  // sees a transfer still waiting to be matched on the pay screen.
  testWidgets('the seller sees what they will receive, and the buyer a top-up waiting to be confirmed', (tester) async {
    const sold = '0199d000-0000-7000-8000-000000000008';
    const bought = '0199d000-0000-7000-8000-000000000009';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(sold, role: 'seller', state: 'awaiting_balance', stage: 'pay')
          ..['seller_estimate'] = {
            'gross_egp': '52368.7500',
            'commission_total_egp': '2100.4000',
            'commission_ordinary_total_egp': '2100.4000',
            'saved_total_egp': '0.0000',
            'certificate_fee_egp': '0.0000',
            'proceeds_egp': '50268.3500',
            'weight_g': '8.000',
            'weight_measured': true,
            'indicative': false,
          },
        FakeBackend.order(bought, state: 'awaiting_balance', stage: 'pay', actions: ['pay'], amountDue: '46560.0000'),
      ]
      ..topUps = [
        {
          'id': 'tu-9',
          'number': 'TOP-9',
          'method': 'bank_transfer',
          'reference': 'DAHAB-396233',
          'status': 'pending',
          'claimed_amount': '30000.0000',
          'credited_amount': null,
          'has_receipt': true,
          'submitted_at': '2026-10-26T10:00:00+03:00',
          'credited_at': null,
          'reject_reason': null,
          'can_cancel': true,
        },
      ];
    await _start(tester, backend: api);
    await signIn(tester);

    _go(tester, '/order?id=$bought');
    await _settle(tester);
    expect(find.text('Waiting for Dahab to confirm'), findsOneWidget);
    expect(find.text('TOP-9'), findsOneWidget);
    expect(find.text('30,000 EGP'), findsOneWidget);

    _go(tester, '/orders');
    await _settle(tester);
    _go(tester, '/order?id=$sold');
    await _settle(tester);
    expect(find.text('What you will receive'), findsOneWidget);
    expect(find.text('50,268.35 EGP'), findsOneWidget);
    expect(find.text('This reaches your wallet as soon as the buyer pays the balance.'), findsOneWidget);
    await _end(tester);
  });

  // Backend spec 016: the customer's tax invoices, their PDFs, and the links from the order and the wallet line.
  testWidgets('invoices: list sold and bought, open one, download, not ready, from the order and the wallet', (tester) async {
    const orderId = '0199d000-0000-7000-8000-000000000016';
    final api = FakeBackend()
      ..invoices = [
        FakeBackend.invoice(
          'inv-s',
          creditNotes: [
            {
              'id': 'cn-1',
              'number': 'CN-2026-000001',
              'invoice_id': 'inv-s',
              'invoice_number': 'DH-2026-000004-S',
              'reason': 'Commission was overstated.',
              'net': '87.7193',
              'vat': '12.2807',
              'gross': '100.0000',
              'issued_at': '2026-10-06T10:00:00+03:00',
              'document_ready': true,
            },
          ],
        ),
        FakeBackend.invoice('inv-b', seller: false, ready: false),
      ]
      ..orders = [
        FakeBackend.order(
          orderId,
          role: 'seller',
          state: 'ready_to_collect',
          stage: 'collect',
          sellerProceeds: '54684.7500',
          invoice: {'id': 'inv-s', 'number': 'DH-2026-000004-S'},
        ),
      ]
      ..walletRows = [
        {
          'id': 'txn-1',
          'kind': 'balance_payment',
          'created_at': '2026-10-05T14:05:00+03:00',
          'available_change': '54684.7500',
          'held_change': '0.0000',
          'available_after': '54684.7500',
          'held_after': '0.0000',
          'reference': null,
          'invoice_id': 'inv-s',
        },
      ];
    await _start(tester, backend: api);
    await signIn(tester);

    await _tap(tester, 'Account');
    await _tap(tester, 'Transactions and invoices');
    expect(find.text('DH-2026-000004-S'), findsOneWidget);
    expect(find.text('DH-2026-000004-B'), findsOneWidget);
    await _tap(tester, 'Bought');
    expect(find.text('DH-2026-000004-S'), findsNothing);
    await _tap(tester, 'Sold');
    await _tap(tester, 'DH-2026-000004-S');
    expect(find.text('Dahab charges'), findsOneWidget);
    expect(find.text('Commission, 20%'), findsOneWidget);
    expect(find.text('VAT at 14%'), findsOneWidget);
    expect(find.text('Paid to your wallet, 54,684.75 EGP'), findsOneWidget);
    expect(find.text('CN-2026-000001'), findsOneWidget);
    await _tap(tester, 'Download this invoice');
    expect(api.requests.any((r) => r.url.path.endsWith('/customer/me/invoices/inv-s/pdf')), isTrue);
    await _tap(tester, 'Download this credit note');
    expect(api.requests.any((r) => r.url.path.endsWith('/customer/me/credit-notes/cn-1/pdf')), isTrue);
    expect(find.textContaining('Tax Authority'), findsNothing);

    _go(tester, '/invoice?id=inv-b');
    await _settle(tester);
    expect(find.text('Total paid'), findsWidgets);
    await _tap(tester, 'Download this invoice');
    expect(find.text('This invoice is being prepared. Try again in a few minutes.'), findsOneWidget);

    _go(tester, '/order?id=$orderId');
    await _settle(tester);
    await _tap(tester, 'View invoice');
    expect(find.text('Dahab charges'), findsOneWidget);

    _go(tester, '/txn?id=txn-1');
    await _settle(tester);
    await _tap(tester, 'Open the invoice');
    expect(find.text('Dahab charges'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('invoices in Arabic', (tester) async {
    final api = FakeBackend()..invoices = [FakeBackend.invoice('inv-s')];
    await _start(tester, backend: api);
    await signIn(tester);
    tester.element(find.byType(Navigator).first).read<LangController>().setLang(AppLang.ar);
    _go(tester, '/invoice?id=inv-s');
    await _settle(tester);
    expect(find.text('ما تأخذه دهب'), findsOneWidget);
    expect(find.text('العمولة، 20٪'), findsOneWidget);
    expect(find.text('اتحول لمحفظتك 54,684.75 جنيه'), findsOneWidget);
    expect(find.text('تحميل الفاتورة'), findsOneWidget);
    _go(tester, '/invoices');
    await _settle(tester);
    expect(find.text('DH-2026-000004-S'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the buyer names someone else to collect, with their ID and the authorisation, then takes it back', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000008';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(
          id,
          state: 'ready_to_collect',
          stage: 'collect',
          actions: ['name_proxy', 'report_problem'],
          deadline: {'kind': 'collect', 'at': '2026-10-23T10:00:00+03:00', 'overdue': false},
          collection: {'code_available': true, 'collect_deadline': '2026-10-23T10:00:00+03:00', 'collected_at': null, 'window_passed': false},
          collectionCode: '482913',
        ),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    await _tap(tester, 'Someone else will collect it');
    expect(find.text('Who is collecting'), findsOneWidget);

    await _tap(tester, 'Send them the collection code');
    expect(find.text('Fill in their name, a valid phone and their ID photos, and tick the box.'), findsOneWidget);

    await tester.enterText(_field('Full name, as written on their ID'), 'Karim Adel Mostafa');
    await tester.enterText(_field('Their phone number'), '010 0123 4567');
    // Like the sign-up ID: an Egyptian ID by default, front and back, each shown once added.
    expect(find.text('Egyptian ID'), findsOneWidget);
    await _tap(tester, 'Front of their ID');
    await _tap(tester, 'I authorise this person to collect the piece for me and take responsibility for choosing them.');
    await _tap(tester, 'Send them the collection code');
    expect(api.requests.where((r) => r.url.path.endsWith('/proxy')), isEmpty);
    await _tap(tester, 'Back of their ID');
    expect(api.uploads, ['proxy_id', 'proxy_id']);
    expect(find.text('Added'), findsNWidgets(2));
    await _tap(tester, 'Send them the collection code');

    final sent = api.requests.singleWhere((r) => r.url.path.endsWith('/proxy'));
    expect(sent.headers['Idempotency-Key'], isNotNull);
    expect(jsonDecode(sent.body), {
      'name': 'Karim Adel Mostafa',
      'phone': '+201001234567',
      'id_kind': 'egyptian_id',
      'id_upload_token': 'proxy_id-token-1',
      'id_back_upload_token': 'proxy_id-token-2',
      'authorisation_id': 11,
      'authorisation_accepted': true,
    });
    await _tap(tester, 'OK');
    expect(find.text('Someone else collects'), findsOneWidget);
    expect(find.text('Karim Adel Mostafa'), findsOneWidget);

    await _tap(tester, 'Change who collects');
    await _tap(tester, 'Collect it myself instead');
    await _tap(tester, 'Remove them');
    expect(api.requests.any((r) => r.url.path.endsWith('/proxy/remove')), isTrue);
    expect(api.orders.single['proxy'], isNull);
    expect(find.text('Someone else collects'), findsNothing);
    await _end(tester);
  });

  testWidgets('a collected piece: the open offer, the relist form, then the order shows it used', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000018';
    final ends = DateTime.now().add(const Duration(hours: 9)).toUtc().toIso8601String();
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(
          id,
          state: 'completed',
          stage: 'done',
          freeRelist: {'status': 'open', 'ends_at': ends, 'listing_id': null, 'previous_making_charge_per_g': '300.0000'},
          rating: {'can_rate': true, 'opens_at': '2026-10-10T10:00:00+03:00', 'closes_at': '2026-11-09T10:00:00+03:00', 'given': null},
        ),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    expect(find.text('Sell it again with no commission'), findsOneWidget);

    await _tap(tester, 'Relist this piece, no commission');
    expect(find.text('Your making charge per gram (EGP)'), findsOneWidget);
    // The sale's own making charge is written on the form, and a higher one is refused on the device.
    expect(find.textContaining('300.00 EGP per gram'), findsOneWidget);
    await tester.enterText(_field('Your making charge per gram (EGP)'), '400');
    await _tap(tester, 'Relist with no commission');
    expect(find.textContaining('can not be more than the previous one'), findsOneWidget);
    expect(api.requests.any((r) => r.url.path.endsWith('/free-relist')), isFalse);

    // Nothing is sent without a price and the ownership box.
    await _tap(tester, 'Relist with no commission');
    expect(api.requests.any((r) => r.url.path.endsWith('/free-relist')), isFalse);

    await tester.enterText(_field('Your making charge per gram (EGP)'), '275');
    await _tap(tester, 'I confirm this piece is mine to sell and the details above are accurate.');
    await _tap(tester, 'Relist with no commission');

    final sent = api.requests.singleWhere((r) => r.url.path.endsWith('/free-relist'));
    expect(sent.headers['Idempotency-Key'], isNotNull);
    expect(jsonDecode(sent.body), {'making_charge_per_g': '275.00', 'ownership_legal_doc_id': 7});
    await _tap(tester, 'OK');

    _go(tester, '/orders');
    await _settle(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    expect(find.text('Sell it again with no commission'), findsNothing);
    expect(find.text('You put this piece back on the market with no commission.'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('an expired offer shows nothing, and the seller of a free relist reads "No Dahab fee"', (tester) async {
    const gone = '0199d000-0000-7000-8000-000000000019';
    const sold = '0199d000-0000-7000-8000-000000000020';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(gone, state: 'completed', stage: 'done', freeRelist: {'status': 'expired', 'ends_at': '2026-10-09T10:00:00+03:00', 'listing_id': null}),
        FakeBackend.order(sold, role: 'seller', state: 'ready_to_collect', stage: 'collect', sellerProceeds: '58200.0000', noFee: true),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$gone');
    await _settle(tester);
    expect(find.text('Sell it again with no commission'), findsNothing);

    _go(tester, '/orders');
    await _settle(tester);
    _go(tester, '/order?id=$sold');
    await _settle(tester);
    expect(find.text('No Dahab fee on this sale. It was a free relist, so the whole price reached you.'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('rate an order: stars, a note, sent once; no invite card', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000021';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(
          id,
          state: 'completed',
          stage: 'done',
          rating: {'can_rate': true, 'opens_at': '2026-10-10T10:00:00+03:00', 'closes_at': '2026-11-09T10:00:00+03:00', 'given': null},
        ),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    await _tap(tester, 'Rate this order');
    expect(find.text('Know someone with gold in a drawer?'), findsNothing);

    await _tap(tester, 'Send');
    expect(api.requests.any((r) => r.url.path.endsWith('/rating')), isFalse);
    expect(find.text('Choose how many stars before sending.'), findsOneWidget);

    await tester.tap(find.text('★').at(3));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'Clear and quick.');
    await _tap(tester, 'Send');

    final sent = api.requests.singleWhere((r) => r.url.path.endsWith('/rating'));
    expect(sent.headers['Idempotency-Key'], isNotNull);
    expect(jsonDecode(sent.body), {'stars': 4, 'note': 'Clear and quick.'});
    expect(find.text('Thank you'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('report a problem in Arabic', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000009';
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order(id, state: 'at_inspection', stage: 'at_igi', actions: ['report_problem']),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    tester.element(find.byType(Navigator).first).read<LangController>().setLang(AppLang.ar);
    _go(tester, '/order?id=$id');
    await _settle(tester);
    await _tap(tester, 'إبلاغ عن مشكلة');
    expect(find.text('إيه اللي حصل؟'), findsOneWidget);
    expect(find.text('إرسال لدهب'), findsOneWidget);
    await _end(tester);
  });

  // ---- Live parts that used to be mock: held money, sign out everywhere, the Activity counts ----

  testWidgets('add funds without a session asks to sign in instead of failing', (tester) async {
    await _start(tester);
    _go(tester, '/addfunds');
    await _settle(tester);
    expect(find.text('Sign in to add money to your wallet.'), findsOneWidget);
    await _tap(tester, 'Sign in');
    expect(find.text('Sign in to add money to your wallet.'), findsNothing);
    await _end(tester);
  });

  testWidgets('held money shows the backend figures and each withdrawal on its way', (tester) async {
    final api = FakeBackend()
      ..wallet = {'available': '900.0000', 'held': '11740.0000', 'held_on_orders': '11640.0000', 'pending_withdrawals': '100.0000', 'total': '12640.0000', 'currency': 'EGP'}
      ..withdrawals = [
        {
          'id': 'wd-11',
          'number': 'WD-11',
          'amount': '100.0000',
          'state': 'requested',
          'on_hold': false,
          'hold_message': null,
          'account': {'bank_name': 'CIB', 'number_masked': '•••• 4417'},
          'requested_at': '2026-10-02T10:00:00+03:00',
          'released_at': null,
          'value_date': null,
          'rejection_reason': null,
          'cancelled_by_change': false,
          'can_cancel': true,
        },
      ]
      // Backend spec 015: what each request and order holds, summing to held_on_orders.
      ..held = {
        'total': '11640.0000',
        'items': [
          {'type': 'order', 'id': 'ord-1', 'ref': 'DH-2026-000123', 'title': 'Ring, 21K', 'title_ar': 'خاتم، عيار 21', 'state': 'awaiting_delivery', 'amount': '8000.0000'},
          {'type': 'buy_request', 'id': 'br-2', 'ref': null, 'title': 'Bangle, 21K', 'title_ar': 'غويشة، عيار 21', 'state': 'queued', 'amount': '3640.0000'},
        ],
      };
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/held');
    await _settle(tester);
    expect(find.text('11,640 EGP'), findsWidgets);
    expect(find.text('What each one holds'), findsOneWidget);
    expect(find.text('Order DH-2026-000123'), findsOneWidget);
    expect(find.text('8,000 EGP'), findsOneWidget);
    expect(find.text('Buy request'), findsOneWidget);
    expect(find.text('3,640 EGP'), findsOneWidget);
    expect(api.requests.any((r) => r.url.path.endsWith('/customer/me/wallet/held')), isTrue);
    expect(find.text('On its way to your bank'), findsOneWidget);
    expect(find.text('WD-11 · CIB •••• 4417'), findsOneWidget);
    expect(find.text('MOCK — this screen is not connected to the backend yet'), findsNothing);
    await _end(tester);
  });

  testWidgets('home shows today\'s prices and the quote from the backend, without MOCK flags', (tester) async {
    final api = await _start(tester);
    _go(tester, '/home');
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(find.text('21K 5,237'), findsOneWidget);
    expect(api.requests.any((r) => r.url.path.endsWith('/reference/gold-prices')), isTrue);
    expect(api.requests.any((r) => r.url.path.endsWith('/reference/quote') && r.url.queryParameters['karat'] == '21'), isTrue);
    expect(find.text('Prices are paused'), findsNothing);
    await _end(tester);
  });

  testWidgets('with no usable price the app says prices are paused, never a made-up figure', (tester) async {
    final api = FakeBackend()..pricesAvailable = false;
    await _start(tester, backend: api);
    _go(tester, '/home');
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(find.text('Prices are paused'), findsWidgets);
    expect(find.text('21K 5,237'), findsNothing);
    await _end(tester);
  });

  testWidgets('sign out of every device revokes every session and goes to sign-in', (tester) async {
    final api = await _start(tester);
    await signIn(tester);
    _go(tester, '/security');
    await _settle(tester);
    await _tap(tester, 'Sign out of every device');
    expect(find.textContaining('this one too'), findsOneWidget);
    await _tap(tester, 'Sign out everywhere');
    expect(api.loggedOutEverywhere, isTrue);
    expect(find.text('Sign in'), findsWidgets);
    await _end(tester);
  });

  testWidgets('Account shows the real counts of open orders and listings', (tester) async {
    final api = FakeBackend()
      ..orders = [
        FakeBackend.order('0199d000-0000-7000-8000-00000000000a', role: 'seller', actions: ['cancel']),
        FakeBackend.order('0199d000-0000-7000-8000-00000000000b', state: 'awaiting_balance', stage: 'pay', actions: ['pay']),
        FakeBackend.order('0199d000-0000-7000-8000-00000000000c', state: 'completed', stage: 'done'),
      ]
      ..listings = [FakeBackend.listing('l-1', 'live'), FakeBackend.listing('l-2', 'draft')];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/account');
    await _settle(tester);
    expect(find.text('1 selling, 1 buying'), findsOneWidget);
    expect(find.text('1 live of 2'), findsOneWidget);
    expect(find.text('One selling, one ready to collect'), findsNothing);
    await _end(tester);
  });

  // Backend spec 010: the sell flow uploads the files, creates the listing and sends it for review.
  testWidgets('sell flow: photos, description, branch and declaration, then the listing waits for approval', (tester) async {
    final api = await _start(tester);
    await signIn(tester);
    _go(tester, '/sell1');
    await _settle(tester);
    expect(find.text('Earrings'), findsOneWidget); // piece types come from the API
    await _tap(tester, 'Continue to photos');
    // One lab and one of its branches, chosen on this page (backend labs-and-certificate-costs).
    expect(find.text('Choose a branch to bring the piece to.'), findsOneWidget);
    await _tap(tester, 'Nasr City');
    await _tap(tester, 'Continue to photos');
    await _tap(tester, 'Continue to review');
    expect(find.text('Add the required photos before continuing.'), findsOneWidget);
    await _tap(tester, 'Full piece');
    await _tap(tester, 'Hallmark stamp');
    await _tap(tester, 'Continue to review');
    expect(find.text('Add a little more detail before continuing.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '21K gold ring, worn twice, small scratch on the inner band.');
    await _tap(tester, 'Continue to review');
    expect(find.text('Before it goes live'), findsOneWidget);

    await _tap(tester, 'Send for approval');
    expect(find.text('Confirm ownership to list the piece.'), findsOneWidget);
    expect(api.requests.any((r) => r.url.path.endsWith('/customer/me/listings') && r.method == 'POST'), isFalse);

    await _tap(tester, 'I confirm this piece is mine to sell and the details above are accurate.');
    await _tap(tester, 'Send for approval');
    // Two uploads, the create and the submit: let each answer arrive.
    for (var i = 0; i < 4; i++) {
      await _settle(tester, 100);
    }
    expect(find.text('Sent for approval'), findsOneWidget);
    await _tap(tester, 'OK');

    expect(api.uploads, ['listing_photo', 'listing_photo']);
    final create = api.requests.singleWhere((r) => r.url.path.endsWith('/customer/me/listings') && r.method == 'POST');
    expect(create.body, contains('"category":"gold"'));
    expect(create.body, contains('"piece_type_id":1'));
    expect(create.body, contains('"karat_code":21'));
    expect(create.body, contains('"stated_weight_g":"8.00"'));
    expect(create.body, contains('"making_charge_per_g":"300"'));
    expect(create.body, contains('"branch_option_ids":[1]'));
    expect(create.body, contains('"photo_tokens":["listing_photo-token-1","listing_photo-token-2"]'));
    expect(create.body, contains('"ownership_declaration_accepted":true'));
    expect(create.body, contains('"ownership_legal_doc_id":7'));
    expect(create.body, isNot(contains('asking_price')));
    expect(create.headers['Idempotency-Key'], isNotEmpty);
    final submit = api.requests.singleWhere((r) => r.url.path.endsWith('/submit'));
    expect(submit.headers['Idempotency-Key'], isNot(create.headers['Idempotency-Key']));

    expect(api.listings.single['state'], 'in_review');
    expect(find.text('Waiting for approval'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('my listings: the reviewer message with Fix and resend, and taking a live piece down', (tester) async {
    final api = FakeBackend()
      ..listings = [
        FakeBackend.listing('0199b000-0000-7000-8000-0000000000a1', 'changes_requested', staffMessage: 'The hallmark photo is blurred. Please retake it in daylight.'),
        FakeBackend.listing('0199b000-0000-7000-8000-0000000000a2', 'live'),
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/listings');
    await _settle(tester);

    expect(find.text('Changes needed'), findsOneWidget);
    expect(find.text('The hallmark photo is blurred. Please retake it in daylight.'), findsOneWidget);
    expect(find.text('Fix and resend'), findsOneWidget);
    expect(find.text('Live'), findsWidgets);
    expect(find.text('57,744 EGP'), findsOneWidget);

    await _tap(tester, 'Take it down', first: true);
    await _tap(tester, 'Take it down');
    final withdraw = api.requests.singleWhere((r) => r.url.path.endsWith('/withdraw'));
    expect(withdraw.headers['Idempotency-Key'], isNotEmpty);
    expect(api.listings[1]['state'], 'withdrawn');
    expect(find.text('Taken down'), findsOneWidget);

    // Fixing opens the sell flow with the listing's own details, and resends it.
    await _tap(tester, 'Fix and resend');
    expect(find.text('This cannot change once a listing exists. To sell something else, start a new listing.'), findsOneWidget);
    await _tap(tester, 'Continue to photos');
    expect(find.text('2 of 2 required added'), findsOneWidget);
    await _tap(tester, 'Continue to review');
    await _tap(tester, 'I confirm this piece is mine to sell and the details above are accurate.');
    await _tap(tester, 'Send for approval');
    expect(api.requests.any((r) => r.method == 'PATCH' && r.url.path.endsWith('a1')), isTrue);
    expect(api.listings[0]['state'], 'in_review');
    await _end(tester);
  });

  testWidgets('the market comes from the API: no seller, own piece marked, a piece that left says so', (tester) async {
    final api = await _start(tester);
    await _tap(tester, 'Look around first');
    _go(tester, '/browse');
    await _settle(tester);
    expect(find.textContaining('2 pieces.'), findsOneWidget);
    expect(find.text('Yours'), findsOneWidget);
    expect(api.requests.where((r) => r.url.path.endsWith('/market/listings')).every((r) => r.headers['Authorization'] == null), isTrue);

    await _tap(tester, '58,200 EGP');
    expect(find.textContaining('Small scratch on the inner band'), findsOneWidget);
    expect(find.text('Nasr City'), findsOneWidget);
    expect(find.text('Watch the video'), findsOneWidget);
    expect(find.text('Open the certificate'), findsNothing);
    expect(find.text('Identity verified'), findsNothing);
    expect(find.textContaining('Seller'), findsNWidgets(1)); // only the "Seller's description" label

    _go(tester, '/detail?id=0199a000-0000-7000-8000-0000000000ff');
    await _settle(tester);
    expect(find.text('This piece is no longer on the market'), findsOneWidget);
    await _end(tester);
  });

  // Backend spec 011: buy requests.
  testWidgets('send a buy request: the deposit terms, then the API figures on Request sent', (tester) async {
    final api = FakeBackend()..wallet = {'available': '20000.0000', 'held': '0.0000', 'total': '20000.0000', 'currency': 'EGP'};
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/detail?id=${FakeBackend.marketRingId}');
    await _settle(tester);
    expect(find.text('Deposit needed to send a request: 11,640 EGP'), findsOneWidget);
    // The code box is on the page itself; left empty, the request goes without a code.
    expect(find.text('Have a promo code?'), findsOneWidget);

    await _tap(tester, 'Send buy request');
    expect(find.textContaining('the deposit shown before I send this request'), findsOneWidget);
    await _tap(tester, 'Agree and send');

    final sent = api.requests.singleWhere((r) => r.method == 'POST' && r.url.path.endsWith('/customer/me/buy-requests'));
    expect(sent.headers['Idempotency-Key'], isNotEmpty);
    expect(jsonDecode(sent.body), {'listing_id': FakeBackend.marketRingId, 'confirm_locked_price': '58200.0000', 'deposit_legal_doc_id': 7});
    expect(find.text('Your request is with the seller'), findsOneWidget);
    expect(find.text('11,640 EGP'), findsOneWidget);
    expect(find.text('2nd, 1 ahead of you'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the buyer applies a code on the piece page, sees what it takes off, and it goes with the request', (tester) async {
    final api = FakeBackend()..wallet = {'available': '20000.0000', 'held': '0.0000', 'total': '20000.0000', 'currency': 'EGP'};
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/detail?id=${FakeBackend.marketRingId}');
    await _settle(tester);

    await tester.enterText(find.byType(TextField).first, 'nope');
    await _tap(tester, 'Apply');
    expect(find.text('This code is not active.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'gold10');
    await _tap(tester, 'Apply');
    expect(find.text('Discount, code GOLD10'), findsOneWidget);
    expect(find.text('− 500 EGP'), findsOneWidget);
    expect(find.text('57,700 EGP'), findsOneWidget);
    expect(find.text('Applied. It goes with your buy request.'), findsOneWidget);

    await _tap(tester, 'Send buy request');
    await _tap(tester, 'Agree and send');
    final sent = api.requests.singleWhere((r) => r.method == 'POST' && r.url.path.endsWith('/customer/me/buy-requests'));
    expect((jsonDecode(sent.body) as Map)['promo_code'], 'GOLD10');
    await _end(tester);
  });

  testWidgets('a buyer who owes a balance is sent to that order instead of a new request', (tester) async {
    const id = '0199d000-0000-7000-8000-000000000002';
    final api = FakeBackend()
      ..wallet = {'available': '50000.0000', 'held': '11640.0000', 'total': '61640.0000', 'currency': 'EGP'}
      ..orders = [FakeBackend.order(id, state: 'awaiting_balance', stage: 'pay', actions: ['pay'], amountDue: '46560.0000')];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/detail?id=${FakeBackend.marketRingId}');
    await _settle(tester);
    await _tap(tester, 'Send buy request');
    await _tap(tester, 'Agree and send');

    expect(find.text('Finish your open order first'), findsOneWidget);
    expect(find.text('Order DH-2026-000002 is waiting for you to pay the balance. Pay it, then you can ask for another piece.'), findsOneWidget);
    expect(api.buyRequests, isEmpty);
    await _tap(tester, 'Open the order');
    await _settle(tester);
    expect(api.requests.any((r) => r.method == 'GET' && r.url.path.endsWith('/customer/me/orders/$id')), isTrue);
    await _end(tester);
  });

  testWidgets('a short wallet opens You need a little more with the shortfall from the API', (tester) async {
    final api = FakeBackend()..wallet = {'available': '1000.0000', 'held': '0.0000', 'total': '1000.0000', 'currency': 'EGP'};
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/detail?id=${FakeBackend.marketRingId}');
    await _settle(tester);
    await _tap(tester, 'Send buy request');
    await _tap(tester, 'Agree and send');

    expect(find.text('You need a little more'), findsOneWidget);
    expect(find.text('10,640 EGP'), findsOneWidget);
    expect(api.buyRequests, isEmpty);
    await _tap(tester, 'Add funds');
    await _settle(tester);
    expect(tester.widget<TextField>(_field('How much do you want to add?')).controller!.text, '10,640');
    await _end(tester);
  });

  testWidgets('the piece page shows my place in line, and leaving gives the deposit back', (tester) async {
    final api = FakeBackend()..buyRequests = [FakeBackend.buyRequest('0199c000-0000-7000-8000-0000000000e1', FakeBackend.marketRingId, 'queued', place: 2, ahead: 1)];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/detail?id=${FakeBackend.marketRingId}');
    await _settle(tester);
    expect(find.textContaining('There is 1 buyer ahead of you.'), findsOneWidget);
    expect(find.text('Send buy request'), findsNothing);

    await _tap(tester, 'Leave the queue and get my deposit back');
    await _tap(tester, 'Leave and notify me');
    expect(api.buyRequests.single['state'], 'withdrawn_by_buyer');
    expect(api.buyRequests.single['notify_when_free'], isTrue);
    await _settle(tester); // the piece reloads: the market, then the requests
    expect(find.text('Send buy request'), findsOneWidget);
    await _end(tester);
  });

  // Backend listing-photo-sizes: the app asks for the smaller copy that fits the box.
  testWidgets('the piece page asks for the large copy of its photos, cards for the thumb', (tester) async {
    ApiImage.forgetRecent();
    final api = await _start(tester);
    _go(tester, '/detail?id=${FakeBackend.marketRingId}');
    await _settle(tester);
    final media = api.requests.where((r) => r.url.path.contains('/media/')).toList();
    expect(media, isNotEmpty);
    expect(media.map((r) => r.url.queryParameters['size']).toSet(), {'large'});

    _go(tester, '/browse');
    await _settle(tester);
    expect(api.requests.where((r) => r.url.path.contains('/media/')).map((r) => r.url.queryParameters['size']), contains('thumb'));
    await _end(tester);
  });

  // Backend spec 022: the seller changes the figure of a live piece; the Backend decides when.
  testWidgets('the seller changes the making charge of a live piece and sees the new price', (tester) async {
    const id = '0199b000-0000-7000-8000-0000000000c1';
    final api = FakeBackend()..listings = [FakeBackend.listing(id, 'live')];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/detail?id=$id&view=owner');
    await _settle(tester);
    expect(find.text('58,200 EGP'), findsOneWidget);

    await _tap(tester, 'Change making charge');
    expect(find.text('Making charge now'), findsOneWidget);
    expect(find.text('This is already the price.'), findsNothing);

    await tester.enterText(find.byType(TextField), '250');
    await tester.pump();
    await _tap(tester, 'Save');

    final change = api.requests.singleWhere((r) => r.url.path.endsWith('/price'));
    expect(change.method, 'POST');
    expect(jsonDecode(change.body), {'making_charge_per_g': '250'});
    expect(change.headers['Idempotency-Key'], isNotEmpty);
    expect(api.listings.single['making_charge_per_g'], '250.0000');

    // Back on the piece page, loaded again with the new price.
    await _settle(tester);
    expect(find.text('57,800 EGP'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the price form says why the backend refused, and the same figure is not sent as new', (tester) async {
    const id = '0199b000-0000-7000-8000-0000000000c2';
    final api = FakeBackend()..listings = [FakeBackend.listing(id, 'live')];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/editprice?id=$id');
    await _settle(tester);

    await tester.enterText(find.byType(TextField), '300');
    await tester.pump();
    await _tap(tester, 'Save');
    expect(find.text('This is already the price.'), findsOneWidget);

    api.priceRefusal = 'listing_has_requests';
    await tester.enterText(find.byType(TextField), '280');
    await tester.pump();
    await _tap(tester, 'Save');
    expect(find.text("Someone has already asked to buy this piece, so its price can't change."), findsOneWidget);
    await _end(tester);
  });

  testWidgets('a piece that is not open for a price change shows no button, and a reserved one says why', (tester) async {
    const live = '0199b000-0000-7000-8000-0000000000c3';
    const reserved = '0199b000-0000-7000-8000-0000000000c4';
    final api = FakeBackend()
      ..listings = [
        {...FakeBackend.listing(live, 'live'), 'can_change_price': false},
        {...FakeBackend.listing(reserved, 'reserved'), 'queue_count': 1, 'order': null},
      ]
      ..queues = {reserved: []};
    await _start(tester, backend: api);
    await signIn(tester);

    // Approved for market makers: the backend says no, the app shows nothing to press.
    _go(tester, '/detail?id=$live&view=owner');
    await _settle(tester);
    expect(find.text('Change making charge'), findsNothing);

    _go(tester, '/listings');
    await _settle(tester);
    _go(tester, '/detail?id=$reserved&view=owner');
    await _settle(tester);
    expect(find.text('Change making charge'), findsNothing);
    expect(find.text("Someone is in line for this piece, so its price can't change. You can change it again if the line empties."), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the seller accepts the first in line at a branch they named', (tester) async {
    const id = '0199b000-0000-7000-8000-0000000000b1';
    final api = FakeBackend()
      ..listings = [
        {...FakeBackend.listing(id, 'reserved'), 'queue_count': 2, 'order': null},
      ]
      ..queues = {
        id: [
          {
            'id': '0199c000-0000-7000-8000-0000000000f1',
            'place_in_line': 1,
            'queue_position': 1,
            'is_head': true,
            'buyer': {'display_ref': '4417'},
            'locked_total_price': '58200.0000',
            'requested_at': '2026-09-30T19:00:00+03:00',
            'seller_reply_deadline': '2026-10-02T19:00:00+03:00',
          },
          {
            'id': '0199c000-0000-7000-8000-0000000000f2',
            'place_in_line': 2,
            'queue_position': 2,
            'is_head': false,
            'buyer': {'display_ref': '5528'},
            'locked_total_price': '58200.0000',
            'requested_at': '2026-09-30T19:30:00+03:00',
            'seller_reply_deadline': '2026-10-02T19:00:00+03:00',
          },
        ],
      };
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/detail?id=$id&view=owner');
    await _settle(tester);
    // Owner note 2026-10-26: two buyers wait, but the seller sees only the first request, never how many.
    expect(find.textContaining(RegExp(r'\d+ buyers? (are )?in line')), findsNothing);
    expect(find.text('Buyers in line'), findsNothing);
    expect(find.text('A buy request still waiting'), findsWidgets);
    expect(find.text('4417'), findsOneWidget);
    expect(find.text('5528'), findsNothing);

    // The piece has its one branch: the seller confirms and names none.
    await _tap(tester, 'Accept');
    expect(find.textContaining('Bring the piece to Nasr City'), findsOneWidget);
    await tester.tap(find.text('Accept').last);
    await _settle(tester);
    final accept = api.requests.singleWhere((r) => r.url.path.endsWith('/accept'));
    expect(jsonDecode(accept.body), {'buy_request_id': '0199c000-0000-7000-8000-0000000000f1'});
    expect(api.listings.single['state'], 'accepted');
    await _settle(tester); // the listing reloads
    expect(find.textContaining('order DH-2026-000001'), findsOneWidget);
    await _end(tester);
  });

  // Backend spec 008: the wallet and its history come from the API.
  testWidgets('the wallet shows the API figures and one labelled row per movement', (tester) async {
    final api = FakeBackend()
      ..wallet = {'available': '600.0000', 'held': '400.0000', 'total': '1000.0000', 'currency': 'EGP'}
      ..walletRows = [
        {
          'id': 't2',
          'kind': 'deposit_hold',
          'created_at': '2026-09-26T19:22:00+03:00',
          'available_change': '-400.0000',
          'held_change': '400.0000',
          'available_after': '600.0000',
          'held_after': '400.0000',
          'reference': null,
        },
        {
          'id': 't1',
          'kind': 'topup',
          'created_at': '2026-09-24T14:02:00+03:00',
          'available_change': '1000.0000',
          'held_change': '0.0000',
          'available_after': '1000.0000',
          'held_after': '0.0000',
          'reference': null,
        },
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/wallet');
    await _settle(tester);

    expect(find.text('600 EGP'), findsWidgets);
    expect(find.text('400 EGP'), findsWidgets);
    expect(find.text('1,000 EGP'), findsWidgets);
    expect(find.text('Deposit held on a purchase'), findsOneWidget);
    expect(find.text('Added by bank transfer'), findsOneWidget);
    expect(find.text('- 400 EGP'), findsOneWidget);
    expect(find.text('+ 1,000 EGP'), findsOneWidget);
    expect(api.requests.any((r) => r.url.path.endsWith('/customer/me/wallet/transactions')), isTrue);
    await _end(tester);
  });

  // Backend spec 009: add funds is a manual transfer; the notice appears as waiting.
  testWidgets('add funds shows the live accounts and reference, and files a notice listed as waiting', (tester) async {
    final api = await _start(tester);
    await signIn(tester);
    _go(tester, '/addfunds');
    await _settle(tester);

    expect(find.text('DAHAB-396233'), findsOneWidget);
    expect(find.text('1000 4417 2026'), findsOneWidget);
    await _tap(tester, 'InstaPay', first: true);
    expect(find.text('dahab@instapay'), findsOneWidget);
    expect(find.text('70,000 EGP'), findsOneWidget);

    await tester.enterText(_field('How much do you want to add?'), '20000');
    await tester.pump();
    // The receipt is required: nothing is sent without it.
    await _tap(tester, "I've sent the transfer");
    expect(find.text('Add a screenshot or receipt of your transfer first.'), findsOneWidget);
    expect(api.requests.any((r) => r.url.path.endsWith('/customer/me/wallet/topups') && r.method == 'POST'), isFalse);
    await _tap(tester, 'Add a screenshot or receipt');
    await _tap(tester, "I've sent the transfer");
    final submit = api.requests.lastWhere((r) => r.url.path.endsWith('/customer/me/wallet/topups') && r.method == 'POST');
    expect(submit.body, contains('"receipt_upload_token":"receipt-token-1"'));
    expect(submit.body, contains('"receiving_account_id":2'));
    expect(submit.body, contains('"amount":"20000"'));
    expect(submit.headers['Idempotency-Key'], matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(find.text('Thanks'), findsOneWidget);
    await _tap(tester, 'OK');

    expect(find.text('Your top-ups'), findsWidgets);
    expect(find.textContaining('TOP-128'), findsOneWidget);
    expect(find.textContaining('Waiting to be matched'), findsOneWidget);
    // InstaPay shows a 0.5% fee: about 19,900 EGP should arrive.
    expect(find.textContaining('About 19,900 EGP reaches your wallet'), findsOneWidget);

    await _tap(tester, 'Cancel');
    await _tap(tester, 'Cancel it');
    expect(find.textContaining('You cancelled it'), findsOneWidget);
    expect(api.topUps.single['status'], 'cancelled');
    await _end(tester);
  });

  testWidgets('a suspended customer cannot add money but still sees their top-ups', (tester) async {
    final api = FakeBackend()..suspendedReason = 'other';
    api.topUps = [
      {
        'id': 'tu-1',
        'number': 'TOP-7',
        'method': 'bank_transfer',
        'reference': 'DAHAB-396233',
        'status': 'credited',
        'claimed_amount': '5000.0000',
        'credited_amount': '5000.0000',
        'has_receipt': false,
        'submitted_at': '2026-09-20T10:00:00+03:00',
        'credited_at': '2026-09-20T12:00:00+03:00',
        'reject_reason': null,
        'can_cancel': false,
      },
    ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/addfunds');
    await _settle(tester);
    expect(find.text('This account is suspended. Contact us for help.'), findsOneWidget);
    expect(find.text('DAHAB-396233'), findsNothing);
    expect(api.requests.any((r) => r.url.path.endsWith('/customer/me/wallet/topups') && r.method == 'POST'), isFalse);

    _go(tester, '/topups');
    await _settle(tester);
    expect(find.textContaining('TOP-7'), findsOneWidget);
    expect(find.textContaining('Added to your wallet'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('an empty wallet says so, and an unverified customer is told to verify first', (tester) async {
    await _start(tester);
    await signIn(tester);
    _go(tester, '/wallet');
    await _settle(tester);
    expect(find.text('No movements yet.'), findsOneWidget);
    expect(find.text('0 EGP'), findsWidgets);
    await _end(tester);

    await _start(tester, backend: FakeBackend()..pendingAccount = true);
    await signIn(tester);
    _go(tester, '/wallet');
    await _settle(tester);
    expect(find.textContaining('Verify your identity before doing this'), findsOneWidget);
    expect(find.text('No movements yet.'), findsOneWidget);
    await _end(tester);
  });

  // ---- backend spec 013: payout accounts and withdrawals ----

  testWidgets('bank accounts: the account in use, one under review, one refused with the reason, and the recent changes', (tester) async {
    final api = FakeBackend()
      ..payoutAccounts = [
        FakeBackend.payoutAccount('pa-a', inUse: true),
        FakeBackend.payoutAccount('pa-b', bank: 'NBE', last4: '9001', state: 'pending_review'),
        FakeBackend.payoutAccount('pa-c', bank: 'QNB', last4: '5555', state: 'refused', refusal: 'name_shortened'),
      ]
      ..payoutChanges = [
        {
          'kind': 'verified',
          'account': {'bank_name': 'CIB', 'number_masked': '•••• 4417'},
          'at': '2026-05-12T12:00:00+03:00',
          'by': 'dahab',
        },
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/bank');
    await _settle(tester);

    expect(find.text('CIB, account ending 4417'), findsOneWidget);
    expect(find.text('In use'), findsOneWidget);
    expect(find.text('Under review'), findsOneWidget);
    expect(find.text('Refused'), findsOneWidget);
    expect(find.text('The name is shortened. Use your full name as written on your ID.'), findsOneWidget);
    expect(find.text('Name checked against your ID'), findsOneWidget);

    await _tap(tester, 'Cancel this request');
    await _tap(tester, 'Cancel the request');
    expect(api.payoutAccounts.any((a) => a['id'] == 'pa-b'), isFalse);
    final remove = api.requests.lastWhere((r) => r.url.path.endsWith('/pa-b/remove'));
    expect(remove.headers['Idempotency-Key'], isNotEmpty);
    expect(find.text('NBE, account ending 9001'), findsNothing);
    await _end(tester);
  });

  testWidgets('add a bank account: field errors from the API, then the declaration and Sent for review', (tester) async {
    final api = await _start(tester);
    await signIn(tester);
    _go(tester, '/bankadd');
    await _settle(tester);

    expect(find.text('I confirm this bank account is in my own name and the details are correct.'), findsOneWidget);
    await tester.enterText(_field('Bank'), 'CIB');
    await tester.enterText(_field('Account holder name'), 'Mona Hassan Ibrahim');
    await tester.enterText(_field('Account number or IBAN'), '123');
    await _tap(tester, 'I confirm this bank account is in my own name and the details are correct.');
    await _tap(tester, 'Send for review');
    expect(find.text('Enter an Egyptian IBAN or a bank account number.'), findsOneWidget);

    await tester.enterText(_field('Account number or IBAN'), 'EG38 0019 0005 0000 0000 2631 8000 2');
    await _tap(tester, 'Send for review');
    expect(find.text('Sent for review'), findsOneWidget);
    final add = api.requests.lastWhere((r) => r.method == 'POST' && r.url.path.endsWith('/customer/me/payout-accounts'));
    final body = jsonDecode(add.body) as Map<String, dynamic>;
    expect(body['declaration_id'], 9);
    expect(body['declaration_accepted'], isTrue);
    expect(add.headers['Idempotency-Key'], isNotEmpty);
    expect(api.payoutAccounts.single['state'], 'pending_review');
    await _end(tester);
  });

  testWidgets('switching the account in use cancels the open withdrawal and shows the pause', (tester) async {
    final api = FakeBackend()
      ..wallet = {'available': '900.0000', 'held': '100.0000', 'held_on_orders': '0.0000', 'pending_withdrawals': '100.0000', 'total': '1000.0000', 'currency': 'EGP'}
      ..payoutAccounts = [FakeBackend.payoutAccount('pa-a', inUse: true), FakeBackend.payoutAccount('pa-b', bank: 'NBE', last4: '9001')]
      ..withdrawals = [
        {
          'id': 'wd-11',
          'number': 'WD-11',
          'amount': '100.0000',
          'state': 'requested',
          'on_hold': false,
          'hold_message': null,
          'account': {'bank_name': 'CIB', 'number_masked': '•••• 4417'},
          'requested_at': '2026-10-02T10:00:00+03:00',
          'released_at': null,
          'value_date': null,
          'rejection_reason': null,
          'cancelled_by_change': false,
          'can_cancel': true,
        },
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/bank');
    await _settle(tester);

    await _tap(tester, 'Use this one');
    expect(find.text('Use this account'), findsOneWidget);
    await _tap(tester, 'Use this one');
    expect(find.text('Withdrawals cancelled'), findsOneWidget);
    expect(find.textContaining('WD-11'), findsOneWidget);
    await _tap(tester, 'OK');
    expect(find.textContaining('Withdrawals are paused until'), findsWidgets);
    expect(api.withdrawals.single['state'], 'cancelled');

    _go(tester, '/withdraw');
    await _settle(tester);
    expect(find.textContaining('Withdrawals are paused until'), findsOneWidget);
    expect(find.text('NBE, account ending 9001'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('withdraw: send the email link, wait, confirmed, then the request; the wallet shows it on its way and it can be cancelled', (tester) async {
    final api = FakeBackend()
      ..wallet = {'available': '30000.0000', 'held': '0.0000', 'held_on_orders': '0.0000', 'pending_withdrawals': '0.0000', 'total': '30000.0000', 'currency': 'EGP'}
      ..payoutAccounts = [FakeBackend.payoutAccount('pa-a', inUse: true)];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/withdraw');
    await _settle(tester);

    expect(find.text('30,000 EGP'), findsOneWidget);
    expect(find.text('CIB, account ending 4417'), findsOneWidget);
    expect(find.text('Code sent to your phone'), findsNothing);

    await _tap(tester, '10,000');
    await _tap(tester, 'Withdraw', first: false);
    expect(find.text('Confirm from your email first: tap Send the link.'), findsOneWidget);

    await _tap(tester, 'Send the link to your email');
    expect(find.text('Waiting'), findsOneWidget);
    final sent = api.requests.lastWhere((r) => r.url.path.endsWith('/withdrawals/confirmations'));
    expect(jsonDecode(sent.body), {'amount': '10000', 'payout_account_id': 'pa-a'});

    api.openEmailLink(api.confirmations.keys.single);
    await tester.pump(const Duration(seconds: 5));
    await _settle(tester);
    expect(find.text('Confirmed'), findsOneWidget);

    await _tap(tester, 'Withdraw', first: false);
    expect(find.text('Withdrawal requested'), findsOneWidget);
    final submit = api.requests.lastWhere((r) => r.method == 'POST' && r.url.path.endsWith('/customer/me/withdrawals'));
    expect(submit.headers['Idempotency-Key'], isNotEmpty);
    expect((jsonDecode(submit.body) as Map)['confirmation_id'], api.confirmations.keys.single);
    await _tap(tester, 'OK');

    _go(tester, '/wallet');
    await _settle(tester);
    expect(find.text('On its way to your bank'), findsOneWidget);
    expect(find.text('10,000 EGP'), findsWidgets);
    expect(find.text('10,000 EGP · WD-12'), findsOneWidget);
    await _tap(tester, 'Cancel the withdrawal');
    await _tap(tester, 'Cancel the withdrawal');
    expect(api.withdrawals.single['state'], 'cancelled');
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('On its way to your bank'), findsNothing);
    await _end(tester);
  });

  testWidgets('the email link page confirms without signing in, and a used link says so', (tester) async {
    final api = FakeBackend()..confirmations['c1'] = {'id': 'c1', 'state': 'sent', 'amount': '42000.0000', 'account_id': 'pa-a', 'token': 'token-abcdefghijklmnopqrstuvwxyz'};
    await _start(tester, backend: api);
    _go(tester, '/withdraw-confirm?token=token-abcdefghijklmnopqrstuvwxyz');
    await _settle(tester);
    expect(find.text('42,000 EGP'), findsOneWidget);
    expect(find.text('CIB ••4417'), findsOneWidget);
    await _tap(tester, 'Confirm this withdrawal');
    expect(api.confirmations['c1']!['state'], 'confirmed');
    expect(find.text('Back to Withdraw'), findsOneWidget);
    expect(api.requests.last.headers['Authorization'], isNull);

    await _end(tester);

    api.confirmations['c1']!['state'] = 'used';
    await _start(tester, backend: api);
    _go(tester, '/withdraw-confirm?token=token-abcdefghijklmnopqrstuvwxyz');
    await _settle(tester);
    expect(find.text('This link has expired'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('withdraw in Arabic', (tester) async {
    final api = FakeBackend()
      ..wallet = {'available': '30000.0000', 'held': '0.0000', 'total': '30000.0000', 'currency': 'EGP'}
      ..payoutAccounts = [FakeBackend.payoutAccount('pa-a', inUse: true)]
      ..pauseUntil = '2099-10-05T10:00:00+03:00';
    await _start(tester, backend: api);
    await signIn(tester);
    final lang = tester.element(find.byType(Navigator).first).read<LangController>()..setLang(AppLang.ar);
    _go(tester, '/withdraw');
    await _settle(tester);
    expect(lang.isArabic, isTrue);
    expect(find.text('ابعت اللينك على إيميلك'), findsOneWidget);
    expect(find.text('شخص بيراجع كل سحبة. بتوصل خلال يوم عمل. من غير أي رسوم من دهب.'), findsOneWidget);
    // The pause date with the Arabic month name.
    expect(find.textContaining('السحب واقف لحد'), findsOneWidget);
    expect(find.textContaining('أكتوبر'), findsOneWidget);
    expect(find.textContaining('Oct'), findsNothing);
    await _end(tester);
  });

  testWidgets('Help shows the published questions, and each expands and collapses (spec 019)', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeBackend()
      ..appTextsVersion = 1
      ..appFaq = [
        {
          'key': 'help.faq.jeweller',
          'position': 1,
          'question': {'en': 'Why would I get more than a jeweller?', 'ar': 'ليه هاخد أكتر من الصايغ؟'},
          'answer': {'en': 'A jeweller melts the piece, so he pays for the metal only.', 'ar': 'الصايغ بيدوّب القطعة.'},
        },
      ];
    final lang = (await tester.runAsync(LangController.load))!;
    await tester.pumpWidget((await tester.runAsync(() => testApp(lang, backend: api, liveTexts: true)))!);
    await tester.pump(const Duration(milliseconds: 300));
    _go(tester, '/help');
    await _settle(tester);
    expect(find.textContaining('A jeweller melts the piece'), findsNothing);
    await _tap(tester, 'Why would I get more than a jeweller?');
    expect(find.textContaining('A jeweller melts the piece'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('Help with nothing published says so and offers Contact us', (tester) async {
    await _start(tester);
    _go(tester, '/help');
    await _settle(tester);
    expect(find.text('Nothing here yet. Contact us if you have a question.'), findsOneWidget);
    expect(find.text('Contact us'), findsWidgets);
    await _end(tester);
  });

  // ---- backend testing fixes: the identity state, sending the ID again, the sell gate, inbox links ----

  testWidgets('Account says "Upload again" with the reasons, the ID is sent again, then it waits for review', (tester) async {
    final api = FakeBackend()
      ..pendingAccount = true
      ..verification = FakeBackend.identityState('needs_resubmission', reasons: ['card_expired'], note: 'Use a card that is still valid.');
    await _start(tester, backend: api);
    await signIn(tester);
    await _tap(tester, 'Account');
    expect(find.text('Upload again'), findsWidgets);

    await _tap(tester, 'National ID');
    expect(find.text('Send for review'), findsOneWidget);
    expect(find.textContaining('The card has expired'), findsOneWidget);
    expect(find.text('Use a card that is still valid.'), findsOneWidget);

    await _tap(tester, 'Send for review');
    expect(find.text('Add the photos of your ID first.'), findsOneWidget);

    await _tap(tester, 'Front');
    await _tap(tester, 'Back');
    await _tap(tester, 'Send for review');

    expect(api.uploads.where((p) => p == 'identity'), hasLength(2));
    expect(api.identitySubmissions.single, {'doc_kind': 'egyptian_id', 'front_upload_token': 'identity-token-1', 'back_upload_token': 'identity-token-2'});
    expect(find.text('Waiting for review'), findsOneWidget);
    expect(find.text('Send for review'), findsNothing);
    await _end(tester);
  });

  testWidgets('a waiting customer sees the new state after a refresh (approved meanwhile)', (tester) async {
    final api = FakeBackend()..pendingAccount = true;
    await _start(tester, backend: api);
    await signIn(tester);
    await _tap(tester, 'Account');
    expect(find.text('Waiting for review'), findsWidgets);

    // Staff verify the ID; the app learns it on its next reload (resume, inbox, a refusal).
    api
      ..pendingAccount = false
      ..verification = FakeBackend.identityState('verified');
    final auth = Provider.of<AuthController>(tester.element(find.byType(Navigator).first), listen: false);
    await tester.runAsync(() => auth.refreshVerification(force: true));
    await _settle(tester);
    expect(find.text('Identity verified'), findsOneWidget);
    expect(find.text('Waiting for review'), findsNothing);
    await _end(tester);
  });

  testWidgets('sell step 1 says to verify first instead of showing the form', (tester) async {
    await _start(tester, backend: FakeBackend()..pendingAccount = true);
    await signIn(tester);
    _go(tester, '/sell1');
    await _settle(tester);
    expect(find.text('We are checking your ID'), findsOneWidget);
    expect(find.text('What are you selling'), findsNothing);
    await _end(tester);

    await _start(
      tester,
      backend: FakeBackend()
        ..pendingAccount = true
        ..verification = FakeBackend.identityState('needs_resubmission', reasons: ['blurred_or_glare']),
    );
    await signIn(tester);
    _go(tester, '/sell1');
    await _settle(tester);
    expect(find.text('Send your ID again to sell'), findsOneWidget);
    expect(find.textContaining('The photo is blurred or has glare'), findsOneWidget);
    await _tap(tester, 'Upload your ID again');
    expect(find.text('Send for review'), findsOneWidget);
    await _end(tester);
  });

  // Backend spec 019 US7: staff may hide the Rapaport suggestion beside a diamond price.
  testWidgets('sell step 1 hides the diamond suggestion when the switch is off', (tester) async {
    await _start(tester);
    await signIn(tester);
    _go(tester, '/sell1');
    await _settle(tester);
    await _tap(tester, 'Diamond');
    expect(find.text('Suggested price for this stone'), findsOneWidget);

    Provider.of<TextsController>(tester.element(find.byType(Navigator).first), listen: false)
        .seedControlsForTest(const AppControls(visibility: {'rapaport_reference': false}));
    await _settle(tester);
    expect(find.text('Suggested price for this stone'), findsNothing);
    expect(find.text('You ask'), findsOneWidget); // the seller still sets the price
    await _end(tester);
  });

  testWidgets('sell step 1 needs the certificate uploaded when a lab or another lab is chosen', (tester) async {
    await _start(tester);
    await signIn(tester);
    _go(tester, '/sell1');
    await _settle(tester);
    await _tap(tester, 'Diamond');
    await tester.ensureVisible(find.text('IGI').first);
    for (final lab in ['IGI', 'Another lab']) {
      await _tap(tester, lab);
      await _tap(tester, 'Continue to photos');
      expect(find.text('Upload the stone certificate, or choose No certificate.'), findsOneWidget);
      expect(find.text('Photos'), findsNothing);
    }

    await _tap(tester, 'No certificate');
    await _tap(tester, 'Nasr City');
    expect(find.text('Upload the stone certificate, or choose No certificate.'), findsNothing);
    await _tap(tester, 'Continue to photos');
    expect(find.text('Photos'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('a rejected customer cannot send again and is sent to customer service', (tester) async {
    final api = FakeBackend()
      ..pendingAccount = true
      ..verification = FakeBackend.identityState('rejected', reasons: ['name_does_not_match'], note: 'The name is not yours.');
    await _start(tester, backend: api);
    await signIn(tester);
    await _tap(tester, 'Account');
    expect(find.text('Not approved'), findsWidgets);

    await _tap(tester, 'National ID');
    expect(find.text('Your ID was not approved'), findsOneWidget);
    expect(find.textContaining('The name does not match your account'), findsOneWidget);
    expect(find.text('The name is not yours.'), findsOneWidget);
    expect(find.text('Send for review'), findsNothing);
    await _tap(tester, 'Contact customer service');
    expect(find.text('Contact us'), findsWidgets);
    expect(api.identitySubmissions, isEmpty);

    _go(tester, '/sell1');
    await _settle(tester);
    expect(find.text('Your ID was not approved'), findsOneWidget);
    expect(find.text('What are you selling'), findsNothing);
    await _end(tester);
  });

  testWidgets('inbox items open the right screen by type and link', (tester) async {
    const owner1 = 'b1000000-0000-4000-8000-000000000001';
    const owner2 = 'b1000000-0000-4000-8000-000000000002';
    const market3 = 'b1000000-0000-4000-8000-000000000003';
    const order4 = 'c1000000-0000-4000-8000-000000000004';
    Map<String, dynamic> item(String n, String type, String kind, String? id) => {
      'id': '1a000000-0000-4000-8000-00000000000$n',
      'type': type,
      'link': {'kind': kind, 'id': id},
      'title_en': 'Item $n',
      'title_ar': 'Item $n',
      'body_en': 'Body $n',
      'body_ar': 'Body $n',
      'created_at': '2026-10-06T09:00:00+03:00',
      'read_at': '2026-10-06T09:30:00+03:00',
    };
    final api = FakeBackend()
      ..inbox = [
        item('1', 'listing.changes_requested', 'listing', owner1),
        item('2', 'buy_request.new_request', 'listing', owner2),
        item('3', 'buy_request.free_again', 'listing', market3),
        item('4', 'buy_request.accepted', 'order', order4),
        item('5', 'account.verified', 'account', null),
      ];
    await _start(tester, backend: api);
    await signIn(tester);

    Future<void> open(String title) async {
      _go(tester, '/inbox');
      await _settle(tester);
      api.requests.clear();
      await _tap(tester, title);
    }

    bool asked(bool Function(Uri u) test) => api.requests.any((r) => test(r.url));

    // A seller's listing message and a new request open their own piece, never the market.
    await open('Item 1');
    expect(asked((u) => u.path.endsWith('/customer/me/listings/$owner1')), isTrue);
    expect(asked((u) => u.path.endsWith('/market/listings/$owner1')), isFalse);
    await open('Item 2');
    expect(asked((u) => u.path.endsWith('/customer/me/listings/$owner2')), isTrue);
    // "Free again" is for a buyer: the market piece.
    await open('Item 3');
    expect(asked((u) => u.path.endsWith('/market/listings/$market3')), isTrue);
    // The buyer's accepted request opens the new order.
    await open('Item 4');
    expect(asked((u) => u.path.endsWith('/customer/me/orders/$order4')), isTrue);
    // Any account message reloads the customer and opens Account.
    await open('Item 5');
    expect(asked((u) => u.path.endsWith('/customer/auth/me')), isTrue);
    expect(find.text('National ID'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('an "upload again" inbox item opens the re-upload screen', (tester) async {
    final api = FakeBackend()
      ..pendingAccount = true
      ..verification = FakeBackend.identityState('needs_resubmission', reasons: ['card_cut_off'])
      ..inbox = [
        {
          'id': '1a000000-0000-4000-8000-000000000009',
          'type': 'account.resubmission_requested',
          'link': {'kind': 'account', 'id': null},
          'title_en': 'Please upload your ID again',
          'title_ar': 'Please upload your ID again',
          'body_en': 'The card was cut off.',
          'body_ar': 'The card was cut off.',
          'created_at': '2026-10-06T09:00:00+03:00',
          'read_at': null,
        },
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/inbox');
    await _settle(tester);
    await _tap(tester, 'Please upload your ID again');
    expect(find.text('Send for review'), findsOneWidget);
    expect(find.textContaining('Part of the card is cut off'), findsOneWidget);
    await _end(tester);
  });

  // ---- wallet statement PDF (items 10–11) ----

  testWidgets('the statement downloads the PDF from the backend for the chosen period', (tester) async {
    final api = FakeBackend();
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/wallet');
    await _settle(tester);

    await _tap(tester, 'Download');
    expect(find.text('Download PDF'), findsOneWidget);
    await _tap(tester, 'Last 30 days');
    await _tap(tester, 'Download PDF');

    final q = api.statementQueries.single;
    final from = DateTime.parse(q['from']!);
    final to = DateTime.parse(q['to']!);
    expect(to.difference(from).inDays, 29);
    expect(find.textContaining('Mona Hassan Ibrahim'), findsNothing);
    await _end(tester);
  });

  testWidgets('the history says when it shows only the latest movements', (tester) async {
    final api = FakeBackend()
      ..walletHasMore = true
      ..walletRows = [
        {
          'id': 't1',
          'kind': 'topup',
          'created_at': '2026-09-24T14:02:00+03:00',
          'available_change': '10.0000',
          'held_change': '0.0000',
          'available_after': '10.0000',
          'held_after': '0.0000',
          'reference': null,
        },
      ];
    await _start(tester, backend: api);
    await signIn(tester);
    _go(tester, '/wallet');
    await _settle(tester);
    expect(find.text('Showing the latest 8 movements. Download the statement to see older ones.'), findsOneWidget);
    await _end(tester);
  });
}
