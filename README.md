# ScreenDeck

A small, free macOS menu bar app for **external monitor brightness, contrast and volume (DDC/CI)**,
resolution switching and **window snapping**. Native Swift, Apple Silicon. The interface is in Turkish.

<img src="docs-assets/menu.png" alt="ScreenDeck menu: brightness, contrast, volume, input and resolution controls for each display" width="344">

## Features

- Per-display brightness, contrast and volume (DDC/CI on the external monitor), plus software dimming below the hardware minimum
- Brightness and volume keys control the display of the focused window
- Resolution and input source switching, True Tone and Night Shift toggles
- Sync the external monitor with the MacBook brightness, 20-20-20 eye break reminder, dim when idle
- Window management: `⌃⌥` shortcuts, `⌘` + drag zones, snap to screen edges
- Rescue shortcut `⌃⌥⌘0`: sets brightness back to 70% and removes dimming
- From version 0.2: checks GitHub for new releases at launch and daily, verifies the signature of the download and asks before installing

## Install

```bash
brew tap omerkeskin55/screendeck https://github.com/omerkeskin55/screendeck
```

```bash
brew install --cask omerkeskin55/screendeck/screendeck
```

Homebrew asks you to trust this repository on first install. You can also download the zip from
[Releases](https://github.com/omerkeskin55/screendeck/releases/latest). The app is notarized by Apple.

## Requirements

- Apple Silicon Mac, macOS 14 or later
- Accessibility permission (System Settings → Privacy & Security → Accessibility) for the keys and window management
- DDC works only when exactly one external display is connected

Brightness, DDC, True Tone and Night Shift use undocumented Apple APIs, so a macOS update may break them.

## Build from source

```bash
./scripts/build-app.sh
open build/ScreenDeck.app
```

With Xcode: open `ScreenDeck.xcodeproj` and put your team ID in `Signing.local.xcconfig` as
`DEVELOPMENT_TEAM = …`. The project is generated from `project.yml` with `xcodegen generate`.

Tests: `swift test`. Tests that touch real displays run only with `SCREENDECK_HW=1`.

## Türkçe

Harici ekranın parlaklık, kontrast ve sesini, çözünürlüğü ve pencere düzenini menü çubuğundan yöneten
küçük bir macOS uygulaması. Arayüz Türkçedir; kurulum için yukarıdaki iki komutu çalıştırın.

## License

MIT
