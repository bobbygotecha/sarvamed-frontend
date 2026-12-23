# SarvaMed Partner app

One Flutter project, two apps. The Partner app is for medical stores (pharmacies) and delivery partners (riders). It shares the API client, sign-in, uploads, translations and the UI kit with the customer app. Pharmacies can also use it as a **website** on the counter PC.

| | Customer app | Partner app |
|---|---|---|
| Entry | `lib/main.dart` | `lib/main_partner.dart` |
| Code | `lib/native`, `lib/features` | `lib/partner` (shell, push, web), `lib/partner/pharmacy`, `lib/partner/rider` |
| Android id / name | `com.sarvamed.sarvamed`, "SarvaMed" | `com.sarvamed.partner`, "SarvaMed Partner" |
| Web | none | the pharmacy screens (`flutter build web -t lib/main_partner.dart`) |

## Run it

Create the platform folders once (`flutter create --platforms=android,ios,web --project-name sarvamed --org com.sarvamed .`, then delete `test/widget_test.dart`) and run `bash tool/patch_platforms.sh` (again after every `flutter create`).

### Android

```sh
# against the server (the default API, or --dart-define=SARVAMED_API_URL=https://…/api/v1)
flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner

# an APK
flutter build apk --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner
```

`SARVAMED_APP=partner` is what gives the Android build its own id and name, so both apps install side by side. There are no Gradle flavors: `tool/patch_platforms.sh` makes `android/app/build.gradle.kts` read the dart-defines that Flutter passes to Gradle and sets `applicationId` and the `appLabel` manifest placeholder from them. Customer builds need no new flag.

### Web (pharmacy counter PC)

```sh
flutter run -d chrome -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner
flutter build web --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner   # → build/web
```

Serve `build/web` from any static host over HTTPS (secure storage of the session needs a secure origin; `localhost` is fine for testing). What the website does:

