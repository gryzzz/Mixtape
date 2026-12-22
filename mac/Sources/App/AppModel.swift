import SwiftUI
import AppKit
import Network
import Observation

/// Actions branchées par l'AppDelegate (fenêtres, menus…).
enum UpdateState: Equatable {
    case idle, downloading, installing
    case failed(String)
}

struct AppActions {
    var openPreferences: () -> Void = {}
    var runUpdater: (String) -> Void = { _ in }
    var openSettings: () -> Void = {}
    var openWelcome: () -> Void = {}
    var applyScreen: () -> Void = {}
    var uninstall: () -> Void = {}
    var relaunch: () -> Void = {}
    var openSearch: () -> Void = {}
    var openRetro: () -> Void = {}
    var closeSearch: () -> Void = {}
    var toggleLyrics: () -> Void = {}
    var toggleWallpaper: () -> Void = {}
    var toggleFullScreen: () -> Void = {}
    var openSaverSettings: () -> Void = {}
    var toggleLogin: () -> Void = {}
    var quit: () -> Void = {}
}

@MainActor
@Observable
final class AppModel {
    let player: Player
    let api: SpotifyAPI
    let lyrics: LyricsStore
    /// Décalage des paroles (réglage, par titre, retard de la sortie audio)
    let sync = LyricsSync()
    /// Extrait du clip en fond (catalogue Apple), voir MusicVideo.swift
    let clips = MusicVideoStore()
    /// Ce qui a été écouté, gardé sur ce Mac (« Ta rétro », voir Retro.swift)
    let listening = ListeningLog()

    // Pochette du morceau en cours
    var thumbnail: NSImage?
    var art: ProcessedArtwork = .empty {
        didSet { refreshShownArt() }
    }
    /// Pochette affichée : en niveaux de gris avec le thème noir et blanc
    private(set) var shownArt: ProcessedArtwork = .empty
    /// Couleurs tirées de la pochette
    var artColors: [NSColor]
    /// Couleurs utilisées partout (halo, accents), selon le thème choisi
    /// (avec un clip à l'écran, « pochette » veut dire les couleurs de la vidéo)
    var colors: [NSColor] {
        let source = clipShown != nil && !clips.colors.isEmpty ? clips.colors : artColors
        return colorTheme.colors(art: source, custom: customColor)
    }
    var palette: [Color] { colors.map { Color(nsColor: $0) } }

    // Thème de couleur
    private(set) var colorTheme: ColorTheme = ColorTheme.saved
    private(set) var customColor: NSColor = ColorTheme.savedCustom
    // Emojis qui jaillissent avec les paroles
    private(set) var emojisEnabled: Bool = UserDefaults.standard.object(forKey: "emojisEnabled") as? Bool ?? true
    /// Fond animé (aurore aux couleurs de la pochette) quand il n'y a pas de clip
    private(set) var animatedBackground: Bool = UserDefaults.standard.object(forKey: "animatedBackground") as? Bool ?? true
    /// Halo coloré sur les bords : coupé par défaut, l'image va jusqu'aux bords de l'écran
    private(set) var edgeGlow: Bool = UserDefaults.standard.bool(forKey: "edgeGlow")
    /// Plein écran : Mixtape passe par-dessus la barre des menus, le Dock et les fenêtres
    var fullScreen = false
    // Le titre en cours est-il dans « Titres likés » ? (nil = inconnu)
    var liked: Bool?
    @ObservationIgnored private var likedTrackID = ""

    // Panneaux
    var queue: [STrack] = []
    var queueError: String?
    var showQueue = true
    var showLyrics = true
    var controlsVisible = true
    var insets = EdgeInsets(top: 30, leading: 0, bottom: 80, trailing: 0)

    // Recherche
    var playlists: [SPlaylist] = []
    var recentSearches: [String] = UserDefaults.standard.stringArray(forKey: "recentSearches") ?? []
    var toast: String?
    private(set) var toastWarning = false

