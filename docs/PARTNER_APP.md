# SarvaMed Partner app

One Flutter project, two apps. The Partner app is for medical stores (pharmacies), delivery partners (riders) and the SarvaMed team (admin). It shares the API client, sign-in, uploads, translations and the UI kit with the customer app. Pharmacies and the SarvaMed team can also use it as a **website** (see [PARTNER_WEB_DEPLOY.md](PARTNER_WEB_DEPLOY.md) for hosting it).

| | Customer app | Partner app |
|---|---|---|
| Entry | `lib/main.dart` | `lib/main_partner.dart` |
| Code | `lib/native`, `lib/features` | `lib/partner` (shell, push, web), `lib/partner/pharmacy`, `lib/partner/rider`, `lib/partner/admin` |
| App id / name (iOS and Android) | `com.sarvamed.customer`, "SarvaMed" | `com.sarvamed.partner`, "SarvaMed Partner" (single-role builds: `com.sarvamed.pharmacy` "SarvaMed Pharmacy", `com.sarvamed.rider` "SarvaMed Rider") |
| Web | none | the pharmacy and admin screens (`flutter build web -t lib/main_partner.dart`) |

## Run it

Create the platform folders once (`flutter create --platforms=android,ios,web --project-name sarvamed --org com.sarvamed .`, then delete `test/widget_test.dart`) and run `bash tool/patch_platforms.sh` (again after every `flutter create`).

### Android

```sh
# against the server (the default API, or --dart-define=SARVAMED_API_URL=https://…/api/v1)
flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner

# an APK
flutter build apk --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner
```

`SARVAMED_APP=partner` is what gives the Android build its own id and name, so both apps install side by side. There are no Gradle flavors: `tool/patch_platforms.sh` makes `android/app/build.gradle.kts` read the dart-defines that Flutter passes to Gradle and sets `applicationId` and the `appLabel` manifest placeholder from them. Customer builds need no new flag. `SARVAMED_APP=pharmacy` and `SARVAMED_APP=rider` make two single-role apps (SarvaMed Pharmacy `com.sarvamed.pharmacy`, SarvaMed Rider `com.sarvamed.rider`) with their own ids on Android and iOS; on iOS run `SARVAMED_APP=<app> bash tool/patch_platforms.sh` first (the Partner app is `com.sarvamed.partner` on iOS too); to put the customer, Pharmacy and Rider apps on one phone see [TEST_ON_ONE_PHONE.md](TEST_ON_ONE_PHONE.md).

### Web (pharmacy counter PC, SarvaMed team)

```sh
flutter run -d chrome -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner
flutter build web --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner   # → build/web
```

Serve `build/web` from any static host over HTTPS (secure storage of the session needs a secure origin; `localhost` is fine for testing). What the website does:

- Pharmacy and admin screens. A rider who signs in sees "Use the Android app for deliveries".
- Installable (PWA manifest "SarvaMed Partner", icons from `tool/web`), and **no service worker**: `tool/patch_platforms.sh` puts `tool/web/flutter_bootstrap.js` in `web/`, which loads the app without one and removes old ones, so API calls are never cached and a new release shows on the next load. Hosting, the domain, CORS and cache headers: [PARTNER_WEB_DEPLOY.md](PARTNER_WEB_DEPLOY.md).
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

Any mobile number, code 123456. Under the code field, **Sign in as** picks Store, Rider or SarvaMed team (admin) before you sign in; a build can start on one with `--dart-define=SARVAMED_SAMPLE_ROLE=admin` (or `partner`). `FakePartnerApi` (`lib/partner/pharmacy/fake_pharmacy_api.dart`) has orders in every state, including one a rider declined (Sunita Verma) and riders who get an offer when assigned. For the admin it answers `/admin/*` from `FakeAdminServer` (`lib/partner/admin/fake_admin_api.dart`): three stores, three riders (two holding cash), ten orders across stores, two of them stuck.

### Background location (riders)

Built with `--dart-define=RIDER_BACKGROUND_LOCATION=true`, and with the platform settings from `SARVAMED_APP=partner bash tool/patch_platforms.sh` (Android foreground-service and wake-lock permissions; iOS `NSLocationAlwaysAndWhenInUseUsageDescription` and the `location` background mode), the rider's position keeps reaching the server with the screen off. Without it the position is sent while the app is open, and the customer app asks for nothing extra. See `lib/partner/rider/rider_location.dart`.

```sh
SARVAMED_APP=partner bash tool/patch_platforms.sh
flutter build apk --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner --dart-define=RIDER_BACKGROUND_LOCATION=true
```

### iOS

