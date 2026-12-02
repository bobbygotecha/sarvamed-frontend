# Releasing SarvaMed

## Run on your phone (development)

```
git pull
bash tool/patch_platforms.sh      # once after pulling: permissions, privacy manifest, icons
dart run flutter_launcher_icons    # if the app icon is the Flutter default
flutter run --release              # or build and run from Xcode
```

Sample data is on by default. To use the real server:
`--dart-define=SARVAMED_SAMPLE_DATA=false --dart-define=SARVAMED_API_URL=https://api.sarvamed.in/api/v1`

## TestFlight from CI

The **TestFlight** workflow (Actions tab → TestFlight → Run workflow) builds a
signed release and uploads it. Add these repository secrets once:

| Secret | What it is | Where to get it |
|---|---|---|
| `IOS_CERT_P12_BASE64` | Apple Distribution certificate, exported as .p12, base64 | Keychain Access → export; `base64 -i cert.p12` |
| `IOS_CERT_PASSWORD` | The .p12 export password | You choose it when exporting |
| `IOS_PROFILE_BASE64` | App Store provisioning profile for `com.sarvamed.sarvamed`, base64 | developer.apple.com → Profiles |
| `ASC_KEY_ID`, `ASC_ISSUER_ID` | App Store Connect API key id and issuer | App Store Connect → Users and Access → Integrations |
| `ASC_KEY_P8_BASE64` | The API key's .p8 file, base64 | Downloaded once when the key is made |
| `SARVAMED_API_URL` | Optional: the production API | |

Build numbers come from the workflow run number, so every upload is new.

## App Store privacy answers

Keep these in step with `tool/ios/PrivacyInfo.xcprivacy`.

- **Tracking:** none.
- **Data linked to the person, used only for app functionality:** health
  (prescriptions, reports, doses), name, phone number, delivery address,
  photos (prescription and report uploads).
- **Location:** precise, not linked, only to fill in the delivery address.
- **Encryption:** standard HTTPS only (`ITSAppUsesNonExemptEncryption` = NO).

## Permissions the app asks for

| Permission | When | Why (shown in the prompt) |
|---|---|---|
| Notifications | Onboarding step 3 | Dose reminders, refills, order updates |
| Camera | First "Take a photo" | Scan prescriptions and reports |
| Photos | First "Gallery" | Pick saved prescription photos |
| Location | Onboarding (if on) or "Use my current location" | Fill in the delivery address |
| Contacts | Opening "Add a family member" | Pick someone to fill in their details (the form works without it) |

## Crash reporting

All uncaught errors go through `reporter` in `lib/core/reporting.dart`. To use
Sentry or Crashlytics, add the SDK and assign `reporter` in `main`.

## Before submitting

- [ ] Real API on, sample data off, and sign-in tested with a real number
- [ ] Hindi checked by a native speaker (`assets/i18n/hi.json`)
- [ ] Screenshots at 6.9" and 6.5" (CI's `native_device` shots are a start)
- [ ] Support URL and privacy policy URL in App Store Connect
