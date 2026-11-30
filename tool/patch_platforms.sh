#!/usr/bin/env bash
# Run after `flutter create` (CI does this): settings the generated platform
# folders need for the 3D viewer, which loads from http://127.0.0.1.
set -e
M=android/app/src/main/AndroidManifest.xml
if [ -f "$M" ] && ! grep -q usesCleartextTraffic "$M"; then
  sed -i.bak 's/<application/<application android:usesCleartextTraffic="true"/' "$M" && rm -f "$M.bak"
fi

# App name on the home screen
if [ -f "$M" ]; then
  sed -i.bak 's/android:label="[^"]*"/android:label="SarvaMed"/' "$M" && rm -f "$M.bak"
fi
P=ios/Runner/Info.plist
if [ -f "$P" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName SarvaMed" "$P" 2>/dev/null || true
fi

# iOS: the 3D viewer loads from a loopback http server inside the app
if [ -f "$P" ]; then
  /usr/libexec/PlistBuddy -c "Add :NSAppTransportSecurity dict" "$P" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true" "$P" 2>/dev/null || true
fi

# App icon (the new pill mark) for both platforms
if [ -d android ] || [ -d ios ]; then
  flutter pub get >/dev/null 2>&1 || true
  dart run flutter_launcher_icons || true
fi
