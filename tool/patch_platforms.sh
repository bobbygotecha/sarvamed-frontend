#!/usr/bin/env bash
# Run after `flutter create` (CI does this): settings the generated platform
# folders need for the 3D viewer, which loads from http://127.0.0.1.
set -e
M=android/app/src/main/AndroidManifest.xml
if [ -f "$M" ] && ! grep -q usesCleartextTraffic "$M"; then
  sed -i.bak 's/<application/<application android:usesCleartextTraffic="true"/' "$M" && rm -f "$M.bak"
fi