There is no separate Xcode target: `SARVAMED_APP=<app> bash tool/patch_platforms.sh` switches the Runner target to that app's bundle id and name (`com.sarvamed.partner`, `com.sarvamed.pharmacy`, `com.sarvamed.rider`; the customer app is `com.sarvamed.customer`), so each installs next to the customer app. Run it with `customer` to switch back. See [TEST_ON_ONE_PHONE.md](TEST_ON_ONE_PHONE.md).

CI builds Partner, Pharmacy and Rider debug APKs on every run (artifacts `sarvamed-partner-debug-apk`, `sarvamed-pharmacy-debug-apk`, `sarvamed-rider-debug-apk`) and checks each package name and label.

## Push (Firebase Cloud Messaging)

Every build compiles and runs **without** the Firebase files: push is then off (`NoPush`), and the screens still refresh on live events and a timer. With the files, the Partner app turns push on by itself.

### Files the owner adds (never committed; both are in `.gitignore`)

| File | Where | From |
|---|---|---|
| `google-services.json` | `android/app/google-services.json` | Firebase console → Android app with package name `com.sarvamed.partner` |
| `GoogleService-Info.plist` | `ios/Runner/GoogleService-Info.plist` | Firebase console → iOS app for that app's bundle id (`com.sarvamed.partner`, `com.sarvamed.pharmacy` or `com.sarvamed.rider`) |

CI: put the contents of `google-services.json` in the repository secret `PARTNER_GOOGLE_SERVICES_JSON`; the test job writes it to `android/app/` before the Partner APK is built. Without the secret the APK builds without push.

### What `tool/patch_platforms.sh` changes

Android (always; harmless for the customer app):

- `android/app/build.gradle.kts`: `id("com.google.gms.google-services") version "4.4.2" apply false` in `plugins {}`, and at the end `if (sarvamedApp == "partner" && file("google-services.json").exists()) apply(plugin = "com.google.gms.google-services")`. So the Google services plugin only runs for the Partner build and only when the file is there; a customer build never reads it (its package is not in the file).
- `minSdk = maxOf(flutter.minSdkVersion, 24)`: Firebase needs Android 7.0. Current Flutter already defaults to 24.
- `AndroidManifest.xml`: `com.google.firebase.messaging.default_notification_channel_id` = `partner_orders`.
- `res/raw/partner_order.wav` (copied from `assets/sounds/`) and `res/raw/keep.xml` (keeps it through resource shrinking).

iOS (only with `SARVAMED_APP=partner`, `pharmacy` or `rider`, and when `ios/Runner/GoogleService-Info.plist` exists): adds the plist to the Runner target, the `remote-notification` background mode and `aps-environment` to `ios/Runner/Partner.entitlements`. Upload the APNs key in the Firebase console.

Versions: `firebase_core` 4.x and `firebase_messaging` 16.x (firebase-ios-sdk 12). Version 5 / 17 brings firebase-ios-sdk 13, which can't resolve on iOS next to `google_sign_in` 6 (GoogleSignIn 8 needs app-check 11, Firebase 13 needs app-check 12). Upgrade both together.

### How it works in the app

- `lib/partner/push.dart`: the `PartnerPush` interface, `NoPush`, `registerPartnerDevice` (`POST /devices` with `deviceId`, `platform`, `pushToken`, `appVersion`, after sign-in and when the token changes), and `partnerSignOut(ref)` (`DELETE /devices/{deviceId}`, deletes the FCM token, then signs out). **Every Partner sign-out button uses `partnerSignOut`.**
- `lib/partner/fcm_push.dart`: `FcmPush.start()` (called in `main_partner.dart`) starts Firebase or returns `NoPush`. It creates the Android channel `partner_orders` (importance max, sound `partner_order`, vibration) and asks for notification permission.
- In the background Android shows the server's notification on `partner_orders` with the loud sound. A data-only push with `title` and `body` is shown by the background handler on the same channel.
- While the app is open a push refreshes the screens (`partnerPushMessagesProvider`); the pharmacy queue rings for new prescriptions itself.
- Tapping a notification sets `pushOpenedOrderProvider` to the push's `data.orderId`: the pharmacy home opens that order (beside the queue on a wide screen); the rider home opens that delivery or offer. Screens read only `data.orderId`.
- Foreground pushes never post a local notification (`FcmPush` only hands their data to the screens): the pharmacy queue rings for new prescriptions and declines, and the rider home rings for new offers, so a notification would come twice.
- Text size: `PartnerApp` caps the system text scale at 1.3 for the shell, pharmacy and admin screens; the rider screens read the platform setting themselves and go up to 1.6. Keep both when changing the cap.

