# SarvaMed Partner app

One Flutter project, two apps. The Partner app is for medical stores (pharmacies) and delivery partners (riders). It shares the API client, sign-in, uploads, translations and the UI kit with the customer app.

| | Customer app | Partner app |
|---|---|---|
| Entry | `lib/main.dart` | `lib/main_partner.dart` |
| Code | `lib/native`, `lib/features` | `lib/partner` (shell), `lib/partner/pharmacy`, `lib/partner/rider` |
| Android id / name | `com.sarvamed.sarvamed`, "SarvaMed" | `com.sarvamed.partner`, "SarvaMed Partner" |

## Run it

```sh
# against the server (the default API, or SARVAMED_API_URL)
flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner

# on sample data (no server; any number, code 123456; signs in as a store)
flutter run -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner --dart-define=SARVAMED_SAMPLE_DATA=true

# an APK
flutter build apk --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner
```

`SARVAMED_APP=partner` is what gives the Android build its own id and name, so both apps install side by side. There are no Gradle flavors: `tool/patch_platforms.sh` (run by CI after `flutter create`) makes `android/app/build.gradle.kts` read the dart-defines that Flutter passes to Gradle and sets `applicationId` and the `appLabel` manifest placeholder from them. Customer builds need no new flag. Run `bash tool/patch_platforms.sh` once after creating the platform folders locally.

iOS: the Partner app has no separate target yet (it would need its own bundle id and signing). `flutter run -t lib/main_partner.dart` works on a simulator but installs over the customer app.

CI builds a Partner debug APK on every run (artifact `sarvamed-partner-debug-apk`) and checks its package name.

## Sign-in and roles

Sign-in is the OTP flow of the customer app (`/auth/login`, `/auth/verify`). The server decides the role from the number: a registered medical store, then a registered delivery partner. After sign-in the app reads `GET /me`: `medical` opens the pharmacy screens, `partner` opens `RiderHome` (`lib/partner/rider/rider_home.dart`), anything else is told to use the customer app.

One sign-in per store for now. The pharmacist's name and registration number are entered at each verification (remembered on the phone) and saved on the order, so several pharmacists of one store can be added later without changing orders.

## Shell for the rider screens

`lib/partner/partner_providers.dart`:

- `partnerApiProvider`: `ApiClient` with the signed-in session, raw contract shapes (no customer-app field translation); the sample server in sample mode.
- `partnerMeProvider(mobile)`: `PartnerMe` (`role`, `id`, `name`, `profile`) from `GET /me`.
- `partnerEventsProvider`: `Stream` of `PartnerEvent` (`name`, `data`, `orderId`) from `GET /events`; empty in sample mode or when the server has none. Screens also refresh on a timer.
- Sign out: `ref.read(authStateProvider).signOut()`.
- `registerPartnerDevice(ref)` (`lib/partner/push.dart`) registers the phone (`POST /devices`).

`RiderHome` is any widget with a `const RiderHome({super.key})` constructor.

## Push

`lib/partner/push.dart` defines `PartnerPush` (token, Android channels) with a no-op default. To turn on FCM:

1. Create Android app `com.sarvamed.partner` in the Firebase project, download `google-services.json` to `android/app/` (never commit it; CI can write it from a secret).
2. Add `firebase_core` and `firebase_messaging`, implement `PartnerPush` with them, create the `partner_orders` channel (high importance, sound) and override `partnerPushProvider` in `lib/main_partner.dart`.
3. The server sends to that channel once `FCM_CREDENTIALS_FILE` is set there (see the backend's docs/CHANGES.md).

## Pharmacy screens

- Queue (`pharmacy_home.dart`): tabs New, Waiting for customer, To pack, Out for delivery, Done; wait time, red after 5 minutes; live updates and a 30-second refresh.
- Order (`order_screen.dart`): prescription pages with zoom and turn (`rx_viewer.dart`), verify (pharmacist name and registration number), reject with a reason, quote (`quote_editor.dart`: catalogue search, quantity, price, not available, generic, delivery fee, validity; can be revised until the customer answers), pack (shows the seal code), assign a rider (available first), invoice upload (presign purpose `invoice`), cancel.
- History (`history_screen.dart`) with search; store settings (`store_settings_screen.dart`): open/closed, hours, read-only pincodes, language, sign out.
