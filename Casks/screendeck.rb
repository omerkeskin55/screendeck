cask "screendeck" do
  version "0.1"
  sha256 "6cef4f0cb7f6bc9d7e148798100c22cb028724cf888ea92cf7bce309dd0c5ba3"

  url "https://github.com/omerkeskin55/screendeck/releases/download/v#{version}/ScreenDeck-#{version}.zip"
  name "ScreenDeck"
  desc "Menu bar display control and window layout"
  homepage "https://github.com/omerkeskin55/screendeck"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "ScreenDeck.app"

  zap trash: "~/Library/Application Support/EkranKontrol"
end
