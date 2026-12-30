# Push notifications

Both apps use Firebase Cloud Messaging through the same plugins
(`firebase_core`, `firebase_messaging` in `pubspec.yaml`). Push is off in
every build that doesn't have the Firebase files, so the repo holds none and
CI builds without them. The Partner app's setup is in `PARTNER_APP.md`.

## Customer push

Code:

- `lib/core/device/push.dart`: the `CustomerPush` interface, `NoPush` (the
  default: tests, web, builds without Firebase, iOS for now), device
  registration and the token refresh listener.
- `lib/core/device/fcm_push.dart`: `FcmPush`, the Firebase version. `main.dart`
  calls `FcmPush.start()`, which returns `NoPush` when Firebase can't start.
- `lib/native/push_links.dart`: opens tapped notifications.

What it does once on:

- After sign-in (and at each launch while signed in) it sends
  `POST /devices {deviceId, platform, pushToken, appVersion}`, and again
  whenever Firebase rotates the token. Sign-in itself also passes the token
  (`device.pushToken`) when one is known.
- On sign-out it sends `DELETE /devices/{deviceId}` while the session still
  works, then deletes the token on the phone.
- Tapping a notification opens its link. The server puts it in the push's
  data: `link` (or `deeplink`, `url`) with a `sarvamed://` address, optionally
  `type` (`track_order`, `reorder`, `upload_prescription`, `book_lab`,
  `call_support`, `open_records`), or just `orderId`. Links resolve through
  `lib/native/data/app_link.dart`, the same as Swara's buttons, so for example
  `sarvamed://orders/<publicId>` with `type: track_order` opens the order at the
  step it is on. A tap before sign-in waits until the person signs in.
- While the app is open nothing is shown; the screens update from the live
  events. In the background or closed, the phone shows the server's
  `notification` part itself.

### Android

1. In the Firebase console, add an Android app with package
   `com.sarvamed.customer` (the customer app's id, set by
   `tool/patch_platforms.sh`; it was `com.sarvamed.sarvamed` before December
   2026) and download
   `google-services.json`.
2. Put it at `android/app/google-services.json` (CI: write it from a secret
   after `flutter create`; never commit it).
3. Apply the Google services Gradle plugin: in `android/settings.gradle.kts`
   add `id("com.google.gms.google-services") version "4.4.2" apply false` to
   `plugins`, and in `android/app/build.gradle.kts` add
   `id("com.google.gms.google-services")`.
4. Android 13+ asks for notifications the first time the app asks
   (onboarding's permissions step); `POST_NOTIFICATIONS` is already in the
   manifest (`tool/patch_platforms.sh`).

Without step 2 `Firebase.initializeApp()` fails and push stays off; the app
works as before.

### iOS (later)

iOS push needs the Apple developer account: an APNs key uploaded to Firebase,
the Push Notifications capability and Background Modes > Remote
notifications on the Runner target, and `GoogleService-Info.plist` in
`ios/Runner`. Until then iOS never starts Firebase. To try it, build with
`--dart-define=SARVAMED_IOS_PUSH=true`; without the flag push on iOS does
nothing at all.

### Server

The server sends to the tokens registered with `POST /devices` (customer
role) using the Firebase service account. Each push should carry a
`notification` (title, body) and `data.link` (and `data.type` where it
helps).

### Testing

Tests use `NoPush` (the provider's default), so they never touch Firebase.
Override `customerPushProvider` with a fake to test registration or taps.
