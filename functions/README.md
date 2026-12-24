# Baigorpor Cloud Functions (`asia-southeast1`)

Server-authoritative backend endpoints for commercial launch:

1. **`stripeWebhook`**: Verifies Stripe checkout/subscription webhooks and writes `users/{uid}/billing/entitlement` (protected by `firestore.rules` with client `write: if false`).
2. **`computeCohortAchievementRarity`**: Daily scheduler aggregating anonymous unlock percentages from `telemetry` docs into `meta/achievement_rarity` so achievement badges display real community percentages instead of static baselines.

## Setup (When Ready for Paid Launch)

> Requires Firebase **Blaze** plan.

```bash
cd functions
npm install
firebase functions:secrets:set STRIPE_SECRET_KEY
firebase functions:secrets:set STRIPE_WEBHOOK_SECRET
npm run build
firebase deploy --only functions
```

## Enabling Firebase App Check (Web)

Once reCAPTCHA v3 / Enterprise is configured in the Firebase Console:

```bash
flutter build web --dart-define=RECAPTCHA_SITE_KEY=YOUR_SITE_KEY
```