- Pharmacy screens only. A rider who signs in sees "Use the Android app for deliveries".
- Wide screens (1000 px and up) show the queue and the open order side by side; pages are at most 760 px wide.
- New prescriptions and riders who decline **ring** (`assets/sounds/partner_order.wav`) and show a **browser notification** while the tab is open. The banner "Turn on alerts" asks the browser for permission (it has to come from a click). Browsers only play sound after someone has clicked on the page once, which signing in does.
- No live events on the web (the browser's HTTP client does not stream): the queue refreshes every 15 seconds instead of 30.
- Invoices are picked from the computer's files (photo or PDF) and uploaded from bytes (`lib/partner/pharmacy/invoice_upload.dart`).
- No push, no camera, no GPS on the web.

The server must allow the website's origin (CORS) on the API, and the file store should send CORS headers for prescription images (without them the viewer falls back to a plain `<img>`, which works but cannot be rotated as smoothly).

CI builds two bundles on every run: `sarvamed-partner-web` (against the server) and `sarvamed-partner-web-sample` (sample data).

### Sample mode (no server)

```sh
flutter run -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner --dart-define=SARVAMED_SAMPLE_DATA=true
flutter run -d chrome -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner --dart-define=SARVAMED_SAMPLE_DATA=true
```

Any mobile number, code 123456; signs in as a store. `FakePartnerApi` (`lib/partner/pharmacy/fake_pharmacy_api.dart`) has orders in every state, including one a rider declined (Sunita Verma) and riders who get an offer when assigned.

### Background location (riders)

Built with `--dart-define=RIDER_BACKGROUND_LOCATION=true`, and with the platform settings from `SARVAMED_APP=partner bash tool/patch_platforms.sh` (Android foreground-service and wake-lock permissions; iOS `NSLocationAlwaysAndWhenInUseUsageDescription` and the `location` background mode), the rider's position keeps reaching the server with the screen off. Without it the position is sent while the app is open, and the customer app asks for nothing extra. See `lib/partner/rider/rider_location.dart`.

```sh
SARVAMED_APP=partner bash tool/patch_platforms.sh
flutter build apk --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner --dart-define=RIDER_BACKGROUND_LOCATION=true
```

### iOS

The Partner app has no separate target yet (it would need its own bundle id and signing). `flutter run -t lib/main_partner.dart` works on a simulator but installs over the customer app.

CI builds a Partner debug APK on every run (artifact `sarvamed-partner-debug-apk`) and checks its package name.

## Push (Firebase Cloud Messaging)

Every build compiles and runs **without** the Firebase files: push is then off (`NoPush`), and the screens still refresh on live events and a timer. With the files, the Partner app turns push on by itself.

### Files the owner adds (never committed; both are in `.gitignore`)

| File | Where | From |
|---|---|---|
| `google-services.json` | `android/app/google-services.json` | Firebase console → Android app with package name `com.sarvamed.partner` |
| `GoogleService-Info.plist` | `ios/Runner/GoogleService-Info.plist` | Firebase console → iOS app (only once the Partner app has its own iOS target and bundle id) |

CI: put the contents of `google-services.json` in the repository secret `PARTNER_GOOGLE_SERVICES_JSON`; the test job writes it to `android/app/` before the Partner APK is built. Without the secret the APK builds without push.

### What `tool/patch_platforms.sh` changes

Android (always; harmless for the customer app):

- `android/app/build.gradle.kts`: `id("com.google.gms.google-services") version "4.4.2" apply false` in `plugins {}`, and at the end `if (sarvamedApp == "partner" && file("google-services.json").exists()) apply(plugin = "com.google.gms.google-services")`. So the Google services plugin only runs for the Partner build and only when the file is there; a customer build never reads it (its package is not in the file).
- `minSdk = maxOf(flutter.minSdkVersion, 24)`: Firebase needs Android 7.0. Current Flutter already defaults to 24.
- `AndroidManifest.xml`: `com.google.firebase.messaging.default_notification_channel_id` = `partner_orders`.
- `res/raw/partner_order.wav` (copied from `assets/sounds/`) and `res/raw/keep.xml` (keeps it through resource shrinking).

iOS (only with `SARVAMED_APP=partner` and when `ios/Runner/GoogleService-Info.plist` exists): adds the plist to the Runner target, the `remote-notification` background mode and `aps-environment` to the entitlements. Upload the APNs key in the Firebase console.

Versions: `firebase_core` 4.x and `firebase_messaging` 16.x (firebase-ios-sdk 12). Version 5 / 17 brings firebase-ios-sdk 13, which can't resolve on iOS next to `google_sign_in` 6 (GoogleSignIn 8 needs app-check 11, Firebase 13 needs app-check 12). Upgrade both together.

### How it works in the app

- `lib/partner/push.dart`: the `PartnerPush` interface, `NoPush`, `registerPartnerDevice` (`POST /devices` with `deviceId`, `platform`, `pushToken`, `appVersion`, after sign-in and when the token changes), and `partnerSignOut(ref)` (`DELETE /devices/{deviceId}`, deletes the FCM token, then signs out). **Every Partner sign-out button uses `partnerSignOut`.**
- `lib/partner/fcm_push.dart`: `FcmPush.start()` (called in `main_partner.dart`) starts Firebase or returns `NoPush`. It creates the Android channel `partner_orders` (importance max, sound `partner_order`, vibration) and asks for notification permission.
- In the background Android shows the server's notification on `partner_orders` with the loud sound. A data-only push with `title` and `body` is shown by the background handler on the same channel.
- While the app is open a push refreshes the screens (`partnerPushMessagesProvider`); the pharmacy queue rings for new prescriptions itself.
- Tapping a notification sets `pushOpenedOrderProvider` to the push's `data.orderId`: the pharmacy home opens that order (beside the queue on a wide screen); the rider home should open its delivery or offer.

What the server sends (FCM HTTP v1): `notification` {title, body}, `android.notification.channel_id = "partner_orders"`, `android.notification.sound = "partner_order"`, `android.priority = "high"`, and `data` {`orderId`, `event`} (all strings). Android fixes a channel's sound when it is first created, so a new sound needs a new channel id.

## Sign-in and roles

Sign-in is the OTP flow of the customer app (`/auth/login`, `/auth/verify`). The server decides the role from the number: a registered medical store, then a registered delivery partner. After sign-in the app reads `GET /me`: `medical` opens the pharmacy screens, `partner` opens `RiderHome` (`lib/partner/rider/rider_home.dart`; on the web a "use the Android app" message), anything else is told to use the customer app.

One sign-in per store for now. The pharmacist's name and registration number are entered at each verification (remembered on the device) and saved on the order, so several pharmacists of one store can be added later without changing orders.

## Shell for the rider screens

`lib/partner/partner_providers.dart`:

- `partnerApiProvider`: `ApiClient` with the signed-in session, raw contract shapes (no customer-app field translation); the sample server in sample mode.
- `partnerMeProvider(mobile)`: `PartnerMe` (`role`, `id`, `name`, `profile`) from `GET /me`.
- `partnerEventsProvider`: `Stream` of `PartnerEvent` (`name`, `data`, `orderId`) from `GET /events`; empty in sample mode, on the web, or when the server has none. Screens also refresh on a timer.
- Sign out: `partnerSignOut(ref)` (`lib/partner/push.dart`).
- Push: `partnerPushMessagesProvider` (pushes while open), `pushOpenedOrderProvider` (tapped notification's order; set it back to null once opened).

`RiderHome` is any widget with a `const RiderHome({super.key})` constructor.

## Pharmacy screens

- Queue (`pharmacy_home.dart`): tabs New, Waiting for customer, To pack, Out for delivery, Done; wait time, red after 5 minutes; live updates, pushes and a refresh every 30 s (15 s on the web). Rings (`lib/partner/order_alert.dart`) for each new prescription and each rider who declines, never on the first load. Cards say "Rider declined — assign another" or "Waiting for rider to accept". Two panes on wide screens.
- Order (`order_screen.dart`): prescription pages with zoom and turn (`rx_viewer.dart`), verify (pharmacist name and registration number), reject with a reason, quote (`quote_editor.dart`: catalogue search, quantity, price, not available, generic, delivery fee, validity; can be revised until the customer answers), pack (shows the seal code), assign a rider (available first; the rider gets an offer), invoice upload (presign purpose `invoice`), cancel.
- Rider offers: when a rider declines or the offer runs out the store gets the event `partner_declined` {orderId, reason} (as the SSE event name, or `event`/`type` in its data) and the order has `lastDecline` {partnerName, reason, at}. The order then shows "Rider declined — assign another" with who and why, and the button "Assign another rider". While `partner.assignmentStatus` is `offered` it shows "Waiting for … to accept". Without `assignmentStatus` (older servers) an assigned rider counts as accepted.
- History (`history_screen.dart`) with search; store settings (`store_settings_screen.dart`): open/closed, hours, read-only pincodes, language, sign out.
- Every screen has a loading, empty and error state, and every string is in Hindi and Gujarati (`assets/i18n`).

## Tests

- `test/partner/pharmacy_test.dart`, `test/partner/pharmacy_offers_test.dart`: the pharmacy flows on `FakePartnerApi`, rider offers, the new-order ring, a tapped notification, two panes.
- `test/golden/partner_golden_test.dart`: queue (phone, "To pack", counter PC), new / paid / declined order, quote, rider sheet, store settings. Each check **skips until its image is in `test/golden/goldens/`**. A dispatched CI run (or a commit with "[update goldens]") renders them into the `screen-shots` artifact; commit the approved ones to turn the checks on.