    // Réglages (enregistrés)
    private(set) var depthEnabled: Bool = UserDefaults.standard.object(forKey: "depthEnabled") as? Bool ?? true
    private(set) var coverEnabled: Bool = UserDefaults.standard.object(forKey: "coverEnabled") as? Bool ?? true
    /// Halo et pochette 3D au rythme du son (tempo Deezer, sans autorisation)
    private(set) var beatEnabled: Bool = UserDefaults.standard.object(forKey: "beatEnabled") as? Bool ?? true

    // Style des paroles + titre affiché en grand au changement de morceau
    private(set) var lyricsStyle: LyricsStyle = LyricsStyle.saved
    var intro: TrackInfo?
    @ObservationIgnored private var introTask: Task<Void, Never>?

    // Mode économie : animations en pause quand personne ne les voit
    private(set) var economyEnabled: Bool = UserDefaults.standard.object(forKey: "economyEnabled") as? Bool ?? true
    private(set) var economy = false
    private(set) var desktopHidden = false

    func setDesktopHidden(_ hidden: Bool) {
        guard hidden != desktopHidden else { return }
        desktopHidden = hidden
        updateEconomy()
        if !hidden { player.poll() }
    }
    @ObservationIgnored var onEconomyChange: ((Bool) -> Void)?
    @ObservationIgnored private var pausedSince: Date?

    // Mise à jour en 1 clic
    var updateState: UpdateState = .idle

    // État affiché dans le mini-lecteur
    var wallpaperVisible = true
    var launchAtLogin = false
    var availableUpdate: String?
    /// Notification macOS à chaque nouvelle version (activée par défaut)
    private(set) var updateNotifications = UpdateNotifier.shared.enabled

    func setUpdateNotifications(_ on: Bool) {
        updateNotifications = on
        UpdateNotifier.shared.setEnabled(on)
    }
    private(set) var screenIndex: Int = UserDefaults.standard.integer(forKey: "screenIndex")
    var language: String = L10n.setting

    @ObservationIgnored var actions = AppActions()
    let glowDriver = GlowDriver()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var ticks = 0
    @ObservationIgnored private var artworkKey = ""
    @ObservationIgnored private var hiResURL: URL?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    private let server = StateServer()
    @ObservationIgnored private var bpm: Double = 0
    @ObservationIgnored private var beatOffset: Double = 0
    @ObservationIgnored private var beatTimer: Timer?
    @ObservationIgnored private var beating = false
    /// La fenêtre « Toutes les paroles » est ouverte : la position doit rester précise
    @ObservationIgnored var lyricsPanelOpen = false

    /// Une lecture de l'app de musique toutes les combien de secondes ? Bureau caché : 3 suffisent
    /// (Spotify et Musique préviennent d'eux-mêmes quand le titre ou l'état change).
    nonisolated static func pollEvery(economy: Bool, lyricsPanel: Bool) -> Int {
        economy && !lyricsPanel ? 3 : 1
    }

    /// Scène « horloge derrière l'artiste » : il faut que l'analyse de la pochette l'ait jugée belle
    /// et qu'aucun clip ne passe (le clip a la priorité)
    var depthActive: Bool { depthReady && clipShown == nil }
    /// La même chose sans tenir compte du clip (aperçu des réglages, où la vidéo ne tourne pas)
    var depthReady: Bool { depthEnabled && art.depth != nil && art.sharp != nil }
    /// La pochette 3D flottante (dans la scène, la pochette est déjà au centre)
    var coverActive: Bool { coverReady && clipShown == nil }
    var coverReady: Bool { coverEnabled && !depthReady && art.sharp != nil }

    init() {
        player = Player()
        api = SpotifyAPI()
        lyrics = LyricsStore()
        artColors = Palette.defaultColors
        player.spotify.api = api
    }

    func start() {
        guard timer == nil else { return }
        player.onTrackChanged = { [weak self] track in self?.trackChanged(track) }
        player.startListening()
        if CommandLine.arguments.contains("--demo") { setDemo(true) }
        sync.start()
        clips.economyEnabled = { [weak self] in self?.economyEnabled ?? true }
        clips.start()
        player.poll()

        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t

        server.provider = { [weak self] in
            MainActor.assumeIsolated { self?.sharedStateJSON() } ?? Data("{}".utf8)
        }
        server.start(port: 8899)
    }

