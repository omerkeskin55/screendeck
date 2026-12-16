#!/bin/bash
# Sürüm yayınlar: Developer ID ile imzala, Apple'a onaylat (notarize), GitHub release aç, Homebrew cask'ını güncelle.
# Sürüm numarası Resources/Info.plist'ten okunur. Ön koşullar:
#   1) "Developer ID Application" sertifikası (Xcode → Settings → Accounts → Manage Certificates)
#   2) xcrun notarytool store-credentials screendeck   (bir kez)
# Ya da Xcode ile: Product → Archive → Distribute App → Direct Distribution, sonra
#   scripts/release.sh /dışa/aktarılan/ScreenDeck.app   (ikisine de gerek kalmaz)
set -euo pipefail
cd "$(dirname "$0")/.."

REPO="omerkeskin55/screendeck"
TAP="omerkeskin55/homebrew-tap"
PROFILE="${NOTARY_PROFILE:-screendeck}"

fail() { echo "HATA: $*" >&2; exit 1; }

[ -z "$(git status --porcelain)" ] || fail "commit edilmemiş değişiklik var."
[ "$(git branch --show-current)" = main ] || fail "main dalında değilsin."

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
ZIP="build/ScreenDeck-$VERSION.zip"
EXPORTED="${1:-}"
mkdir -p build
swift test

if [ -n "$EXPORTED" ]; then
    # Xcode'dan dışa aktarılmış, onaylanmış uygulama: yalnızca doğrulanıp paketlenir.
    APP="$EXPORTED"
    [ -d "$APP" ] || fail "uygulama bulunamadı: $APP"
    # Doğrudan `| grep -q` kullanılmaz: grep erken çıkınca codesign SIGPIPE alır ve pipefail hata sayar.
    SIGNATURE="$(codesign -dvv "$APP" 2>&1)"
    [[ "$SIGNATURE" == *"Authority=Developer ID Application"* ]] || fail "Developer ID ile imzalanmamış."
    xcrun stapler validate "$APP" >/dev/null || fail "Apple onayı (notarization) uygulamaya eklenmemiş."
    [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")" = "$VERSION" ] \
        || fail "uygulamanın sürümü Resources/Info.plist ile aynı değil."
else
    IDENTITY="$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -1)"
    [ -n "$IDENTITY" ] || fail "'Developer ID Application' sertifikası yok."
    APP="build/ScreenDeck.app"
    SIGN_IDENTITY="$IDENTITY" scripts/build-app.sh
    codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
    codesign --verify --strict "$APP"
    ditto -c -k --keepParent "$APP" "$ZIP"
    xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait | tee build/notary.log
    grep -q "status: Accepted" build/notary.log || fail "Apple onaylamadı; build/notary.log dosyasına bak."
    xcrun stapler staple "$APP"
    rm "$ZIP"
fi
ditto -c -k --keepParent "$APP" "$ZIP"
SHA="$(shasum -a 256 "$ZIP" | cut -d' ' -f1)"

git push origin main
gh release create "v$VERSION" "$ZIP" --repo "$REPO" --target main --title "ScreenDeck $VERSION" --generate-notes

gh repo view "$TAP" >/dev/null 2>&1 || gh repo create "$TAP" --public --add-readme --description "Homebrew tap"
WORK="$(mktemp -d)"
gh repo clone "$TAP" "$WORK/tap" -- -q
mkdir -p "$WORK/tap/Casks"
cat > "$WORK/tap/Casks/screendeck.rb" <<CASK
cask "screendeck" do
  version "$VERSION"
  sha256 "$SHA"

  url "https://github.com/$REPO/releases/download/v#{version}/ScreenDeck-#{version}.zip"
  name "ScreenDeck"
  desc "Menu bar display control and window layout"
  homepage "https://github.com/$REPO"

  depends_on arch: :arm64
  depends_on macos: ">= :sonoma"

  app "ScreenDeck.app"

  zap trash: "~/Library/Application Support/EkranKontrol"
end
CASK
git -C "$WORK/tap" config user.name "$(git config user.name)"
git -C "$WORK/tap" config user.email "$(git config user.email)"
git -C "$WORK/tap" add Casks/screendeck.rb
git -C "$WORK/tap" commit -qm "screendeck $VERSION"
git -C "$WORK/tap" push -q
rm -rf "$WORK"
echo "Yayınlandı: brew install --cask omerkeskin55/tap/screendeck"
