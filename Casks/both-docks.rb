cask "both-docks" do
  version "1.0.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/probablyian/homebrew-both-docks/releases/download/v#{version}/BothDocks-#{version}.zip"
  name "BothDocks"
  desc "Dock for the displays the system Dock is not on"
  homepage "https://github.com/probablyian/homebrew-both-docks"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :arm64
  depends_on macos: :tahoe

  app "BothDocks.app"

  uninstall quit: "io.github.probablyian.both-docks"

  zap :not_required
end
