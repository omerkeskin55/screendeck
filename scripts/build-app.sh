#!/bin/bash
# EkranKontrol.app paketini üretir ve ad-hoc imzalar.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release >/dev/null
BIN="$(swift build -c release --show-bin-path)/EkranKontrol"
APP="build/EkranKontrol.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/EkranKontrol"
cp Resources/Info.plist "$APP/Contents/Info.plist"
# Ad-hoc imza her derlemede değişen bir cdhash'e bağlanırsa macOS Erişilebilirlik iznini unutur.
# Tanımlayıcı gereksinimi paket kimliğine sabitlemek izni derlemeler arasında korur.
codesign --force --sign - -r='designated => identifier "com.local.EkranKontrol"' "$APP"
echo "Hazır: $APP"
