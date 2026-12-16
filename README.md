# ScreenDeck

A small, free macOS menu bar app to control **external monitor brightness, contrast and volume (DDC/CI)**,
switch resolutions and input sources, and **snap windows** into place. The interface is currently in Turkish.

Harici ekran kontrolü ve pencere düzeni için küçük bir macOS menü çubuğu uygulaması.

## Features

- Brightness, contrast and volume per display (DDC/CI on external monitors), plus extra software dimming
- The keyboard's brightness and volume keys act on the display of the focused window
- Resolution and input source switching, True Tone and Night Shift toggles
- Sync an external monitor with the MacBook's brightness, 20-20-20 eye break reminder, idle dimming
- Window management: `⌃⌥` shortcuts, zones on `⌘` + drag, edge snapping
- Rescue shortcut `⌃⌥⌘0`: sets brightness to 70% and clears dimming
- Updates: checks GitHub at launch and once a day, downloads and verifies new versions,
  and installs them only when you click

## Install

```bash
brew tap omerkeskin55/screendeck https://github.com/omerkeskin55/screendeck
```

```bash
brew install --cask omerkeskin55/screendeck/screendeck
```

Homebrew asks whether to trust this repository on first install. You can also download the zip from
[Releases](https://github.com/omerkeskin55/screendeck/releases/latest) and move the app to Applications.
The app is signed with a Developer ID and notarized by Apple.

## Requirements

- Apple Silicon Mac, macOS 14 or later
- Accessibility permission (System Settings → Privacy & Security → Accessibility) for media keys and window management
- DDC control works when exactly one external display is connected

ScreenDeck uses undocumented Apple APIs for brightness, DDC, True Tone and Night Shift,
so a macOS update may break those features.

## Build from source

```bash
./scripts/build-app.sh
open build/ScreenDeck.app
```

With Xcode: open `ScreenDeck.xcodeproj` and put `DEVELOPMENT_TEAM = …` in `Signing.local.xcconfig`.
The project is generated from `project.yml` with `xcodegen generate`.

Tests: `swift test`. Tests that touch real displays only run with `SCREENDECK_HW=1`.

## License

MIT