    private var beatActive: Bool { beatEnabled && bpm > 0 && player.isPlaying && !economy }

    /// 30 fois par seconde, seulement quand ça bat : halo et pochette au rythme.
    /// Le reste du temps le minuteur n'existe pas (sinon le Mac se réveillerait pour rien, toute la journée).
    private func startBeatIfNeeded() {
        guard beatTimer == nil, beatActive else { return }
        let b = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.beatTick() }
        }
        RunLoop.main.add(b, forMode: .common)
        beatTimer = b
    }

    private func beatTick() {
        if beatActive {
            beating = true
            let level = Beat.level(position: player.currentPosition(at: Date()), bpm: bpm, offset: beatOffset)
            glowDriver.apply(level: CGFloat(level))
            return
        }
        beatTimer?.invalidate()
        beatTimer = nil
        if beating {
            // En pause (ou tempo inconnu) : tout se calme, le halo respire doucement
            beating = false
            glowDriver.reset()
        }
    }

    /// Aligne les temps sur le début des paroles (la voix tombe presque toujours sur un temps).
    func updateBeatOffset() {
        if case .synced(let lines) = lyrics.state, let first = lines.first(where: { !$0.text.isEmpty }) {
            beatOffset = first.time
        } else {
            beatOffset = 0
        }
    }

    private func tick() {
        if player.demo || ticks % Self.pollEvery(economy: economy, lyricsPanel: lyricsPanelOpen) == 0 { player.poll() }
        tickRetro()
        if player.isPlaying { pausedSince = nil } else if pausedSince == nil { pausedSince = Date() }
        updateEconomy()
        startBeatIfNeeded()
        ticks += 1
        // peu de demandes à Spotify : au-delà d'une limite il refuse tout, même les « J'aime »
        if ticks % 60 == 0, showQueue, controlsVisible { refreshQueue() }
        if player.track == nil, !artworkKey.isEmpty { clearScene() }
        // Spotify donne parfois l'adresse de la pochette après le changement de titre
        if let track = player.track, (track.artworkURL?.absoluteString ?? "track:" + track.id) != artworkKey { loadArtwork(track) }
        // le titre a pu être liké depuis l'app Spotify
        if ticks % 300 == 0, player.isPlaying { refreshLiked() }
        if ticks % 3 == 0 { sendPendingLikes() }
    }

    private func trackChanged(_ track: TrackInfo) {
        showIntro(track)
        loadArtwork(track)
        lyrics.load(for: track)
        if track.id == DemoSong.id { clips.clear() } else { clips.load(track) }
        sync.setTrack(track.id)
        refreshLiked()
        // la file d'attente donne le titre suivant : ses paroles sont chargées d'avance
        refreshQueueSoon()
        bpm = 0
        beatOffset = 0
        if track.id == DemoSong.id {
            bpm = DemoSong.bpm
            updateBeatOffset()
            return
        }
        guard !track.isSpoken else { return }
        let id = track.id
        Task {
            let found = await TempoService.bpm(artist: track.primaryArtist, title: track.name, duration: track.duration)
            guard player.track?.id == id else { return }
            bpm = found ?? 0
            // les paroles arrivent souvent juste après : on recale les temps dessus
            for _ in 0..<10 {
                updateBeatOffset()
                if beatOffset > 0 { break }
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    // MARK: Thèmes de couleur

    func setColorTheme(_ theme: ColorTheme) {
        colorTheme = theme
        UserDefaults.standard.set(theme.rawValue, forKey: "colorTheme")
        refreshShownArt()
    }

    func setCustomColor(_ color: NSColor) {
        guard let c = color.usingColorSpace(.sRGB) else { return }
        customColor = c
        UserDefaults.standard.set([c.redComponent, c.greenComponent, c.blueComponent], forKey: "customColor")
        if colorTheme != .custom { setColorTheme(.custom) }
    }

    @ObservationIgnored private var grayTask: Task<Void, Never>?

    private func refreshShownArt() {
        grayTask?.cancel()
        guard colorTheme == .mono else { shownArt = art; return }
        let source = art
        grayTask = Task {
            let gray = await Task.detached(priority: .userInitiated) { source.grayscale() }.value
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: 0.5)) { self.shownArt = gray }
        }
    }

    func setEmojis(_ on: Bool) {
        emojisEnabled = on
        UserDefaults.standard.set(on, forKey: "emojisEnabled")
    }

    /// Mode démo : une chanson inventée joue en boucle, pour voir l'effet (ou filmer) sans musique.
    func setDemo(_ on: Bool) {
        if on {
            if let cover = DemoSong.cover { LocalArtwork.shared.store(cover, key: DemoSong.id) }
            player.startDemo()
            showToast(T("Mode démo : chanson inventée, sans le son"))
            return
        }
        player.stopDemo()
        if player.track == nil { clearScene() }
    }

    /// Plus aucun titre (démo quittée, passage à un service qui ne joue rien) : rien de l'ancien ne reste à l'écran.
    private func clearScene() {
        lyrics.clear()
        clips.clear()
        artworkKey = ""
        hiResURL = nil
        thumbnail = nil
        withAnimation(.easeInOut(duration: 0.8)) { art = .empty }
        artColors = Palette.defaultColors
        bpm = 0
        beatOffset = 0
        liked = nil
    }

    func setAnimatedBackground(_ on: Bool) {
        animatedBackground = on
        UserDefaults.standard.set(on, forKey: "animatedBackground")
    }

    func setEdgeGlow(_ on: Bool) {
        edgeGlow = on
        UserDefaults.standard.set(on, forKey: "edgeGlow")
    }

    /// Retire l'emoji d'un mot (il ne reviendra plus) : clic droit sur le bureau.
    func blockEmoji(word: String) {
        EmojiWords.block(word)
        emojiBlockVersion += 1
    }

    /// Change quand un mot perd son emoji : force le menu et les paroles à se redessiner
    var emojiBlockVersion = 0

    // MARK: J'aime

    /// « J'aime » refusés par la limite de Spotify, à renvoyer (gardés si l'app redémarre)
    @ObservationIgnored private var pendingLikes: [String: Bool] =
        UserDefaults.standard.dictionary(forKey: "pendingLikes") as? [String: Bool] ?? [:] {
        didSet { UserDefaults.standard.set(pendingLikes, forKey: "pendingLikes") }
    }
    @ObservationIgnored private var sendingLikes = false

    /// Envoie un « J'aime » en attente dès que Spotify l'accepte (un seul à la fois).
    private func sendPendingLikes() {
        guard !sendingLikes, api.isConnected, api.waitSeconds == 0, let next = pendingLikes.first else { return }
        sendingLikes = true
        Task {
            defer { sendingLikes = false }
            do {
                try await api.setSaved(uri: next.key, saved: next.value)
            } catch APIError.http(let code, _) where code != 401 && code < 500 {
                // refus définitif : inutile d'insister
            } catch {
                return
            }
            // changé d'avis pendant l'envoi : la nouvelle demande reste à envoyer
            if pendingLikes[next.key] == next.value { pendingLikes[next.key] = nil }
        }
    }

    /// Compte les clics sur le cœur : une vérification plus ancienne est ignorée
    @ObservationIgnored private var likeEdits = 0

    /// Vérifie si le titre en cours est déjà dans « Titres likés ».
    func refreshLiked() {
        guard let id = player.track?.id, id.hasPrefix("spotify:track:") else { liked = nil; return }
        if id != likedTrackID { liked = nil; likedTrackID = id }
        // un « J'aime » en attente d'envoi : c'est lui qui compte
        if let waiting = pendingLikes[id] { liked = waiting; return }
        guard api.isConnected, api.hasAllPermissions else { return }
        let edit = likeEdits
        Task {
            // on laisse passer les titres sautés à la suite
            try? await Task.sleep(for: .seconds(1))
            guard player.track?.id == id else { return }
            // une erreur passagère ne vide pas le cœur ; un clic fait entre-temps a priorité
            guard let saved = try? await api.isSaved(uri: id) else { return }
            guard player.track?.id == id, edit == likeEdits else { return }
            liked = saved
        }
    }

    func toggleLike() {
        guard let track = player.track, track.id.hasPrefix("spotify:track:") else { return }
        guard api.isConnected else {
            askSpotify(T("Connecte Spotify dans les réglages pour liker des titres"))
            return
        }
        guard api.hasAllPermissions else {
            askSpotify(T("Reconnecte Spotify dans les réglages pour liker des titres"))
            return
        }
        let newValue = !(liked ?? false)
        likeEdits += 1
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { liked = newValue }
        Task {
            do {
                pendingLikes[track.id] = nil
                try await api.setSaved(uri: track.id, saved: newValue)
                showToast(newValue ? T("Ajouté à tes Titres likés") : T("Retiré de tes Titres likés"))
            } catch {
                likeEdits += 1
                if case APIError.tooMany(let seconds) = error {
                    // Spotify fait patienter : le cœur reste comme demandé, l'envoi se fera tout seul
                    pendingLikes[track.id] = newValue
                    showToast(T("J'aime noté, envoyé à Spotify dans ") + RateLimit.label(seconds))
                    return
                }
                if player.track?.id == track.id { liked = !newValue }
                if case APIError.notConnected = error {
                    // session expirée (Spotify la coupe au bout de 6 mois) : on ouvre la reconnexion
                    askSpotify(T("Reconnecte Spotify dans les réglages pour liker des titres"))
                } else {
                    // la vraie raison, sinon impossible de savoir quoi faire
                    showToast(T("Impossible de modifier tes Titres likés") + " · " + error.localizedDescription, warning: true)
                }
                return
            }
            // la réponse d'une vérification partie avant l'enregistrement ne compte plus
            likeEdits += 1
        }
    }

    /// Le message s'affiche sur le bureau, souvent caché par les fenêtres : on ouvre aussi les réglages.
    private func askSpotify(_ message: String) {
        showToast(message, warning: true)
        actions.openPreferences()
    }

    // MARK: Réglages

    func setDepth(_ on: Bool) {
        depthEnabled = on
        UserDefaults.standard.set(on, forKey: "depthEnabled")
    }

    func setCover(_ on: Bool) {
        coverEnabled = on
        UserDefaults.standard.set(on, forKey: "coverEnabled")
    }

    func setScreen(_ index: Int) {
        screenIndex = index
        UserDefaults.standard.set(index, forKey: "screenIndex")
        actions.applyScreen()
    }

    func cycleLanguage() {
        let next = L10n.next(L10n.setting)
        L10n.setting = next
        language = next
        actions.relaunch()
    }

    /// Cherche une nouvelle version sur GitHub (gryzzz/mixtape).
    func checkForUpdate() {
        Task {
            if let v = await Updater.check() {
                availableUpdate = v
                UpdateNotifier.shared.updateFound(v)
            }
        }
    }

    func setLyricsStyle(_ style: LyricsStyle) {
        lyricsStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: "lyricsStyle")
    }

    func setLanguage(_ code: String) {
        guard code != L10n.setting else { return }
        L10n.setting = code
        language = code
        actions.relaunch()
    }

    func cycleLyricsStyle() {
        lyricsStyle = lyricsStyle.next
        UserDefaults.standard.set(lyricsStyle.rawValue, forKey: "lyricsStyle")
    }

    /// Transition : le nouveau titre s'affiche en grand ~3 s.
    private func showIntro(_ track: TrackInfo) {
        introTask?.cancel()
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { intro = track }
        introTask = Task {
            try? await Task.sleep(for: .seconds(3))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: 0.6)) { intro = nil }
        }
    }

    func setEconomy(_ on: Bool) {
        economyEnabled = on
        UserDefaults.standard.set(on, forKey: "economyEnabled")
        updateEconomy()
    }

    /// En pause si : bureau caché (fenêtres ou app en plein écran) ou Spotify en pause depuis 5 min.
    private func updateEconomy() {
        let pausedLong = pausedSince.map { Date().timeIntervalSince($0) > 300 } ?? false
        let value = economyEnabled && (desktopHidden || pausedLong)
        guard value != economy else { return }
        economy = value
        onEconomyChange?(value)
    }

    /// Télécharge la dernière version et l'installe (l'app redémarre toute seule).
    func installUpdate() {
        guard updateState != .downloading, updateState != .installing,
              let url = URL(string: "https://github.com/\(Updater.repo)/releases/latest/download/Mixtape-Mac.dmg")
        else { return }
        updateState = .downloading
        Task {
            do {
                let (tmp, resp) = try await URLSession.shared.download(from: url)
                guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
                    updateState = .failed(T("Téléchargement impossible, réessaie plus tard."))
                    return
                }
                let dmg = FileManager.default.temporaryDirectory.appendingPathComponent("Mixtape-Update.dmg")
                try? FileManager.default.removeItem(at: dmg)
                try FileManager.default.moveItem(at: tmp, to: dmg)
                updateState = .installing
                actions.runUpdater(dmg.path)
            } catch {
                updateState = .failed(T("Téléchargement impossible, réessaie plus tard."))
            }
        }
    }

    func setBeat(_ on: Bool) {
        beatEnabled = on
        UserDefaults.standard.set(on, forKey: "beatEnabled")
    }

    // MARK: File d'attente, playlists, recherche

    func refreshQueue() {
        // la file d'attente vient de l'API Spotify : seulement quand la source est Spotify
        guard api.isConnected, player.isSpotify else { queue = []; return }
        Task {
            do {
                let q = try await api.queue()
                if q != queue { queue = q }
                if let next = q.first {
                    lyrics.prefetch(id: next.uri, name: next.name,
                                    artist: next.artists.first?.name ?? next.artistNames,
                                    album: next.album?.name ?? "", duration: Double(next.duration_ms) / 1000)
                }
                queueError = nil
            } catch {
                queueError = error.localizedDescription
            }
        }
    }

    func refreshQueueSoon() {
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            refreshQueue()
        }
    }

    func loadPlaylists() {
        guard api.isConnected else { return }
        Task {
            if let list = try? await api.myPlaylists(), list != playlists { playlists = list }
        }
    }

    func addToQueue(_ track: STrack) {
        Task {
            do {
                try await api.addToQueue(uri: track.uri)
                showToast(T("Ajouté à la file : ") + track.name)
                try? await Task.sleep(for: .milliseconds(600))
                refreshQueue()
            } catch APIError.http(let code, _) where code == 401 || code == 403 {
                showToast(T("Reconnecte Spotify dans les réglages pour ajouter à la file"))
            } catch {
                showToast(error.localizedDescription, warning: true)
            }
        }
    }

    func rememberSearch(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespaces)
        guard clean.count >= 2 else { return }
        var list = recentSearches.filter { $0.lowercased() != clean.lowercased() }
        list.insert(clean, at: 0)
        recentSearches = Array(list.prefix(8))
        UserDefaults.standard.set(recentSearches, forKey: "recentSearches")
    }

    func clearRecentSearches() {
        recentSearches = []
        UserDefaults.standard.removeObject(forKey: "recentSearches")
    }

    func showToast(_ text: String, warning: Bool = false) {
        toastWarning = warning
        toastTask?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { toast = text }
        toastTask = Task {
            try? await Task.sleep(for: .seconds(warning ? 5 : 2.2))
            if Task.isCancelled { return }
            withAnimation(.easeOut(duration: 0.3)) { toast = nil }
        }
    }

    // MARK: Pochette (calculée une seule fois par morceau, en arrière-plan)

    /// Pochette HD du morceau. `quick` : résumé de celle déjà reçue, pour ne jamais la remplacer par une autre image.
    private static func hiResURL(_ track: TrackInfo, quick: [UInt8]?) async -> URL? {
        let artists = LyricsMatch.artists(track.artist), titles = LyricsMatch.titleVariants(track.name)
        var check: ((URL) async -> Bool)?
        if let quick {
            check = { url in
                // aperçu injoignable : on ne bloque pas, la vraie image décidera
                guard let (data, _) = try? await URLSession.shared.data(from: url) else { return true }
                return await Task.detached(priority: .utility) {
                    guard let found = ArtworkProcessing.fingerprint(data) else { return false }
                    return ArtworkProcessing.sameCover(quick, found)
                }.value
            }
        }
        return await HighResArtwork.find(artist: track.primaryArtist, album: track.album, title: titles.last ?? "", matches: {
            LyricsMatch.exactTitle($0, titles) && LyricsMatch.sameArtist($1, artists)
        }, check: check)
    }

    private func loadArtwork(_ track: TrackInfo) {
        // Clé : l'adresse de la pochette, ou le titre si la source n'en donne pas
        let key = track.artworkURL?.absoluteString ?? "track:" + track.id
        guard key != artworkKey else { return }
        artworkKey = key
        hiResURL = nil
        let quickURL = track.artworkURL
        Task {
            // 1. Pochette donnée par la source (Spotify 640 px, Musique, site web) : tout de suite
            var shown = false
            var quickPrint: [UInt8]?
            var quickSide = 0
            if let url = quickURL {
                // pochette gardée en mémoire (app Musique) : pas besoin du réseau
                var data = LocalArtwork.shared.data(for: url)
                if data == nil { data = try? await URLSession.shared.data(from: url).0 }
                if let data {
                    let mask = track.id == DemoSong.id ? DemoSong.mask : nil
                    let (quick, shape) = await Task.detached(priority: .utility) {
                        (ArtworkProcessing.process(data, mask: mask), ArtworkProcessing.fingerprint(data))
                    }.value
                    guard self.artworkKey == key else { return }
                    self.thumbnail = NSImage(data: data)
                    withAnimation(.easeInOut(duration: 0.8)) { self.art = quick }
                    if !quick.colors.isEmpty { self.artColors = quick.colors }
                    shown = quick.sharp != nil
                    quickPrint = shape
                    quickSide = quick.sharp?.width ?? 0
                }
            }

            // 2. Même pochette en haute définition (3000 px), remplacée en fondu
            // (Apple Music en streaming et les lecteurs web ne donnent pas toujours l'album : on cherche alors par le titre)
            guard let hiURL = await Self.hiResURL(track, quick: quickPrint),
                  let (hiData, _) = try? await URLSession.shared.data(from: hiURL) else {
                // aucune pochette trouvée : on n'affiche pas celle du titre précédent
                if !shown, self.artworkKey == key {
                    self.thumbnail = nil
                    withAnimation(.easeInOut(duration: 0.8)) { self.art = .empty }
                    self.artColors = Palette.silver
                }
                return
            }
            guard self.artworkKey == key else { return }   // titre déjà changé : rien à calculer
            let (sharp, small) = await Task.detached(priority: .utility) {
                let art = ArtworkProcessing.process(hiData)
                return (art, art.sharp.map { ArtworkProcessing.thumbnail($0) })
            }.value
            guard self.artworkKey == key else { return }
            guard let big = sharp.sharp, big.width >= quickSide else {
                // image illisible : on n'affiche pas celle du titre précédent
                if !shown {
                    self.thumbnail = nil
                    withAnimation(.easeInOut(duration: 0.8)) { self.art = .empty }
                    self.artColors = Palette.silver
                }
                return
            }
            self.hiResURL = hiURL
            if let small { self.thumbnail = NSImage(cgImage: small, size: NSSize(width: small.width, height: small.height)) }
            if !sharp.colors.isEmpty { self.artColors = sharp.colors }
            withAnimation(.easeInOut(duration: 0.8)) { self.art = sharp }
        }
    }

    // MARK: État envoyé à l'économiseur d'écran

    private func sharedStateJSON() -> Data {
        let track = player.track
        var lines: [LyricLine]? = nil
        if case .synced(let l) = lyrics.state { lines = l }
        let state = SharedState(
            running: player.status == .ok && track != nil,
            playing: player.isPlaying,
            title: track?.name ?? "",
            artist: track?.artist ?? "",
            artworkURL: track?.artworkURL?.absoluteString,
            position: player.currentPosition(at: Date()),
            duration: track?.duration ?? 0,
            trackID: track?.id ?? "",
            colors: colors.map { RGB($0) },
            lyrics: lines,
            depth: depthEnabled,
            cover: coverEnabled,
            artworkHiResURL: hiResURL?.absoluteString,
            lang: L10n.lang,
            bpm: beatEnabled ? bpm : 0,
            beatOffset: beatOffset,
            lyricsStyle: lyricsStyle.rawValue,
            mono: colorTheme == .mono,
            emojis: emojisEnabled,
            edgeGlow: edgeGlow,
            emojiBlocked: Array(EmojiWords.blocked).sorted(),
            lyricsShift: sync.shift,
            // une vidéo choisie à la main reste sur le Mac : l'économiseur n'a pas le droit de la lire
            clipURL: clipShown.flatMap { $0.previewURL.isEmpty ? nil : $0.previewURL },
            animated: animatedBackground
        )
        return (try? JSONEncoder().encode(state)) ?? Data("{}".utf8)
    }
}

