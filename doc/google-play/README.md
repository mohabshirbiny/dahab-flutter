# Google Play — what to fill in

Everything the Play Console asks for the customer app, ready to paste. The store texts are in
English (the default listing, `en-GB`); an Arabic translation follows. Images are in this folder.

| File | Where it goes |
|---|---|
| `store-icon-512.png` | Store listing → App icon (512 × 512 PNG) |
| `feature-graphic-1024x500.png` | Store listing → Feature graphic (1024 × 500) |

Phone screenshots (2–8, 9:16, at least 1080 px a side) are taken from the app on the review
accounts once App access is ready — see "Still to do".

---

## 1. Store listing

**App name** (30 max)

```
Dahab
```

**Short description** (80 max)

```
Buy and sell gold pieces safely, checked at a Dahab branch before you pay.
```

**Full description** (4000 max)

```
Dahab is a marketplace for buying and selling gold in Egypt, where every piece is checked by Dahab before money changes hands.

SELL A PIECE
Photograph your gold or diamond piece, enter its weight, karat and making charge, and see what you would receive before you list it. Dahab reviews every listing before it goes live. When a buyer is ready, you accept the request and bring the piece to a Dahab branch.

BUY WITH CONFIDENCE
Browse live pieces with their photos, karat, weight and the current price, which follows the gold rate. Send a buy request with a small deposit to hold your place. Dahab weighs and inspects the piece at the branch; you pay the balance only after it passes, and collect it at the branch with your own code.

YOUR WALLET
Add money by bank transfer, follow every movement, see what is held on open orders, and withdraw to your own bank account with an email confirmation. Download your statement as a PDF.

LIVE GOLD PRICES
Follow the gold rate by karat, and use the calculator to see what a piece is worth today.

SAFE BY DESIGN
• Your identity is verified once before you trade.
• A code is sent when you sign in on a new device.
• The money for a sale is held by Dahab until the piece is handed over.
• Tax invoices for every completed sale.
• Report a problem on an order and Dahab answers it.

Dahab is available in Arabic and English.
```

**Arabic translation** (add language `ar` → Translations)

Short description:

```
بِع واشترِ الذهب بأمان، مع فحص كل قطعة في فرع دهب قبل الدفع.
```

Full description:

```
دهب سوق لبيع الذهب وشرائه في مصر، تُفحص فيه كل قطعة قبل انتقال الأموال.

بِع قطعتك
صوِّر قطعتك من الذهب أو الألماس، وأدخل وزنها وعيارها ومصنعيتها، واطّلع على المبلغ الذي ستحصل عليه قبل عرضها. يراجع دهب كل إعلان قبل نشره، وعندما يطلب أحد المشترين القطعة، توافق على الطلب وتسلّمها في أحد فروع دهب.

اشترِ بثقة
تصفّح القطع المعروضة بصورها وعيارها ووزنها وسعرها الحالي الذي يتغير مع سعر الذهب. أرسل طلب شراء بعربون صغير يحجز لك مكانك. يزن دهب القطعة ويفحصها في الفرع، ولا تدفع باقي الثمن إلا بعد اجتيازها الفحص، ثم تستلمها من الفرع باستخدام الرمز الخاص بك.

محفظتك
اشحن محفظتك بتحويل بنكي، وتابع كل حركة، واطّلع على المبالغ المحجوزة لطلباتك المفتوحة، واسحب رصيدك إلى حسابك البنكي بعد التأكيد عبر البريد الإلكتروني. ويمكنك تنزيل كشف حسابك بصيغة PDF.

أسعار الذهب لحظة بلحظة
تابع سعر الذهب لكل عيار، واستخدم الحاسبة لمعرفة قيمة قطعتك اليوم.

الأمان أولاً
• يتم التحقق من هويتك مرة واحدة قبل البيع أو الشراء.
• يصلك رمز تحقق عند تسجيل الدخول من جهاز جديد.
• يحتفظ دهب بقيمة البيعة حتى تسليم القطعة.
• فاتورة ضريبية لكل عملية بيع مكتملة.
• يمكنك الإبلاغ عن مشكلة في أي طلب، ويتولى دهب الرد عليها.

التطبيق متاح باللغتين العربية والإنجليزية.
```

**Category:** Finance (or Shopping). **Tags:** shopping, finance.
**Contact details:** email `info@dahabapp.com`, phone `+20 10 4444 4170`, website `https://dahabapp.com`.

---

## 2. App content (Policy → App content)

**Privacy policy URL** — the published policy, readable without signing in:

```
https://app.dahabapp.com/#/legal-doc?code=privacy
```

(It reads `GET /api/v1/reference/legal-documents/privacy`, version 1 live on 2026-11-28.)

**Ads:** No, the app has no ads.

**Target audience:** 18 and over only (the privacy policy, section 13, reserves trading for 21+).

