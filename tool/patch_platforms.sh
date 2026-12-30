#!/usr/bin/env bash
# Run after `flutter create` (CI does this): settings the generated platform
# folders need for the 3D viewer, which loads from http://127.0.0.1.
#
# Which app the folders are for: SARVAMED_APP=customer (the default),
# pharmacy, rider or partner (every Partner role, as before). Each has its own
# fixed app id and name on iOS and Android, so all of them install side by
# side on one phone:
#   customer  SarvaMed           com.sarvamed.customer
#   pharmacy  SarvaMed Pharmacy  com.sarvamed.pharmacy
#   rider     SarvaMed Rider     com.sarvamed.rider     (+ background location)
#   partner   SarvaMed Partner   com.sarvamed.partner
# (Before December 2026 the customer app was com.sarvamed.sarvamed.)
# Run it again with another value to switch; see docs/TEST_ON_ONE_PHONE.md.
# Android also takes the app from the build's --dart-define=SARVAMED_APP.
set -e
SARVAMED_APP="${SARVAMED_APP:-customer}"
case "$SARVAMED_APP" in
  customer) APP_LABEL="SarvaMed" ;;
  pharmacy) APP_LABEL="SarvaMed Pharmacy" ;;
  rider) APP_LABEL="SarvaMed Rider" ;;
  partner) APP_LABEL="SarvaMed Partner" ;;
  *) echo "SARVAMED_APP must be customer, pharmacy, rider or partner (got: $SARVAMED_APP)" >&2; exit 1 ;;
esac
APP_ID="com.sarvamed.$SARVAMED_APP"
# iOS: SARVAMED_IOS_BUNDLE_ID=... sets another bundle id for this run (optional).
IOS_APP_ID="${SARVAMED_IOS_BUNDLE_ID:-$APP_ID}"
PBX=ios/Runner.xcodeproj/project.pbxproj
export SARVAMED_APP APP_ID IOS_APP_ID
M=android/app/src/main/AndroidManifest.xml
if [ -f "$M" ] && ! grep -q usesCleartextTraffic "$M"; then
  sed -i.bak 's/<application/<application android:usesCleartextTraffic="true"/' "$M" && rm -f "$M.bak"
fi

# Opening other apps: Android 11+ only lets the app see what it declares, so
# "Start navigation" (Google Maps), the dialler and links need <queries>.
if [ -f "$M" ] && ! grep -q "google.navigation" "$M"; then
  python3 - "$M" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
q = """    <queries>
        <intent><action android:name="android.intent.action.VIEW" /><data android:scheme="google.navigation" /></intent>
        <intent><action android:name="android.intent.action.VIEW" /><data android:scheme="https" /></intent>
        <intent><action android:name="android.intent.action.DIAL" /><data android:scheme="tel" /></intent>
    </queries>
"""
if "<queries>" in s:
    s = s.replace("<queries>", q.rstrip().rsplit("</queries>", 1)[0].replace("    <queries>", "<queries>", 1), 1)
else:
    s = s.replace("</manifest>", q + "</manifest>", 1)
open(p, "w").write(s)
PY
fi

# App name on the home screen. Android takes it from the build (appLabel,
# set below), so the Partner build can have its own.
if [ -f "$M" ]; then
  sed -i.bak 's/android:label="[^"]*"/android:label="${appLabel}"/' "$M" && rm -f "$M.bak"
fi

# Android: one project, four apps. The build's --dart-define=SARVAMED_APP
# (customer when not set) picks the app id and name: com.sarvamed.<app>,
# "SarvaMed", "SarvaMed Pharmacy", "SarvaMed Rider" or "SarvaMed Partner".
# The Kotlin namespace and package stay as flutter create made them; only
# applicationId changes. Flutter hands the dart-defines to Gradle
# base64-encoded in the dart-defines property. Rewritten on every run, so an
# older patched file is brought up to date.
G=android/app/build.gradle.kts
if [ -f "$G" ]; then
  python3 - "$G" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
