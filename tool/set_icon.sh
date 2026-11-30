#!/usr/bin/env bash
# Puts the SarvaMed icon (assets/icon/app_icon.png) over the default Flutter
# icons in ios/ and android/, keeping each file's size. Works on macOS (sips)
# and anywhere with Python + Pillow. Run from the repo root.
set -e
SRC=assets/icon/app_icon.png
[ -f "$SRC" ] || { echo "missing $SRC"; exit 1; }
n=0
for f in ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png android/app/src/main/res/mipmap-*/ic_launcher.png; do
  [ -f "$f" ] || continue
  if command -v sips >/dev/null 2>&1; then
    w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}')
    cp "$SRC" "$f.tmp.png" && sips -z "$w" "$w" "$f.tmp.png" >/dev/null && mv "$f.tmp.png" "$f"
  else
    python3 - "$SRC" "$f" <<'PY'
import sys
from PIL import Image
w = Image.open(sys.argv[2]).size[0]
Image.open(sys.argv[1]).convert('RGB').resize((w, w), Image.LANCZOS).save(sys.argv[2])
PY
  fi
  n=$((n+1))
done
echo "SarvaMed icon written to $n files"
