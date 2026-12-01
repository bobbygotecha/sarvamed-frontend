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

# App icon (the pill mark) over Flutter's default for both platforms
bash tool/set_icon.sh || true

# iOS: CocoaPods resource bundles (privacy manifests) must not ask for a
# signing team of their own. Runs after `pod install` has made the Podfile.
PF=ios/Podfile
if [ -f "$PF" ] && ! grep -q "CODE_SIGNING_ALLOWED" "$PF"; then
  python3 - "$PF" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
hook = """    target.build_configurations.each do |config|
      if target.respond_to?(:product_type) && target.product_type == 'com.apple.product-type.bundle'
        config.build_settings['CODE_SIGNING_ALLOWED'] = 'NO'
      end
    end
"""
if 'post_install do |installer|' in s and 'installer.pods_project.targets.each do |target|' in s:
    s = s.replace("installer.pods_project.targets.each do |target|\n", "installer.pods_project.targets.each do |target|\n" + hook, 1)
else:
    s += "\npost_install do |installer|\n  installer.pods_project.targets.each do |target|\n" + hook + "  end\nend\n"
open(p, 'w').write(s)
PY
fi
