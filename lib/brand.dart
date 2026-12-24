import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Brand, pricing tiers, and release configuration for Baigorpor (ใบ ก.พ.).
class Brand {
  static const appVersion = '2.0.0';
  static const appName = 'Baigorpor';
  static const thaiName = 'ใบ ก.พ.';
  static const subtitle = 'เตรียมสอบ ก.พ. ภาค ก.';
  static const logoBadgeAsset = 'assets/brand/logo_badge.png';
  static const logoMarkWhiteAsset = 'assets/brand/logo_mark_white.png';
  static const logoMarkAmberAsset = 'assets/brand/logo_mark_amber.png';
  static const logoMarkCobaltAsset = 'assets/brand/logo_mark_cobalt.png';
  static const mascotAsset = 'assets/brand/mascot_rank_1.png';
  static const tokensAsset = 'assets/brand/tokens.json';

  /// Returns the evolving Clay 3D Wichian Maat mascot asset for mastery rank 1..5.
  static String mascotForRank(int rank) => 'assets/brand/mascot_rank_${rank.clamp(1, 5)}.png';
  static const modernFontFamily = 'LINESeedSansTH';
  static const loopedFontFamily = 'ChulabhornLikitText';
  static const latinFontFallback = 'LINESeedLatin';

  static const supportEmail = 'support@baigorpor.com';
  static const disclaimer =
      'Baigorpor (ใบ ก.พ.) เป็นเครื่องมือช่วยเตรียมสอบอิสระ ไม่ได้สังกัดหรือได้รับการรับรองจากสำนักงาน ก.พ.';

  static const categoryOrder = ['A1', 'A2', 'A3'];

  static const dreamRoles = [
    'นักวิชาการ / ปฏิบัติการ',
    'ปลัดอำเภอ / สายปกครอง',
    'นิติกร / ทรัพยากรบุคคล',
    'นักวิชาการคอมพิวเตอร์',
  ];

  // One-Time Non-Renewing Pass pricing: Web/Stripe (PromptPay + Card)
  static const priceSprint30 = '฿169';
  static const priceSeason180 = '฿299';
  static const priceAnnual365 = '฿399';

  // Apple App Store IAP pricing (Non-Renewing Subscription, ~15-20% offset for 15% Small Business + VAT)
  static const priceIosSprint30 = '฿199';
  static const priceIosSeason180 = '฿349';
  static const priceIosAnnual365 = '฿479';

  // Legacy aliases for summary labels
  static const priceExamPass = priceAnnual365;
  static const refundDays = 14;

  // Pass-or-Extend Guarantee thresholds & access limits
  static const int guaranteeMinAttempts = 400;
  static const int guaranteeMinMocks = 2;
  static const int maxDevicesPerPass = 3;
  static const int freeDailyDrillLimit = 20;
  static const int freeMockLimit = 1;

  /// True on iOS/macOS native builds where App Store IAP pricing applies.
  static bool get isAppleStorePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// Toggle via `--dart-define=BETA_UNLOCK=true` only during internal QA; defaults to false for production.
  static const bool betaUnlockAll = bool.fromEnvironment('BETA_UNLOCK', defaultValue: false);

  /// Connect Auth, Firestore, and Functions SDKs to local Firebase Emulators (`--dart-define=USE_EMULATORS=true`).
  static const bool useFirebaseEmulators = bool.fromEnvironment('USE_EMULATORS', defaultValue: false);

  /// Optional Web reCAPTCHA site key passed via `--dart-define=RECAPTCHA_SITE_KEY=...`
  /// when activating Firebase App Check.
  static const String recaptchaSiteKey = String.fromEnvironment('RECAPTCHA_SITE_KEY');
}
