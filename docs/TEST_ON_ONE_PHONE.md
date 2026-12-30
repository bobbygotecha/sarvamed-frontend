# All three apps on one phone

To test the whole order flow (a customer orders, the pharmacy quotes and packs,
the rider delivers) on one iPhone or Android phone, install three apps side by
side. One setting, `SARVAMED_APP`, picks the app; each has its own app id, so
each keeps its own sign-in and data.

| App | `SARVAMED_APP` | Entry | App id (iOS bundle id and Android id) | Name on the phone |
|---|---|---|---|---|
| Customer | `customer` (default) | `lib/main.dart` | `com.sarvamed.customer` | SarvaMed |
| Pharmacy | `pharmacy` | `lib/main_partner.dart` | `com.sarvamed.pharmacy` | SarvaMed Pharmacy |
| Rider | `rider` | `lib/main_partner.dart` | `com.sarvamed.rider` | SarvaMed Rider |
| Partner (all roles, incl. admin) | `partner` | `lib/main_partner.dart` | `com.sarvamed.partner` | SarvaMed Partner |

The ids are fixed in `tool/patch_platforms.sh` (iOS) and the Gradle block it
writes (Android). The customer app's widget is `com.sarvamed.customer.widget`
and its App Group `group.com.sarvamed.customer`. `SARVAMED_IOS_BUNDLE_ID=...`
before the patch command sets another iOS bundle id for that run, if you ever
need one. Until December 2026 the customer app was `com.sarvamed.sarvamed`.

The Pharmacy app signs in store numbers only, the Rider app rider numbers only.
A number of the other role gets "This number is a rider account — use the
SarvaMed Rider app" (or the other way round) and is signed out. The Partner app
still takes every role.

## Commands (Mac Terminal, from the project folder)

`tool/patch_platforms.sh` switches the `ios/` and `android/` folders to an app
(bundle id, name, location settings). Run it before every `flutter run`, so the
customer app also needs `SARVAMED_APP=customer` to switch back. It prints the
id it set.

### iPhone (connected by cable, unlocked)

Customer:

```sh
git fetch origin && git checkout test/all-apps && git pull && flutter pub get && SARVAMED_APP=customer bash tool/patch_platforms.sh && flutter run --release
```

Pharmacy:

```sh
git fetch origin && git checkout test/all-apps && git pull && flutter pub get && SARVAMED_APP=pharmacy bash tool/patch_platforms.sh && flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=pharmacy
```

Rider (with location shared in the background during a delivery):

```sh
git fetch origin && git checkout test/all-apps && git pull && flutter pub get && SARVAMED_APP=rider bash tool/patch_platforms.sh && flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=rider --dart-define=RIDER_BACKGROUND_LOCATION=true
```

When the app has opened on the phone, press `q` in Terminal: the app stays
installed. Then run the next one. If more than one phone is connected, add
`-d <device id>` (see `flutter devices`).

### Android (USB debugging on)

The same three commands work. Android takes the id and name from
`--dart-define=SARVAMED_APP` at build time; the patch adds or removes the
rider's background-location permissions. Customer:

```sh
git fetch origin && git checkout test/all-apps && git pull && flutter pub get && SARVAMED_APP=customer bash tool/patch_platforms.sh && flutter run --release
```

Pharmacy:

```sh
git fetch origin && git checkout test/all-apps && git pull && flutter pub get && SARVAMED_APP=pharmacy bash tool/patch_platforms.sh && flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=pharmacy
```

Rider:

```sh
git fetch origin && git checkout test/all-apps && git pull && flutter pub get && SARVAMED_APP=rider bash tool/patch_platforms.sh && flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=rider --dart-define=RIDER_BACKGROUND_LOCATION=true
```

### No `ios/` or `android/` folder yet

They are not in git. Make them once, then use the commands above:

```sh
flutter create --platforms=android,ios --project-name sarvamed --org com.sarvamed . && rm -f test/widget_test.dart && bash tool/patch_platforms.sh && flutter build ios --config-only --no-codesign && bash tool/patch_platforms.sh
```

## Sample data or the real server