**Content rating:** fill the questionnaire as a *Utility, productivity, communication or other* app;
answer No to violence, sexual content, gambling, drugs and user-to-user chat. Users do not talk to
each other (buyer and seller never see each other).

**Government apps:** No. **News app:** No. **Health:** No.

**Financial features:** the app holds a customer wallet, takes money by bank transfer and pays out
to bank accounts. Declare it honestly (wallet / stored value, peer-to-peer marketplace payments).
Google may ask for proof that Dahab may hold customer money in Egypt — have the company and any
licence documents ready.

**Account deletion** (required for apps with accounts): Google asks for a **web link** where a user
can ask to delete the account and data, without installing the app. It is `web/delete-account.html`
(English + Arabic, no script), published with the web app:

```
https://app.dahabapp.com/delete-account.html
```

It says how to close the account in the app (*Account → Close my account*, spec 017) or by email /
phone, what closing does, and what is kept for how long — the periods are the privacy policy's
section 10; change both together. It goes live with the next web deploy.

### Data safety

Data is encrypted in transit (HTTPS only): **Yes**. Users can request deletion: **Yes** (see above;
records the law requires are kept). No data is sold or shared with third parties for their own use;
SMS, WhatsApp and email providers process data on Dahab's behalf, which Google does not count as
sharing. The app has no analytics or ads SDK.

| Data type (Play's names) | Collected | Why (Play's purposes) | Optional? |
|---|---|---|---|
| Personal info → Name | Yes | Account management, fraud prevention | Required |
| Personal info → Email address | Yes | Account management, app functionality (withdrawal confirmation) | Required |
| Personal info → Phone number | Yes | Account management, fraud prevention (sign-in codes) | Required |
| Personal info → Address (the governorate only) | Yes | Account management | Required |
| Personal info → Other info (national ID number) | Yes | Fraud prevention, security, compliance | Required |
| Financial info → User payment info (bank account for payouts) | Yes | App functionality | Required to withdraw |
| Financial info → Purchase history (orders, wallet) | Yes | App functionality | Required |
| Photos and videos → Photos (ID card, pieces, receipts, dispute photos) | Yes | App functionality, fraud prevention | Required |
| Photos and videos → Videos (piece video) | Yes | App functionality | Optional |
| Files and docs (invoices, certificates, transfer receipts) | Yes | App functionality | Optional |
| App activity → Other user-generated content (listings, reports, ratings) | Yes | App functionality | Required |
| Device or other IDs (the app's own device id, `X-Device-Id`) | Yes | Security, fraud prevention | Required |
| Location | No | — | — |
| Contacts, messages, calendar, health, audio, web history | No | — | — |

Ask the person who wrote the privacy policy to check this table against it before submitting: the
form and the policy must agree.

---

## 3. App access

Left for last: the reviewer accounts and the sign-in code. See the plan agreed in the Backend
session (a review account with a fixed code for one number only).

---

## 4. Build and upload

One time, on the machine that builds releases — make the upload key (keep the `.jks` file and its
passwords safe and out of git; losing it means asking Google to reset the upload key):

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\dahab-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `android/key.properties` (gitignored):

```
storePassword=<the store password>
keyPassword=<the key password>
keyAlias=upload
storeFile=C:/Users/<you>/dahab-upload.jks
```

`android/app/build.gradle.kts` signs the release with it when the file exists (and with the debug
key otherwise, which Google Play refuses).

Each upload: raise the build number in `pubspec.yaml` (`version: 1.0.0+1` → `1.0.1+2` …), then

```powershell
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.dahabapp.com/api/v1 --dart-define=SHOW_MOCK_FLAGS=false
```

Upload `build/app/outputs/bundle/release/app-release.aab` to a testing track first (Internal
testing), and let Google Play App Signing manage the app signing key.

---

## 5. Still to do before the first upload

1. **Try the files on a real phone.** Android now has its own versions (`*_io.dart`: PDFs and
   certificates open in a viewer, links in the browser or Maps, *Call* in the dialler, the video plays
   in the page). They build and pass `flutter analyze`, but have not been tried on a device yet.
2. The app sends `X-Device-Platform: web` on Android too (`AppConfig.devicePlatform`). It works;
   the sessions list just says "web".
3. Deploy the web app so `https://app.dahabapp.com/delete-account.html` is live (section 2).
   The page uses the real contacts, `info@dahabapp.com` / `01044444170`. The rest of the platform
   still shows the demo `help@dahabapp.com` / `16000` until: the server's `.env` gets
   `DAHAB_SUPPORT_EMAIL=info@dahabapp.com` and `DAHAB_SUPPORT_PHONE=01044444170` (then
   `php artisan config:cache`) — this feeds *Contact us* and the security alerts; the app text
   `account.16000_chat_whatsapp_or_email` is changed in Dashboard → App text; and the privacy
   policy's section 16.1, still `[Email] · [Phone number] · [Address]`, is filled in and published.
4. App access: the review accounts (section 3), then the phone screenshots taken on them.
