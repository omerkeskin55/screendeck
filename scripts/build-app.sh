#!/bin/bash
# ScreenDeck.app paketini üretir ve imzalar.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release >/dev/null
BIN="$(swift build -c release --show-bin-path)/ScreenDeck"
APP="build/ScreenDeck.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/ScreenDeck"
cp Resources/Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Xcode kimliği değişken olarak tutar; burada gerçek değer yazılır.
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.okeskin.ScreenDeck" "$APP/Contents/Info.plist"
# Kararlı bir imza kimliği Erişilebilirlik iznini derlemeler arasında korur.
# SIGN_IDENTITY verilmezse anahtar zincirindeki ilk geçerli "Apple Development" kimliği kullanılır;
# o da yoksa ad-hoc imzaya (kimliğe sabitlenmiş gereksinimle) düşülür. İmza yalnızca yerelde kalır.
IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/^ *[0-9]*) \([0-9A-F]*\) "Apple Development:.*/\1/p' | head -1)}"
if [ -n "$IDENTITY" ]; then
    codesign --force --sign "$IDENTITY" "$APP"
else
    codesign --force --sign - -r='designated => identifier "com.okeskin.ScreenDeck"' "$APP"
fi
echo "Hazır: $APP"