The commands above talk to the real server: the three apps see each other's
orders only there, so that is the end-to-end test. Add
`--dart-define=SARVAMED_SAMPLE_DATA=true` to try one app alone on made-up data
(the Pharmacy and Rider apps then start as a sample store or rider; sample data
is not shared between apps).

## iPhone signing

- **Team, once per app.** Signing stays as you set it (the script never changes
  `DEVELOPMENT_TEAM`). If `flutter run` stops with a signing error for a new
  id, open `ios/Runner.xcworkspace` in Xcode, select **Runner → Signing &
  Capabilities**, keep **Automatically manage signing** on, pick your team, and
  let Xcode make the profile. Then run the command again. Do it while the
  folder is switched to that app (after its `patch_platforms.sh`).
- **Free Apple ID (Personal Team):** at most **3 apps** you built yourself can
  be installed on the phone at once (customer, Pharmacy and Rider is exactly
  three: delete any other app you sideloaded, and leave out the Partner app).
  A free account can also register only about **10 new app ids a week**, so
  avoid switching ids for fun.
- **Free signing lasts 7 days.** After that the apps don't open; run the
  commands again to re-sign them.
- **First run on the phone:** Settings → General → **VPN & Device Management**
  → your Apple ID under Developer App → **Trust**. On iOS 16 and later also turn
  on Settings → Privacy & Security → **Developer Mode** (the phone restarts).
- The Pharmacy and Rider apps ask for no App Group, keychain group, Sign in with
  Apple or push capability (`ios/Runner/Partner.entitlements` is empty unless a
  Firebase file for that app is added), so a Personal Team can sign them. The
  customer app keeps its App Group (home-screen widget) and Sign in with Apple;
  if Xcode says your Personal Team doesn't support one of those, that is the
  customer app's own setup and needs a paid developer account (or those
  capabilities removed in Xcode for the test).
- Push notifications on iOS need a paid account and the Firebase files; without
  them every app works, just without push.

## After changing the ids

The customer app moved from `com.sarvamed.sarvamed` to `com.sarvamed.customer`,
so it is a new app to the phone, to Apple, Google and Firebase:

- **Delete the old SarvaMed app from the phone** (the one installed before this
  branch). It would stay next to the new one, with its old sign-in, and use up
  one of the three free-signing slots.
- **Google sign-in:** make OAuth clients for `com.sarvamed.customer` in the
  Google Cloud console: an iOS client (bundle id `com.sarvamed.customer`) and an
  Android client (package `com.sarvamed.customer` with the SHA-1 of your debug
  and release signing keys; `cd android && ./gradlew signingReport`). Build with
  `SARVAMED_GOOGLE_IOS_CLIENT_ID=<new iOS client id> bash tool/patch_platforms.sh`
  and `--dart-define=SARVAMED_GOOGLE_IOS_CLIENT_ID=<new iOS client id>` (or change
  the built-in id in `lib/features/auth/google_auth.dart` and the patch script),
  and add the new client ids to the server's `GOOGLE_CLIENT_ID`. Until then
  Google sign-in fails in the customer app; phone number sign-in works.
- **Sign in with Apple:** the server checks the bundle id, so set
  `APPLE_BUNDLE_ID=com.sarvamed.customer` on the server when you switch it on.
  Turn on the capability for the new App ID at developer.apple.com.
- **Firebase (push):** add apps under the new ids (Android and iOS for
  `com.sarvamed.customer`, and `com.sarvamed.pharmacy`, `com.sarvamed.rider`,
  `com.sarvamed.partner` as needed) and download new `google-services.json` /
  `GoogleService-Info.plist`. Files made for the old id no longer match.
- **App Store / Play:** an app already published under `com.sarvamed.sarvamed`
  can't change its id; publishing under `com.sarvamed.customer` is a new store
  listing (and the TestFlight profile secret must be for the new id,
  docs/RELEASE.md).

## What is kept apart

Each app has its own bundle id, so iOS gives it its own keychain (the sign-in
session is stored with `flutter_secure_storage`, no access group) and its own
settings. The App Group `group.com.sarvamed.customer` and the home-screen
widget are only in the customer app: switching to Pharmacy, Rider or Partner
takes the widget, Siri shortcuts, `sarvamed://` links and Google sign-in out of
the build, and switching back to customer puts them back.
