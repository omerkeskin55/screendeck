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
# Kararlı bir imza kimliği Erişilebilirlik iznini derlemeler arasında korur.
# SIGN_IDENTITY verilmezse anahtar zincirindeki ilk geçerli "Apple Development" kimliği kullanılır;
# o da yoksa ad-hoc imzaya (kimliğe sabitlenmiş gereksinimle) düşülür. İmza yalnızca yerelde kalır.
IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development:[^"]*\)".*/\1/p' | head -1)}"
if [ -n "$IDENTITY" ]; then
    codesign --force --sign "$IDENTITY" "$APP"
else
    codesign --force --sign - -r='designated => identifier "com.local.EkranKontrol"' "$APP"
fi
echo "Hazır: $APP"