What the server sends (FCM HTTP v1): `notification` {title, body}, `android.notification.channel_id = "partner_orders"`, `android.notification.sound = "partner_order"`, `android.priority = "high"`, and `data` {`orderId`, `event`} (all strings). Android fixes a channel's sound when it is first created, so a new sound needs a new channel id.

## Sign-in and roles

Sign-in is the OTP flow of the customer app (`/auth/login`, `/auth/verify`). The server decides the role from the number: a registered medical store, then a registered delivery partner (and an admin). After sign-in the app reads `GET /me`: `admin` opens `AdminHome`, `medical` opens the pharmacy screens, `partner` opens `RiderHome` (`lib/partner/rider/rider_home.dart`; on the web a "use the Android app" message), anything else is told to use the customer app.

**Sign-out:** `partnerSignOut(ref)` (`lib/partner/push.dart`) is the only sign-out of the Partner app. It stops push to this phone (`DELETE /devices/{deviceId}`), deletes the FCM token, then signs out. The pharmacy settings, the admin side menu and phone menu, the shell's "not registered" message and the rider's own sign-out button must all call it; never call `authStateProvider.signOut()` directly.

One sign-in per store for now. The pharmacist's name and registration number are entered at each verification (remembered on the device) and saved on the order, so several pharmacists of one store can be added later without changing orders.

### Several pharmacists per store (prepared, switched off)

The pharmacy code keeps **who is signed in** apart from **the store**: `StoreSession` (`lib/partner/pharmacy/store_session.dart`) holds the store (id and name from `GET /me`) and, separately, the pharmacist on duty (`StaffMember`: name, registration number). Verification reads the pharmacist from the session and writes the one who just verified back to it (still remembered on the device, as before), and sends `pharmacistName` / `pharmacistRegNo` on the order as today. No new server calls.

The switch `pharmacyStaff` in `PartnerConfig` (`lib/partner/partner_config.dart`) is off. Builds turn it on with `--dart-define=PARTNER_PHARMACY_STAFF=true`; then the store settings show "Pharmacist on duty" with Switch / Clear (device only). Nothing else changes.

The intended flow, once an **organisation** owns stores:

1. The owner (an organisation, which can have several stores) adds pharmacists: name, mobile, registration number, and the stores they work at. Server: `organisations`, `store_staff` (store, person, role `owner` / `pharmacist`, regNo, active).
2. Each pharmacist signs in with **their own** mobile number. `GET /me` answers `role: "medical"` with `profile` = the store and a new `staff` {id, name, regNo, role}; someone at several stores picks one (`stores: [...]`), and the app keeps the choice in `StoreSession`.
3. Verification stops asking for name and number: the server takes them from the signed-in staff member (the app still sends them for older servers). Orders keep `pharmacistName` / `pharmacistRegNo` and gain `verifiedByStaffId`.
4. The store's shared counter PC keeps working: "Switch pharmacist" signs the next person in with an OTP without signing the store out.
5. Store settings that only the owner may change (hours, open/closed) check `staff.role`.

Until then: one sign-in per store, and the pharmacist types their name and number at verification.

## Shell for the rider screens

`lib/partner/partner_providers.dart`:

