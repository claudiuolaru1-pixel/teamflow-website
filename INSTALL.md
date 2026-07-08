# TeamFlow v3 — Install Guide

## 1. Copy files into your project

Extract this zip into `C:\Users\claud\OneDrive\Desktop\teamflow\`, replacing:
- `functions/index.js` and `functions/package.json`
- `lib/` (entire folder)
- `l10n.yaml`
- `pubspec.yaml`

DO NOT replace: `firebase_options.dart`, `firebase.json`, `.firebaserc`, `android/`, `ios/`

## 2. Set Stripe secret key in Firebase Secrets

```
firebase functions:secrets:set STRIPE_SECRET_KEY
```
Enter when prompted: sk_test_51TeFwCFpu95jGD2gFN8DHK5t1jgouRer...

## 3. Deploy Functions + build

```
set PATH=%PATH%;C:\Users\claud\AppData\Roaming\npm;C:\Users\claud\AppData\Local\Pub\Cache\bin

cd functions && npm install && cd ..
firebase deploy --only functions
flutter pub get
flutter gen-l10n
flutter build apk --release
adb install build\app\outputs\flutter-apk\app-release.apk
```

## 4. Register Stripe webhook

After functions deploy, go to:
https://dashboard.stripe.com/webhooks

Click "Add endpoint" and enter:
  https://europe-west1-teamflow-app-54283.cloudfunctions.net/stripeWebhook

Select these events:
  - customer.subscription.created
  - customer.subscription.updated
  - customer.subscription.deleted
  - invoice.payment_succeeded
  - invoice.payment_failed

Copy the "Signing secret" (whsec_...) then run:
```
firebase functions:secrets:set STRIPE_WEBHOOK_SECRET
```
Enter the whsec_... value.

Then redeploy functions:
```
firebase deploy --only functions
```

## 5. Android — enable Stripe (build.gradle)

In `android/build.gradle`, ensure:
  kotlinVersion = '1.9.0' (or higher)

In `android/app/build.gradle`:
  minSdkVersion 21

## What's new in v3

- 14-day trial with card collected upfront (Stripe SetupIntent)
- Employee count → plan auto-detection during registration  
- Hours entry: check-in, check-out, break minutes, place of work, comments
- Invitation system: personal codes for each employee
- Employee list with delete/deactivate
- Payment history screen (mark invoices sent)
- Stripe webhook handling
