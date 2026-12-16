cask "screendeck" do
  version "0.3"
  sha256 "a8ad3eab78255ea1647cd3a319bd2477b11aab0d86086f37a0f13fee6f5d001b"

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