- `partnerApiProvider`: `ApiClient` with the signed-in session, raw contract shapes (no customer-app field translation); the sample server in sample mode.
- `partnerMeProvider(mobile)`: `PartnerMe` (`role`, `id`, `name`, `profile`) from `GET /me`.
- `partnerEventsProvider`: `Stream` of `PartnerEvent` (`name`, `data`, `orderId`) from `GET /events`; empty in sample mode, on the web, or when the server has none. Screens also refresh on a timer.
- Sign out: `partnerSignOut(ref)` (`lib/partner/push.dart`).
- Push: `partnerPushMessagesProvider` (pushes while open), `pushOpenedOrderProvider` (tapped notification's order; set it back to null once opened).

`RiderHome` is any widget with a `const RiderHome({super.key})` constructor.

## Admin screens (the SarvaMed team)

`lib/partner/admin`. For a `GET /me` with `role: "admin"`. Made for the website on a desktop: a side menu, and from 1000 px the orders list with the open order beside it. On a phone: a bar of tabs at the bottom, and the menu (⋮) in each page's title row for language and sign-out.

- **Today** (`admin_today.dart`): `GET /admin/stats/today` {orders, delivered, cancelled, stuck, gmv, cashWithRiders, storesOpen, ridersOnline} (money in paise). Each number opens the list behind it; the first stuck orders are listed below.
- **Orders** (`admin_orders.dart`): `GET /admin/orders?status=&storeId=&partnerId=&q=&from=&to=&stuck=true&page=&pageSize=` (the app sends `medicalId` too, the older name). Tabs All / Stuck, status and date menus, store and rider filters (from those pages), search, pages.
- **Order** (`admin_order_screen.dart`): `GET /admin/orders/{id}` with the timeline (admin audit entries marked "SarvaMed team"), `lastDecline`, `prescriptionRead`, `payment`, `stuck` / `stuckReason` / `stuckSince`. `events` [{actorType, actorName, action, note, createdAt}] are merged into the timeline. `stuckReason` codes `unverified` / `no_rider` / `late_delivery` are shown in words. Actions, each through a confirm sheet, shown only where the server allows them: move to another store (`POST …/reassign-store` {medicalId}, only while `uploaded`), assign a rider (`…/assign-partner` {partnerId}, approved / paid / packed), mark out for delivery or delivered (`…/status` {status, note}; only packed → out_for_delivery → delivered, note required), cancel (`…/cancel` {reason, refund}; refund on by default when paid online). Each returns the admin order view; the screen reloads it.
- **Stores** (`admin_stores.dart`): `GET /admin/stores?q=&page=`, `POST /admin/stores`, `PATCH /admin/stores/{id}` {name, mobile, email (optional), locationDetails {addressLine, area, city, pincode} (`address` is read as an alias), pincodes (the extra ones), isOpen, opensAt, closesAt, active}. Cards show `servedPincodes` (the store's own first). `active: false` = blocked; switching a store or rider off asks first.
- **Riders** (`admin_riders.dart`): `GET /admin/partners?q=&page=`, `POST`, `PATCH /admin/partners/{id}` {name, mobile, servicePincodes, active}; shows online, busy, activeDeliveries, cashToHandOver. "Cash received" confirms the amount, then `POST /admin/partners/{id}/cash-handover` {amount} (paise, as shown; the server answers 409 `amount_changed` if the balance moved).
- Live: `/events` on the app (refetches the order and lists); the website polls every 15 s (30 s on the app).
- Alerts: admins' phones register for push like stores and riders. A tapped `ops.order_waiting` / `ops.no_rider` alert opens its order (from `data.orderId`, or the deeplink `sarvamed://admin/orders/<id>`).
- Order rows use `amount` (paise), `customerFirstName`, `ageMinutes` when there; payment amounts are paise, `payment.refund` is the latest refund.
- Every field is read loosely (`admin_data.dart`): anything missing shows a dash. The routes are in `docs/api/openapi.json` (AdminStats, AdminOrder, AdminTimelineEntry, AdminPartner…).

## Pharmacy screens

- Queue (`pharmacy_home.dart`): tabs New, Waiting for customer, To pack, Out for delivery, Done; wait time, red after 5 minutes; live updates, pushes and a refresh every 30 s (15 s on the web). Rings (`lib/partner/order_alert.dart`) for each new prescription and each rider who declines, never on the first load. Cards say "Rider declined — assign another" or "Waiting for rider to accept". Two panes on wide screens.
- Order (`order_screen.dart`): prescription pages with zoom and turn (`rx_viewer.dart`), verify (pharmacist name and registration number), reject with a reason, quote (`quote_editor.dart`: catalogue search, quantity, price, not available, generic, delivery fee, validity; can be revised until the customer answers), pack (shows the seal code), assign a rider (available first; the rider gets an offer), invoice upload (presign purpose `invoice`), cancel.
- Rider offers: when a rider declines or the offer runs out the store gets the event `partner_declined` {orderId, reason} (as the SSE event name, or `event`/`type` in its data) and the order has `lastDecline` {partnerName, reason, at}. The order then shows "Rider declined — assign another" with who and why, and the button "Assign another rider". While `partner.assignmentStatus` is `offered` it shows "Waiting for … to accept". Without `assignmentStatus` (older servers) an assigned rider counts as accepted.
- History (`history_screen.dart`) with search; store settings (`store_settings_screen.dart`): open/closed, hours, read-only pincodes, language, sign out.
- Every screen has a loading, empty and error state, and every string is in Hindi and Gujarati (`assets/i18n`).

## Tests

- `test/partner/pharmacy_test.dart`, `test/partner/pharmacy_offers_test.dart`: the pharmacy flows on `FakePartnerApi`, rider offers, the new-order ring, a tapped notification, two panes.
- `test/partner/admin_test.dart`: the admin data (money, loose fields), the sample admin server, today, cancelling a stuck order with a refund, cash handover, adding a store, two panes; the pharmacy staff switch.
- `test/golden/partner_golden_test.dart`: queue (phone, "To pack", counter PC), new / paid / declined order, quote, rider sheet, store settings. Each check **skips until its image is in `test/golden/goldens/`**. A dispatched CI run (or a commit with "[update goldens]") renders them into the `screen-shots` artifact; commit the approved ones to turn the checks on.