/// Vérifie les nouvelles versions publiées sur GitHub.
/// Thème de couleur du halo et des accents.
enum ColorTheme: String, CaseIterable {
    case artwork, neon, mono, custom

    var title: String {
        switch self {
        case .artwork: return T("Pochette")
        case .neon: return T("Néon")
        case .mono: return T("Noir et blanc")
        case .custom: return T("Ma couleur")
        }
    }

    func colors(art: [NSColor], custom: NSColor) -> [NSColor] {
        switch self {
        case .artwork:
            return art.isEmpty ? Palette.defaultColors : art
        case .neon:
            return [NSColor(srgbRed: 0.0, green: 0.92, blue: 1.0, alpha: 1),
                    NSColor(srgbRed: 1.0, green: 0.18, blue: 0.86, alpha: 1)]
        case .mono:
            return [NSColor(srgbRed: 0.96, green: 0.96, blue: 0.96, alpha: 1),
                    NSColor(srgbRed: 0.62, green: 0.62, blue: 0.62, alpha: 1)]
        case .custom:
            return [custom, custom.blended(withFraction: 0.4, of: .white) ?? custom]
        }
    }

    static var saved: ColorTheme {
        ColorTheme(rawValue: UserDefaults.standard.string(forKey: "colorTheme") ?? "") ?? .artwork
    }

