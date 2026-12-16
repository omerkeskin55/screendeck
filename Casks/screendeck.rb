cask "screendeck" do
  version "0.2"
  sha256 "f7d9bb13796535acd32e1c6a9e42efa8d200153f9aa7c999decd2bb13a1b295f"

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
