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

# iOS: why the app asks for each permission (shown in the system prompt)
if [ -f "$P" ] && [ -x /usr/libexec/PlistBuddy ]; then
  pb() { /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$P" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :$1 $2" "$P"; }
  pb NSCameraUsageDescription "SarvaMed uses the camera to scan prescriptions and lab reports so a pharmacist can check them."
  pb NSPhotoLibraryUsageDescription "SarvaMed lets you pick prescription and report photos you already have."
  pb NSContactsUsageDescription "SarvaMed reads a contact you pick to fill in a family member’s name, number and birthday."
  pb NSFaceIDUsageDescription "SarvaMed uses Face ID to keep your family’s health records private."
  pb NSLocationWhenInUseUsageDescription "SarvaMed uses your location to fill in your delivery address and find the nearest pharmacy."
  /usr/libexec/PlistBuddy -c "Add :ITSAppUsesNonExemptEncryption bool false" "$P" 2>/dev/null || true
fi

# iOS: the app's own privacy manifest, added to the Runner target once
if [ -d ios/Runner ] && [ ! -f ios/Runner/PrivacyInfo.xcprivacy ]; then
  cp tool/ios/PrivacyInfo.xcprivacy ios/Runner/PrivacyInfo.xcprivacy
  ruby -e '
    begin
      require "xcodeproj"
      p = Xcodeproj::Project.open("ios/Runner.xcodeproj")
      t = p.targets.find { |x| x.name == "Runner" }
      g = p.main_group.find_subpath("Runner", false)
      unless g.files.any? { |f| f.path == "PrivacyInfo.xcprivacy" }
        ref = g.new_reference("PrivacyInfo.xcprivacy")
        t.resources_build_phase.add_file_reference(ref)
        p.save
      end
    rescue LoadError
      warn "xcodeproj gem missing: add ios/Runner/PrivacyInfo.xcprivacy to the Runner target in Xcode"
    end' || true
fi

# Android: permissions, scheduled-notification receivers and desugaring
if [ -f "$M" ]; then
  python3 - "$M" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
perms = ['USE_BIOMETRIC', 'READ_CONTACTS', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED', 'CAMERA']
for x in perms:
    tag = f'<uses-permission android:name="android.permission.{x}"/>'
    if tag not in s:
        s = s.replace('<application', tag + '\n    <application', 1)
if 'ScheduledNotificationReceiver' not in s:
    rec = (
        '<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />\n'
        '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
        '            <intent-filter>\n'
        '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
        '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n'
        '            </intent-filter>\n'
        '        </receiver>\n    </application>')
    s = s.replace('</application>', rec, 1)
open(p, 'w').write(s)
PY
fi
G=android/app/build.gradle.kts
if [ -f "$G" ] && ! grep -q "isCoreLibraryDesugaringEnabled" "$G"; then
  python3 - "$G" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p).read()
s = re.sub(r'compileOptions \{', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', s, count=1)
if 'dependencies {' in s:
    s = s.replace('dependencies {', 'dependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")', 1)
else:
    s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
open(p, 'w').write(s)
PY
fi

# Android: some plugins still compile against older SDKs; build them all
# against 36, which their newer AndroidX dependencies require.
R=android/build.gradle.kts
if [ -f "$R" ] && ! grep -q "compileSdkVersion(36)" "$R"; then
  # Must come before the template's evaluationDependsOn, so it is inserted
  # ahead of the first subprojects block.
  python3 - "$R" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
block = """subprojects {
    afterEvaluate {
        (extensions.findByName("android") as? com.android.build.gradle.BaseExtension)?.compileSdkVersion(36)
    }
}

"""
i = s.find("subprojects {")
s = s[:i] + block + s[i:] if i >= 0 else s + "\n" + block
open(p, "w").write(s)
PY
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

# Android: Face ID's equivalent (fingerprint) needs a FragmentActivity
for A in $(find android/app/src/main -name MainActivity.kt 2>/dev/null); do
  if ! grep -q FlutterFragmentActivity "$A"; then
    sed -i.bak 's/io.flutter.embedding.android.FlutterActivity/io.flutter.embedding.android.FlutterFragmentActivity/; s/: FlutterActivity()/: FlutterFragmentActivity()/' "$A" && rm -f "$A.bak"
  fi
done