if "sarvamedApp" not in s:
    head = """val sarvamedApp: String = ((project.findProperty("dart-defines") as String?) ?: "")
    .split(",")
    .filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it)) }
    .firstOrNull { it.startsWith("SARVAMED_APP=") }
    ?.substringAfter("=") ?: "customer"

"""
    i = s.find("android {")
    s = s[:i] + head + s[i:]
    # (java.util.Base64 can't be written in place: `java` is the java extension in Gradle's Kotlin DSL.)
    s = "import java.util.Base64\n" + s
block = """// SARVAMED_APP ids (tool/patch_platforms.sh)
val sarvamedAppId: String = when (sarvamedApp) {
    "partner" -> "com.sarvamed.partner"
    "pharmacy" -> "com.sarvamed.pharmacy"
    "rider" -> "com.sarvamed.rider"
    else -> "com.sarvamed.customer"
}
val sarvamedAppLabel: String = when (sarvamedApp) {
    "partner" -> "SarvaMed Partner"
    "pharmacy" -> "SarvaMed Pharmacy"
    "rider" -> "SarvaMed Rider"
    else -> "SarvaMed"
}
// end SARVAMED_APP ids
"""
s = re.sub(r'// SARVAMED_APP ids \(tool/patch_platforms.sh\)\n.*?// end SARVAMED_APP ids\n\n?', '', s, flags=re.S)
i = s.find("android {")
s = s[:i] + block + "\n" + s[i:]
s = re.sub(r'\n\s*manifestPlaceholders\["appLabel"\] = [^\n]*', '', s)
s = re.sub(r'applicationId = [^\n]*',
           'applicationId = sarvamedAppId\n        manifestPlaceholders["appLabel"] = sarvamedAppLabel', s, count=1)
open(p, "w").write(s)
PY
fi
P=ios/Runner/Info.plist
if [ -f "$P" ] && [ -x /usr/libexec/PlistBuddy ]; then
  # "Start navigation" checks for Google Maps before falling back to Apple Maps.
  if ! /usr/libexec/PlistBuddy -c "Print :LSApplicationQueriesSchemes" "$P" 2>/dev/null | grep -q comgooglemaps; then
    /usr/libexec/PlistBuddy -c "Add :LSApplicationQueriesSchemes array" "$P" 2>/dev/null || true
    /usr/libexec/PlistBuddy -c "Add :LSApplicationQueriesSchemes:0 string comgooglemaps" "$P"
  fi
  /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName SarvaMed" "$P" 2>/dev/null || true
  # How Siri hears the name: "Sarva Med" (two words), and the one-word form
  /usr/libexec/PlistBuddy -c "Delete :CFBundleSpokenName" "$P" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :CFBundleSpokenName string Sarva Med" "$P"
  /usr/libexec/PlistBuddy -c "Delete :INAlternativeAppNames" "$P" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :INAlternativeAppNames array" "$P"
  /usr/libexec/PlistBuddy -c "Add :INAlternativeAppNames:0 dict" "$P"
  /usr/libexec/PlistBuddy -c "Add :INAlternativeAppNames:0:INAlternativeAppName string Sarva Med" "$P"
  /usr/libexec/PlistBuddy -c "Add :INAlternativeAppNames:1 dict" "$P"
  /usr/libexec/PlistBuddy -c "Add :INAlternativeAppNames:1:INAlternativeAppName string Sarvamed" "$P"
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

