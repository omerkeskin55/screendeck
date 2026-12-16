cask "screendeck" do
  version "0.4"
  sha256 "ed626e91ab8ee4a03ae0ad8adaf758b7d49c1c9fa1e6d6b56ce6f36617c9e321"

  url "https://github.com/omerkeskin55/screendeck/releases/download/v#{version}/ScreenDeck-#{version}.zip"
  name "ScreenDeck"
  desc "Menu bar display control and window layout"
  homepage "https://github.com/omerkeskin55/screendeck"

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "ScreenDeck.app"

  zap trash: "~/Library/Application Support/ScreenDeck"
end
