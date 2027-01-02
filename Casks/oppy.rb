cask "oppy" do
  # The release workflow updates these two lines.
  version "0.1.1"
  sha256 "a113ddb96ade2d3a7317a70766f69d1da6d25fe1d48c3e63219f5c530f8a41d3"

  url "https://github.com/amit-mainemer/oppy/releases/download/v#{version}/Oppy.dmg"
  name "Oppy"
  desc "Tiny robot that does things for you when you ask"
  homepage "https://amit-mainemer.github.io/oppy/"

  depends_on arch: :arm64
  depends_on macos: :ventura

  app "Oppy.app"

  uninstall quit: "io.github.amit-mainemer.oppy"

  zap trash: [
    "~/Library/Application Support/Oppy",
    "~/Library/Preferences/io.github.amit-mainemer.oppy.plist",
  ]

  caveats <<~EOS
    Oppy isn't notarized by Apple, so macOS blocks him the first time.
    Open him once, then allow him in System Settings > Privacy & Security > Open Anyway.
  EOS
end