    static var savedCustom: NSColor {
        let c = UserDefaults.standard.array(forKey: "customColor") as? [Double] ?? [0.2, 0.55, 1.0]
        guard c.count == 3 else { return .systemBlue }
        return NSColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: 1)
    }
}

enum Updater {
    static let repo = "gryzzz/mixtape"
    static var releasesPage: URL { URL(string: "https://github.com/\(repo)/releases/latest")! }

    static var current: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    static func check() async -> String? {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else { return nil }
        var req = URLRequest(url: url)
        req.setValue("Mixtape-Mac", forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String else { return nil }
        let latest = tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
        return isNewer(latest, than: current) ? latest : nil
    }

    static func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0, y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }
}

/// Petit serveur local (127.0.0.1 uniquement) que l'économiseur interroge.
final class StateServer {
    var provider: (() -> Data)?
    private var listener: NWListener?

    func start(port: UInt16) {
        let params = NWParameters.tcp
        params.requiredInterfaceType = .loopback
        params.allowLocalEndpointReuse = true
        guard let nwPort = NWEndpoint.Port(rawValue: port),
              let l = try? NWListener(using: params, on: nwPort) else { return }
        l.newConnectionHandler = { [weak self] conn in self?.handle(conn) }
        l.start(queue: .main)
        listener = l
    }

    private func handle(_ conn: NWConnection) {
        conn.start(queue: .main)
        conn.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] request, _, _, _ in
            // « GET /artwork/… » : pochette gardée en mémoire (app Musique), sinon l'état en JSON
            let line = request.flatMap { String(data: $0.prefix(512), encoding: .utf8) }?
                .components(separatedBy: "\r\n").first ?? ""
            let parts = line.split(separator: " ")
            let path = parts.count > 1 ? String(parts[1]) : "/"
            var body = Data("{}".utf8)
            var type = "application/json"
            if path.hasPrefix("/artwork/") {
                body = LocalArtwork.shared.data(path: path) ?? Data()
                type = "application/octet-stream"
            } else {
                body = self?.provider?() ?? Data("{}".utf8)
            }
            var response = Data("HTTP/1.1 200 OK\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8)
            response.append(body)
            conn.send(content: response, completion: .contentProcessed { _ in conn.cancel() })
        }
    }
}