# Android release builds (R8): keep what Razorpay Checkout needs, as Razorpay
# documents. Flutter's release build shrinks code by default.
if [ -d android/app ]; then
  cat > android/app/proguard-rules.pro <<'PRO'
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
-keepattributes JavascriptInterface
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/*
-keepclasseswithmembers class * {
    public void onPayment*(...);
}
PRO
fi
if [ -f "$G" ] && ! grep -q "proguard-rules.pro" "$G"; then
  python3 - "$G" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
rule = 'proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")'
m = re.search(r'buildTypes\s*\{\s*release\s*\{', s)
if m:
    s = s[:m.end()] + '\n            ' + rule + s[m.end():]
else:
    s += '\nandroid {\n    buildTypes {\n        release {\n            ' + rule + '\n        }\n    }\n}\n'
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

# Android: CameraX's plugin compiles against classes from concurrent-futures
# and jspecify without declaring them; give it both. Like the block above, it
# must sit ahead of the template's evaluationDependsOn.
if [ -f "$R" ] && ! grep -q "concurrent-futures" "$R"; then
  python3 - "$R" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
block = """subprojects {
    if (name == "camera_android_camerax") {
        afterEvaluate {
            dependencies.add("implementation", "androidx.concurrent:concurrent-futures:1.2.0")
            dependencies.add("compileOnly", "org.jspecify:jspecify:1.0.0")
        }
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

# iOS: the native tab bar plugin needs iOS 15.6 or later.
if [ -f ios/Podfile ]; then
  sed -i.bak -E "s/^#? *platform :ios, '[0-9.]+'/platform :ios, '15.6'/" ios/Podfile && rm -f ios/Podfile.bak
  grep -q "^platform :ios" ios/Podfile || sed -i.bak "1s/^/platform :ios, '15.6'\n/" ios/Podfile && rm -f ios/Podfile.bak
fi
if [ -f ios/Runner.xcodeproj/project.pbxproj ]; then
  sed -i.bak -E "s/IPHONEOS_DEPLOYMENT_TARGET = (1[0-4]|[0-9])\.[0-9]+;/IPHONEOS_DEPLOYMENT_TARGET = 15.6;/g; s/IPHONEOS_DEPLOYMENT_TARGET = 15\.[0-5];/IPHONEOS_DEPLOYMENT_TARGET = 15.6;/g" ios/Runner.xcodeproj/project.pbxproj && rm -f ios/Runner.xcodeproj/project.pbxproj.bak
fi
if [ -f ios/Flutter/AppFrameworkInfo.plist ] && [ -x /usr/libexec/PlistBuddy ]; then
  /usr/libexec/PlistBuddy -c "Set :MinimumOSVersion 15.6" ios/Flutter/AppFrameworkInfo.plist 2>/dev/null || true
fi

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

# iOS: home-screen widgets (WidgetKit extension), Siri and Shortcuts (App
# Intents in the app), and the App Group they share data through. The
# sources live in tool/ios/widget and are copied in; the targets are added
# to the Xcode project once.
if [ -d ios/Runner ] && [ -f ios/Runner.xcodeproj/project.pbxproj ]; then
  mkdir -p ios/SarvaMedWidget
  cp tool/ios/widget/SarvaMedWidget.swift tool/ios/widget/Info.plist tool/ios/widget/SarvaMedWidget.entitlements tool/ios/widget/Widget.xcconfig ios/SarvaMedWidget/
  cp tool/ios/widget/SarvaMedShortcuts.swift ios/Runner/SarvaMedShortcuts.swift
  [ -f ios/Runner/Runner.entitlements ] || cp tool/ios/widget/Runner.entitlements ios/Runner/Runner.entitlements
  if [ -x /usr/libexec/PlistBuddy ]; then
    P=ios/Runner/Info.plist
    if ! /usr/libexec/PlistBuddy -c "Print :CFBundleURLTypes" "$P" >/dev/null 2>&1; then
      /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes array" "$P"
      /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0 dict" "$P"
      /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLName string com.sarvamed.customer" "$P"
      /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" "$P"
      /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes:0 string sarvamed" "$P"
    fi
    # Sign in with Apple (the capability; also switch it on for the App ID in the Apple developer account).
    E=ios/Runner/Runner.entitlements
    if [ -f "$E" ]; then
      /usr/libexec/PlistBuddy -c "Delete :com.apple.developer.applesignin" "$E" 2>/dev/null || true
      /usr/libexec/PlistBuddy -c "Add :com.apple.developer.applesignin array" "$E"
      /usr/libexec/PlistBuddy -c "Add :com.apple.developer.applesignin:0 string Default" "$E"
    fi
    # Google sign-in: the iOS client id and the URL scheme Google returns to.
    # The built-in iOS client id; set SARVAMED_GOOGLE_IOS_CLIENT_ID to use another.
    # A Google iOS OAuth client belongs to one bundle id: the customer app
    # (com.sarvamed.customer) needs a client made for that id (the built-in one
    # was made for the old com.sarvamed.sarvamed). docs/TEST_ON_ONE_PHONE.md.
    G_ID="${SARVAMED_GOOGLE_IOS_CLIENT_ID:-752492988950-keac3tgbk0bgstck73m7va0m2ggska5m.apps.googleusercontent.com}"
    if [ -n "$G_ID" ]; then
      G_SCHEME="com.googleusercontent.apps.${G_ID%.apps.googleusercontent.com}"
      /usr/libexec/PlistBuddy -c "Delete :GIDClientID" "$P" 2>/dev/null || true
      /usr/libexec/PlistBuddy -c "Add :GIDClientID string $G_ID" "$P"
      if ! grep -q "$G_SCHEME" "$P"; then
        /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:1 dict" "$P"
        /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:1:CFBundleURLName string google" "$P"
        /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:1:CFBundleURLSchemes array" "$P"
        /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:1:CFBundleURLSchemes:0 string $G_SCHEME" "$P"
      fi
    fi
    # Order progress on the lock screen and in the Dynamic Island.
    /usr/libexec/PlistBuddy -c "Set :NSSupportsLiveActivities true" "$P" 2>/dev/null ||
      /usr/libexec/PlistBuddy -c "Add :NSSupportsLiveActivities bool true" "$P"
  fi
  ruby -e '
    begin
      require "xcodeproj"
    rescue LoadError
      warn "xcodeproj gem missing: run `gem install xcodeproj`, then this script again, to add the widgets"
      exit 0
    end
    p = Xcodeproj::Project.open("ios/Runner.xcodeproj")
    app = p.targets.find { |t| t.name == "Runner" }
    runner = p.main_group.find_subpath("Runner", false)

    # The widget, Siri shortcuts and the App Group are for the customer app
    # only: the Pharmacy, Rider and Partner apps are built without them
    # (SARVAMED_APP; switching back puts them back).
    customer = ENV["SARVAMED_APP"] == "customer"
    base_id = ENV["IOS_APP_ID"] || "com.sarvamed.customer"

    # Siri shortcuts and the App Group in the app itself
    shortcuts = runner.files.find { |f| f.path == "SarvaMedShortcuts.swift" } || runner.new_reference("SarvaMedShortcuts.swift")
    compiled = app.source_build_phase.files_references.include?(shortcuts)
    app.add_file_references([shortcuts]) if customer && !compiled
    app.source_build_phase.remove_file_reference(shortcuts) if !customer && compiled
    runner.new_reference("Runner.entitlements") unless runner.files.any? { |f| f.path == "Runner.entitlements" }
    app.build_configurations.each { |c| c.build_settings["CODE_SIGN_ENTITLEMENTS"] = "Runner/Runner.entitlements" }

    if customer && p.targets.none? { |t| t.name == "SarvaMedWidget" }
      w = p.new_target(:app_extension, "SarvaMedWidget", :ios, "17.0", nil, :swift)
      g = p.main_group.find_subpath("SarvaMedWidget", true)
      g.set_source_tree("<group>")
      g.set_path("SarvaMedWidget")
      w.add_file_references([g.new_reference("SarvaMedWidget.swift")])
      %w[Info.plist SarvaMedWidget.entitlements].each { |f| g.new_reference(f) }
      xc = g.new_reference("Widget.xcconfig")
      w.build_configurations.each do |c|
        c.base_configuration_reference = xc
        s = c.build_settings
        s["PRODUCT_NAME"] = "SarvaMedWidget"
        s["PRODUCT_BUNDLE_IDENTIFIER"] = "#{base_id}.widget"
        s["INFOPLIST_FILE"] = "SarvaMedWidget/Info.plist"
        s["GENERATE_INFOPLIST_FILE"] = "NO"
        s["CODE_SIGN_ENTITLEMENTS"] = "SarvaMedWidget/SarvaMedWidget.entitlements"
        s["SWIFT_VERSION"] = "5.0"
        s["IPHONEOS_DEPLOYMENT_TARGET"] = "17.0"
        s["TARGETED_DEVICE_FAMILY"] = "1"
        s["SKIP_INSTALL"] = "YES"
        s["CODE_SIGN_STYLE"] = "Automatic"
        s["LD_RUNPATH_SEARCH_PATHS"] = ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"]
        s["ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME"] = ""
        dev = app.build_configurations.first.build_settings["DEVELOPMENT_TEAM"]
        s["DEVELOPMENT_TEAM"] = dev if dev
      end
      app.add_dependency(w)
      embed = app.copy_files_build_phases.find { |ph| ph.name == "Embed Foundation Extensions" } ||
              app.new_copy_files_build_phase("Embed Foundation Extensions")
      embed.symbol_dst_subfolder_spec = :plug_ins
      bf = embed.add_file_reference(w.product_reference, true)
      bf.settings = { "ATTRIBUTES" => ["RemoveHeadersOnCopy"] }
      # Before the Flutter build scripts, or Xcode reports a dependency cycle.
      app.build_phases.delete(embed)
      i = app.build_phases.index { |ph| ph.respond_to?(:shell_script) } || app.build_phases.length
      app.build_phases.insert(i, embed)
    end
    # A widget target from an earlier run: in the customer app, out of the others.
    w = p.targets.find { |t| t.name == "SarvaMedWidget" }
    if w
      w.build_configurations.each { |c| c.build_settings["PRODUCT_BUNDLE_IDENTIFIER"] = "#{base_id}.widget" }
      embed = app.copy_files_build_phases.find { |ph| ph.name == "Embed Foundation Extensions" }
      if customer
        app.add_dependency(w) unless app.dependencies.any? { |d| d.target == w }
        unless embed
          embed = app.new_copy_files_build_phase("Embed Foundation Extensions")
          embed.symbol_dst_subfolder_spec = :plug_ins
          app.build_phases.delete(embed)
          i = app.build_phases.index { |ph| ph.respond_to?(:shell_script) } || app.build_phases.length
          app.build_phases.insert(i, embed)
        end
        unless embed.files_references.include?(w.product_reference)
          bf = embed.add_file_reference(w.product_reference, true)
          bf.settings = { "ATTRIBUTES" => ["RemoveHeadersOnCopy"] }
        end
      else
        app.dependencies.select { |d| d.target == w }.each(&:remove_from_project)
        embed.remove_file_reference(w.product_reference) if embed && embed.files_references.include?(w.product_reference)
      end
    end
    p.save
  ' || true
fi

# iOS: which app this is (SARVAMED_APP, see the top). The Runner target's
# bundle id in every configuration (the test and widget targets get it as a
# prefix: <id>.RunnerTests, <id>.widget), the name
# under the icon, and the customer app's extras (sarvamed:// links, Google
# sign-in, Live Activities, the App Group and Sign in with Apple) only in the
# customer app. The Partner apps sign with Runner/Partner.entitlements, which
# has no App Group or keychain group, so nothing is shared between the apps.
# DEVELOPMENT_TEAM is left as it is.
if [ -f "$PBX" ]; then
  python3 - "$PBX" <<'PY'
import os, re, sys
p = sys.argv[1]
app, new = os.environ['SARVAMED_APP'], os.environ['IOS_APP_ID']
s = open(p).read()
def bundle(m):
    v = m.group(2)
    if '$(' in v:
        return m.group(0)
    if v.endswith('.RunnerTests'):
        v = new + '.RunnerTests'
    elif v.endswith('.widget'):
        v = new + '.widget'
    else:
        v = new
    return m.group(1) + v + ';'
s = re.sub(r'(PRODUCT_BUNDLE_IDENTIFIER = )"?([^";]+)"?;', bundle, s)
ent = 'Runner/Runner.entitlements' if app == 'customer' else 'Runner/Partner.entitlements'
s = re.sub(r'CODE_SIGN_ENTITLEMENTS = "?Runner/(Runner|Partner)\.entitlements"?;', 'CODE_SIGN_ENTITLEMENTS = ' + ent + ';', s)
open(p, 'w').write(s)
PY
fi
if [ -d ios/Runner ] && [ "$SARVAMED_APP" != "customer" ]; then
  cat > ios/Runner/Partner.entitlements <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict/>
</plist>
XML
fi
if [ -f ios/Runner/Info.plist ]; then
  python3 - ios/Runner/Info.plist "$APP_LABEL" <<'PY'
import os, plistlib, sys
p, label = sys.argv[1], sys.argv[2]
app = os.environ['SARVAMED_APP']
d = plistlib.load(open(p, 'rb'))
partner_names = {'SarvaMed Pharmacy', 'SarvaMed Rider', 'SarvaMed Partner'}
d['CFBundleDisplayName'] = label
if app == 'customer':
    if d.get('CFBundleName') in partner_names:
        d['CFBundleName'] = 'sarvamed'
else:
    d['CFBundleName'] = label
    d['CFBundleSpokenName'] = label.replace('SarvaMed', 'Sarva Med')
    for k in ['INAlternativeAppNames', 'CFBundleURLTypes', 'GIDClientID', 'NSSupportsLiveActivities']:
        d.pop(k, None)
# Location: the Rider and Partner apps share it during a delivery, also in
# the background; the others only while in use.
modes = [m for m in d.get('UIBackgroundModes', []) if m != 'location']
if app in ('rider', 'partner'):
    why = label + ' shares your location during a delivery so the customer can follow it.'
    d['NSLocationWhenInUseUsageDescription'] = why
    d['NSLocationAlwaysAndWhenInUseUsageDescription'] = why
    modes.append('location')
else:
    d.pop('NSLocationAlwaysAndWhenInUseUsageDescription', None)
    d['NSLocationWhenInUseUsageDescription'] = (
        'SarvaMed Pharmacy uses your location to set your store’s address.' if app == 'pharmacy' else
        'SarvaMed uses your location to fill in your delivery address and find the nearest pharmacy.')
if modes: d['UIBackgroundModes'] = modes
else: d.pop('UIBackgroundModes', None)
if app == 'customer':
    d['CFBundleSpokenName'] = 'Sarva Med'
plistlib.dump(d, open(p, 'wb'))
PY
fi

# Rider and Partner apps: location keeps reaching the server with the screen
# off during a delivery. Only for those builds, so the customer and pharmacy
# apps ask for nothing extra (Android here; iOS in the block above): run with
# SARVAMED_APP=rider (or partner) and build with
# --dart-define=RIDER_BACKGROUND_LOCATION=true (see
# lib/partner/rider/rider_location.dart). Any other value takes it out again.
if [ "$SARVAMED_APP" = "rider" ] || [ "$SARVAMED_APP" = "partner" ]; then
  if [ -f "$M" ]; then
    python3 - "$M" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
for x in ['FOREGROUND_SERVICE', 'FOREGROUND_SERVICE_LOCATION', 'WAKE_LOCK']:
    tag = f'<uses-permission android:name="android.permission.{x}"/>'
    if tag not in s:
        s = s.replace('<application', tag + '\n    <application', 1)
open(p, 'w').write(s)
PY
  fi
else
  if [ -f "$M" ]; then
    python3 - "$M" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
for x in ['FOREGROUND_SERVICE', 'FOREGROUND_SERVICE_LOCATION', 'WAKE_LOCK']:
    s = re.sub(r'<uses-permission android:name="android\.permission\.' + x + r'"/>\s*', '', s)
open(p, 'w').write(s)
PY
  fi
fi

# Partner app push (Firebase Cloud Messaging). Every build compiles without
# the Firebase files; the Partner app turns push on when they are there:
#   android/app/google-services.json        (Firebase Android app com.sarvamed.partner)
#   ios/Runner/GoogleService-Info.plist     (iOS, once the Partner app has its own target)
# Neither is committed (.gitignore). See docs/PARTNER_APP.md.
#
# Android: the loud order sound of the partner_orders channel, kept through
# resource shrinking (Dart asks for it by name).
if [ -d android/app/src/main/res ]; then
  mkdir -p android/app/src/main/res/raw
  cp assets/sounds/partner_order.wav android/app/src/main/res/raw/partner_order.wav
  cat > android/app/src/main/res/raw/keep.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@raw/partner_order" />
XML
fi
# Android: FCM's default channel, and Firebase's minimum Android (7.0, API 24).
if [ -f "$M" ] && ! grep -q default_notification_channel_id "$M"; then
  python3 - "$M" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
meta = ('<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="partner_orders" />\n'
        '    </application>')
s = s.replace('</application>', meta, 1)
open(p, 'w').write(s)
PY
fi
G=android/app/build.gradle.kts
if [ -f "$G" ] && ! grep -q "google-services" "$G"; then
  python3 - "$G" android/settings.gradle.kts <<'PY'
import os, re, sys
p, settings = sys.argv[1], sys.argv[2]
s = open(p).read()
known = os.path.exists(settings) and 'com.google.gms.google-services' in open(settings).read()
decl = '    id("com.google.gms.google-services")' + ('' if known else ' version "4.4.2"') + ' apply false\n'
i = s.find('plugins {')
if i >= 0:
    j = s.find('\n', i) + 1
    s = s[:j] + decl + s[j:]
s = re.sub(r'minSdk = flutter\.minSdkVersion', 'minSdk = maxOf(flutter.minSdkVersion, 24)', s, count=1)
s += '''
// Firebase push for the Partner app only, and only when its
// google-services.json (for com.sarvamed.partner) is in android/app.
if (sarvamedApp == "partner" && file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}
'''
open(p, 'w').write(s)
PY
fi
# Pharmacy and Rider apps too, each only when google-services.json has a
# Firebase Android app for its own id (or the plugin fails the build).
if [ -f "$G" ] && grep -q 'sarvamedApp == "partner" && file("google-services.json").exists()' "$G"; then
  python3 - "$G" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace('''// Firebase push for the Partner app only, and only when its
// google-services.json (for com.sarvamed.partner) is in android/app.
if (sarvamedApp == "partner" && file("google-services.json").exists()) {''',
'''// Firebase push for the Partner, Pharmacy and Rider apps, each only when
// android/app/google-services.json has a Firebase Android app for its id.
if (sarvamedApp != "customer" && file("google-services.json").let { it.exists() && it.readText().contains("\\"$sarvamedAppId\\"") }) {''')
open(p, 'w').write(s)
PY
fi
# iOS (Partner, Pharmacy and Rider builds): the Firebase file in the app, and
# push in the background. The GoogleService-Info.plist must be for that app's
# bundle id; the entitlements are the Partner apps' own (see above).
if [ "$SARVAMED_APP" != "customer" ] && [ -f ios/Runner/GoogleService-Info.plist ]; then
  if [ -x /usr/libexec/PlistBuddy ]; then
    /usr/libexec/PlistBuddy -c "Add :UIBackgroundModes array" ios/Runner/Info.plist 2>/dev/null || true
    /usr/libexec/PlistBuddy -c "Print :UIBackgroundModes" ios/Runner/Info.plist | grep -q remote-notification ||
      /usr/libexec/PlistBuddy -c "Add :UIBackgroundModes: string remote-notification" ios/Runner/Info.plist
    E=ios/Runner/Partner.entitlements
    [ -f "$E" ] && { /usr/libexec/PlistBuddy -c "Add :aps-environment string development" "$E" 2>/dev/null || true; }
  fi
  ruby -e '
    begin
      require "xcodeproj"
      p = Xcodeproj::Project.open("ios/Runner.xcodeproj")
      t = p.targets.find { |x| x.name == "Runner" }
      g = p.main_group.find_subpath("Runner", false)
      unless g.files.any? { |f| f.path == "GoogleService-Info.plist" }
        t.resources_build_phase.add_file_reference(g.new_reference("GoogleService-Info.plist"))
        p.save
      end
    rescue LoadError
      warn "xcodeproj gem missing: add ios/Runner/GoogleService-Info.plist to the Runner target in Xcode"
    end' || true
fi

# Web (the Partner website for pharmacy counters): its name in the tab.
if [ -f web/index.html ]; then
  sed -i.bak 's#<title>[^<]*</title>#<title>SarvaMed Partner</title>#; s#content="A new Flutter project."#content="SarvaMed Partner: orders for pharmacies"#' web/index.html && rm -f web/index.html.bak
fi
if [ -f web/manifest.json ]; then
  python3 - web/manifest.json <<'PY'
import json, sys
p = sys.argv[1]
m = json.load(open(p))
m.update({'name': 'SarvaMed Partner', 'short_name': 'SarvaMed Partner', 'description': 'Orders for pharmacies', 'theme_color': '#10243E', 'background_color': '#F4F6FA'})
json.dump(m, open(p, 'w'), indent=4)
PY
fi

# Web (the SarvaMed Partner website, lib/main_partner.dart): its name, icons
# and colours, and no service worker (tool/web/flutter_bootstrap.js). See
# docs/PARTNER_WEB_DEPLOY.md.
if [ -d web ]; then
  cp tool/web/flutter_bootstrap.js web/flutter_bootstrap.js
  cp tool/web/favicon.png web/favicon.png
  mkdir -p web/icons && cp tool/web/icons/*.png web/icons/
  python3 - <<'PY'
import json, re
m = {
    "name": "SarvaMed Partner",
    "short_name": "SarvaMed Partner",
    "description": "SarvaMed Partner: orders for pharmacies, and the SarvaMed team's admin.",
    "start_url": ".",
    "scope": ".",
    "display": "standalone",
    "background_color": "#F3F6FA",
    "theme_color": "#10243E",
    "orientation": "any",
    "prefer_related_applications": False,
    "icons": [
        {"src": "icons/Icon-192.png", "sizes": "192x192", "type": "image/png"},
        {"src": "icons/Icon-512.png", "sizes": "512x512", "type": "image/png"},
        {"src": "icons/Icon-maskable-192.png", "sizes": "192x192", "type": "image/png", "purpose": "maskable"},
        {"src": "icons/Icon-maskable-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"},
    ],
}
open("web/manifest.json", "w").write(json.dumps(m, indent=2) + "\n")
p = "web/index.html"
s = open(p).read()
s = re.sub(r"<title>.*?</title>", "<title>SarvaMed Partner</title>", s, flags=re.S)
s = re.sub(r'<meta name="apple-mobile-web-app-title" content="[^"]*">', '<meta name="apple-mobile-web-app-title" content="SarvaMed Partner">', s)
s = re.sub(r'<meta name="description" content="[^"]*">', '<meta name="description" content="SarvaMed Partner: orders for pharmacies, and the SarvaMed team\'s admin.">', s)
s = re.sub(r'<link rel="apple-touch-icon" href="[^"]*">', '<link rel="apple-touch-icon" href="icons/apple-touch-icon.png">', s)
if 'name="theme-color"' not in s:
    s = s.replace("</head>", '  <meta name="theme-color" content="#10243E">\n</head>', 1)
open(p, "w").write(s)
PY
fi

# A build folder made for another app keeps that app's extensions (the
# customer app's home screen widget) inside Runner.app, so the next app
# would carry them and fail to install or sign. Start clean on a switch.
LAST_APP_FILE=build/.sarvamed_app
LAST_APP="$(cat "$LAST_APP_FILE" 2>/dev/null || true)"
if [ "$LAST_APP" != "$SARVAMED_APP" ]; then
  if [ -d build/ios ]; then
    rm -rf build/ios
    echo "  removed build/ios (it was built for ${LAST_APP:-another app})"
  fi
  rm -rf build/app/outputs build/app/intermediates/merged_manifests 2>/dev/null || true
fi
mkdir -p build && printf '%s\n' "$SARVAMED_APP" > "$LAST_APP_FILE"

ANDROID_NOTE="build with --dart-define=SARVAMED_APP=$SARVAMED_APP"
[ "$SARVAMED_APP" = customer ] && ANDROID_NOTE="no --dart-define needed"
echo "patch_platforms: SARVAMED_APP=$SARVAMED_APP \"$APP_LABEL\""
[ -d ios ] && echo "  iOS bundle id:   $IOS_APP_ID (signing team left as it is)"
[ -d android ] && echo "  Android app id:  $APP_ID ($ANDROID_NOTE)"
true
