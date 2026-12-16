# ScreenDeck

A small macOS menu bar app for display control and window layout. The interface is in Turkish.

Ekran kontrolü ve pencere düzeni için küçük bir macOS menü çubuğu uygulaması.

## Özellikler

- Ekran başına parlaklık, kontrast ve ses (harici ekranda DDC/CI), yazılımla ekstra kısma
- Klavyenin parlaklık ve ses tuşları odaktaki pencerenin ekranını ayarlar
- Çözünürlük ve giriş kaynağı seçimi, True Tone ve Night Shift anahtarları
- Harici ekranı MacBook parlaklığına senkronlama, 20-20-20 göz molası, boştayken kısma
- Pencere düzeni: `⌃⌥` kısayolları, `⌘` + sürükleyince bölgeler, kenara yapıştırma
- Kurtarma kısayolu `⌃⌥⌘0`: parlaklığı %70'e getirir, kısmayı sıfırlar

Uygulama açılışta ve günde bir GitHub'daki son sürüme bakar, yenisini indirip imzasını doğrular;
kurmak için menüden onay ister.

## Gereksinimler

- Apple Silicon Mac, macOS 14 veya üstü
- Klavye tuşları ve pencere düzeni için System Settings → Privacy & Security → Accessibility izni
- DDC yalnızca tek harici ekran bağlıyken çalışır

Uygulama parlaklık, DDC, True Tone ve Night Shift için Apple'ın belgelenmemiş API'lerini kullanır;
bir macOS güncellemesi bunları bozabilir.

## Kurulum

```bash
brew tap omerkeskin55/screendeck https://github.com/omerkeskin55/screendeck
```

```bash
brew install --cask omerkeskin55/screendeck/screendeck
```

Homebrew ilk kurulumda bu depoya güvenip güvenmediğini sorar.

## Kaynaktan derleme

```bash
./scripts/build-app.sh
open build/ScreenDeck.app
```

Xcode ile: `ScreenDeck.xcodeproj` dosyasını aç. Takım kimliğini `Signing.local.xcconfig` içine
`DEVELOPMENT_TEAM = …` olarak yaz. Proje `project.yml` dosyasından `xcodegen generate` ile üretilir.

Testler: `swift test`. Gerçek ekrana dokunan testler yalnızca `SCREENDECK_HW=1` ile çalışır.

## Lisans

MIT
