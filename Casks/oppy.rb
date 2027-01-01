cask "oppy" do
  # The release workflow updates these two lines.
  version "0.1.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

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
