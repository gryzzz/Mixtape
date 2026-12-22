# Homebrew : brew tap gryzzz/mixtape https://github.com/gryzzz/mixtape
#            brew install --cask mixtape
# Mis à jour automatiquement par .github/workflows/build.yml à chaque nouvelle version.
cask "mixtape" do
  version "3.14.0"
  sha256 "381ff5cf559f1387fa10564e89b87bcea64c918c9d353d83721fd382a8320ae4"

  url "https://github.com/gryzzz/mixtape/releases/download/v#{version}/Mixtape-Mac.dmg"
  name "Mixtape"
  desc "Animated lyrics wallpaper and screen saver for Spotify and Apple Music"
  homepage "https://github.com/gryzzz/mixtape"

  livecheck do
    url :url
    strategy :github_latest
  end

  # L'app propose elle-même ses mises à jour
  auto_updates true
  depends_on macos: ">= :sonoma"

  app "Mixtape Mac.app"
  screen_saver "Économiseur Mixtape.saver", target: "Mixtape.saver"

  # L'app n'est pas signée par Apple : on retire la quarantaine (comme install.sh)
  # pour éviter le blocage « Apple n'a pas pu vérifier… ».
  postflight do
    [
      "#{appdir}/Mixtape Mac.app",
      "#{Dir.home}/Library/Screen Savers/Mixtape.saver",
    ].each do |path|
      system_command "/usr/bin/xattr",
                     args:         ["-dr", "com.apple.quarantine", path],
                     must_succeed: false
    end
  end

  uninstall quit: "com.moadbouniet.mixtapemac"

  zap trash: [
    "~/Library/Caches/com.moadbouniet.mixtapemac",
    "~/Library/Containers/com.apple.ScreenSaver.Engine.legacyScreenSaver/Data/Library/Preferences/ByHost/com.moadbouniet.mixtapemac.saver*.plist",
    "~/Library/HTTPStorages/com.moadbouniet.mixtapemac",
    "~/Library/Preferences/com.moadbouniet.mixtapemac.plist",
    "~/Library/Saved Application State/com.moadbouniet.mixtapemac.savedState",
  ]

  caveats <<~EOS
    Mixtape n'est pas signée par Apple. La quarantaine est retirée automatiquement ;
    si macOS bloque quand même l'ouverture : Réglages Système › Confidentialité et
    sécurité › « Ouvrir quand même » (une seule fois).

    Mixtape is not signed by Apple. The quarantine flag is removed automatically;
    if macOS still blocks it: System Settings › Privacy & Security › "Open Anyway".
  EOS
end
