import 'package:dahab_app/core/i18n/i18n.dart';
import 'package:flutter_test/flutter_test.dart';

/// The piece page's price box, deposit line and the seller's line read in Arabic,
/// not half in English (2026-11-25).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('piece page lines with numbers have Arabic', () async {
    final lang = await LangController.load();
    lang.setLang(AppLang.ar);

    expect(lang.t('Deposit needed to send a request: 10,609.81 EGP'), 'العربون المطلوب عشان تبعت طلب: 10,609.81 جنيه');
    expect(lang.t('Deposit needed to send a request: 10,610 EGP'), 'العربون المطلوب عشان تبعت طلب: 10,610 جنيه');
    expect(lang.t('Gold, 8.00 g at 6,131'), 'الدهب، 8.00 جرام بسعر 6,131 للجرام');
    expect(lang.t('Making charge, 500 per gram'), 'المصنعية، 500 للجرام');
    expect(lang.t('Seller 915936, member since ديسمبر 2026'), 'بائع 915936، عضو من ديسمبر 2026');
    expect(
      lang.t('Dahab cancelled sale DH-2026-000041: Damaged clasp. The buyer had their deposit back. This does not count against you.'),
      'دهب لغت البيعة DH-2026-000041: Damaged clasp. المشتري رجعله عربونه. ده مش محسوب عليك.',
    );
  });

  test("the seller's line on the piece page has Arabic", () async {
    final lang = await LangController.load();
    lang.setLang(AppLang.ar);

    for (final en in [
      'Nobody is in line right now.',
      'A buy request at',
      'From buyer',
      'Choose where to take the piece',
      'Your deadline is counted in working hours at the branch you pick.',
      'Before you send',
      'The buy requests could not be loaded. Try again.',
      "If you accept, the price is fixed and you have 12 working hours to reach the branch. If you decline, the buyer's deposit is released.",
    ]) {
      expect(lang.arabicFor(en), isNotNull, reason: en);
    }
  });
}
