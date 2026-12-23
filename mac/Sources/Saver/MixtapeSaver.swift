import ScreenSaver
import SwiftUI
import AppKit
import Network
import Observation

/// L'économiseur d'écran « Mixtape ». Il demande l'état à l'app Mixtape Mac
/// (serveur local 127.0.0.1:8899) et affiche pochette, halo, horloge et paroles.
@objc(MixtapeSaverView)
final class MixtapeSaverView: ScreenSaverView {
    private let model = SaverModel()
    private var host: NSView?

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 1.0
        let hosting = NSHostingView(rootView: SaverRootView(model: model))
        hosting.frame = bounds
        hosting.autoresizingMask = [.width, .height]
        addSubview(hosting)
        host = hosting

        // macOS ne ferme pas toujours les économiseurs tiers : on s'arrête nous-mêmes
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(willStop),
            name: Notification.Name("com.apple.screensaver.willstop"), object: nil)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func startAnimation() {
        super.startAnimation()
        model.start()
    }

    override func stopAnimation() {
        super.stopAnimation()
        model.stop()
    }

    override func animateOneFrame() {}

    override var hasConfigureSheet: Bool { false }

    @objc private func willStop() {
        model.stop()
        if !isPreview {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { exit(0) }
        }
    }
}

@MainActor
@Observable
final class SaverModel {
    var state: SharedState?
    var connected = true
    var art: ProcessedArtwork = .empty
    var emojisEnabled = true
    var edgeGlow = false
    var animated = true
    @ObservationIgnored private var rawArt: ProcessedArtwork = .empty
    @ObservationIgnored private var mono = false
    var colors: [NSColor] = Palette.defaultColors
    var depthEnabled = true
    var coverEnabled = true
    var lyricsStyle: LyricsStyle = .giant
    /// Décalage des paroles envoyé par l'app (lu à chaque image, sans redessin)
    @ObservationIgnored var lyricsShift: Double = 0
    /// Extrait du clip envoyé par l'app (lu en streaming, muet)
    var clipURL: URL?
    var introTitle: String?
    var introArtist = ""
    @ObservationIgnored private var introTask: Task<Void, Never>?

    var depthActive: Bool { depthEnabled && art.depth != nil && art.sharp != nil && clipURL == nil }
    var coverActive: Bool { coverEnabled && !depthActive && art.sharp != nil && clipURL == nil }

    let glowDriver = GlowDriver()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var beatTimer: Timer?
    @ObservationIgnored private var beatHits: [Beat.Hit] = []
    @ObservationIgnored private var beatKey: Int?
    @ObservationIgnored private var beating = false
    @ObservationIgnored private var basePosition: Double = 0
    @ObservationIgnored private var baseDate = Date()
    @ObservationIgnored private var playing = false
    @ObservationIgnored private var duration: Double = 0
    @ObservationIgnored private var artworkKey = ""
    @ObservationIgnored private var fetching = false
    @ObservationIgnored private var failures = 0

    func start() {
        guard timer == nil else { return }
        fetch()
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.fetch() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t

        let b = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.beatTick() }
        }
        RunLoop.main.add(b, forMode: .common)
        beatTimer = b
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        beatTimer?.invalidate()
        beatTimer = nil
    }

    private func beatTick() {
        if playing && !beatHits.isEmpty {
            beating = true
            glowDriver.apply(level: CGFloat(Beat.level(position: position(at: Date()) + lyricsShift + LyricsClock.lead, hits: beatHits)))
        } else if beating {
            beating = false
            glowDriver.reset()
        }
    }

    func position(at date: Date) -> Double {
        guard playing else { return basePosition }
        let p = basePosition + date.timeIntervalSince(baseDate)
        return duration > 0 ? min(p, duration) : p
    }

    @ObservationIgnored private var fetchStarted = Date()

    private func fetch() {
        guard !fetching else { return }
        fetching = true
        fetchStarted = Date()
        LocalClient.get(port: 8899, path: "/state") { [weak self] data in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.received(data) }
            }
        }
    }

    private func received(_ data: Data?) {
        fetching = false
        guard let data, let s = try? JSONDecoder().decode(SharedState.self, from: data) else {
            failures += 1
            if failures >= 3, connected { connected = false }
            return
        }
        failures = 0
        if !connected { connected = true }
        if let lang = s.lang, lang != L10n.lang {
            L10n.force(lang)
            state = nil   // force le redessin dans la bonne langue
        }

        // La position a été mesurée vers le milieu de la requête. On ne corrige que si l'écart
        // se voit, pour éviter que les mots « reculent » à chaque mise à jour.
        let measuredAt = fetchStarted.addingTimeInterval(Date().timeIntervalSince(fetchStarted) / 2)
        let predicted = position(at: measuredAt)
        if s.playing != playing || abs(predicted - s.position) > 0.25 {
            basePosition = s.position
            baseDate = measuredAt
        }
        playing = s.playing
        duration = s.duration
        let beatLines = s.beat == true ? s.lyrics ?? [] : []
        let newBeatKey = LyricsClock.key(beatLines)
        if newBeatKey != beatKey {
            beatKey = newBeatKey
            beatHits = Beat.hits(beatLines)
        }
        lyricsShift = s.lyricsShift ?? 0

        // On ne met à jour l'affichage que si quelque chose de visible change
        let old = state
        if let old, old.trackID != s.trackID, s.running, !s.title.isEmpty {
            showIntro(s.title, s.artist)
        }
        if old?.trackID != s.trackID || old?.playing != s.playing || old?.running != s.running
            || old?.lyrics?.count != s.lyrics?.count || old?.title != s.title {
            state = s
        }
        if let st = s.lyricsStyle.flatMap(LyricsStyle.init(rawValue:)), st != lyricsStyle { lyricsStyle = st }

        if let d = s.depth, d != depthEnabled { depthEnabled = d }
        if let c = s.cover, c != coverEnabled { coverEnabled = c }
        if let e = s.emojis, e != emojisEnabled { emojisEnabled = e }
        if let g = s.edgeGlow, g != edgeGlow { edgeGlow = g }
        if (s.animated ?? true) != animated { animated = s.animated ?? true }
        let clip = s.clipURL.flatMap(URL.init(string:))
        if clip != clipURL { withAnimation(.easeInOut(duration: 0.8)) { clipURL = clip } }
        if let b = s.emojiBlocked { EmojiWords.setBlocked(b) }
        let wantMono = s.mono ?? false
        if wantMono != mono {
            mono = wantMono
            applyArt(rawArt)
        }

        let newColors = s.colors.map(\.nsColor)
        if !newColors.isEmpty, newColors != colors { colors = newColors }
        let artURL = s.artworkHiResURL ?? s.artworkURL
        if artURL == nil, s.running, !artworkKey.isEmpty {
            // Titre sans pochette : on retire celle du titre précédent
            artworkKey = ""
            rawArt = .empty
            art = .empty
        }
        loadArtwork(artURL)
    }

    private func showIntro(_ title: String, _ artist: String) {
        introTask?.cancel()
        introArtist = artist
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { introTitle = title }
        introTask = Task {
            try? await Task.sleep(for: .seconds(3))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: 0.6)) { introTitle = nil }
        }
    }

    private func loadArtwork(_ urlString: String?) {
        guard let urlString, urlString != artworkKey, let url = URL(string: urlString) else { return }
        artworkKey = urlString
        Task {
            guard let data = await Self.download(url) else {
                // réseau coupé un instant : sans nouvel essai, la pochette du titre précédent resterait
                try? await Task.sleep(for: .seconds(5))
                if self.artworkKey == urlString { self.artworkKey = "retry" }
                return
            }
            let processed = await Task.detached(priority: .utility) {
                ArtworkProcessing.process(data)
            }.value
            guard self.artworkKey == urlString else { return }
            self.rawArt = processed
            self.applyArt(processed)
        }
    }

    /// Pochette servie par l'app elle-même (app Musique) : même petit client local que l'état.
    private static func download(_ url: URL) async -> Data? {
        if url.host == "127.0.0.1", let port = url.port {
            return await withCheckedContinuation { cont in
                LocalClient.get(port: UInt16(port), path: url.path) { data in
                    cont.resume(returning: (data?.isEmpty ?? true) ? nil : data)
                }
            }
        }
        return try? await URLSession.shared.data(from: url).0
    }

    /// Affiche la pochette, en niveaux de gris si le thème noir et blanc est choisi.
    private func applyArt(_ source: ProcessedArtwork) {
        guard mono else { art = source; return }
        let key = artworkKey
        Task {
            let gray = await Task.detached(priority: .utility) { source.grayscale() }.value
            // une pochette plus récente a pu arriver entre-temps : on ne la remplace pas par l'ancienne
            if self.mono, self.artworkKey == key { self.art = gray }
        }
    }
}

/// Requête HTTP minimale vers 127.0.0.1 (sans URLSession).
final class LocalClient {
    private let conn: NWConnection
    private let queue = DispatchQueue(label: "mixtape.saver.client")
    private var buffer = Data()
    private var finished = false
    private var completion: ((Data?) -> Void)?
    private var keepAlive: LocalClient?

    static func get(port: UInt16, path: String, completion: @escaping (Data?) -> Void) {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { completion(nil); return }
        LocalClient(port: nwPort).run(path: path, completion: completion)
    }

    private init(port: NWEndpoint.Port) {
        conn = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
    }

    private func run(path: String, completion: @escaping (Data?) -> Void) {
        self.completion = completion
        keepAlive = self
        conn.stateUpdateHandler = { [self] state in
            switch state {
            case .ready:
                let request = "GET \(path) HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n"
                conn.send(content: Data(request.utf8), completion: .contentProcessed { _ in })
                receiveMore()
            case .failed, .waiting:
                finish(nil)
            default:
                break
            }
        }
        conn.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 2) { [self] in finish(nil) }
    }

    private func receiveMore() {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 262_144) { [self] data, _, isComplete, error in
            if let data { buffer.append(data) }
            if isComplete || error != nil {
                if let range = buffer.range(of: Data("\r\n\r\n".utf8)) {
                    finish(buffer.subdata(in: range.upperBound..<buffer.endIndex))
                } else {
                    finish(nil)
                }
            } else {
                receiveMore()
            }
        }
    }

    private func finish(_ data: Data?) {
        guard !finished else { return }
        finished = true
        conn.cancel()
        let done = completion
        completion = nil
        keepAlive = nil
        done?(data)
    }
}

struct SaverRootView: View {
    let model: SaverModel

    var body: some View {
        GeometryReader { geo in
            // Tout est proportionnel : marche aussi dans le petit aperçu des Réglages
            let s = max(0.2, min(geo.size.width / 1512, geo.size.height / 945))

            let depth = model.depthActive
            let cover = model.coverActive

            ZStack {
                AmbientBackground(image: model.art.blurred, colors: model.colors,
                                  animated: model.animated, paused: model.clipURL != nil)
                // clip en fond : prioritaire sur l'artiste derrière l'horloge et la pochette 3D
                if let clip = model.clipURL {
                    ClipVideo(url: clip, playing: model.state?.playing ?? false)
                        .transition(.opacity)
                }
                if model.edgeGlow {
                    EdgeGlow(colors: model.colors, thickness: 120 * s, driver: model.glowDriver)
                }

                if depth, let sharp = model.art.sharp, let analysis = model.art.depth {
                    // La pochette en scène : l'artiste sort du cadre, l'horloge derrière sa tête
                    DepthStage(sharp: sharp, blurred: model.art.blurred, depth: analysis,
                               accent: Color(nsColor: model.colors[0]))
                } else {
                    ClockView(size: 170 * s)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 60 * s)
                }

                FloatingCover(image: cover ? model.art.sharp : nil, driver: model.glowDriver)
                    .frame(width: 430 * s, height: 430 * s)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .padding(.trailing, 140 * s)
                    .padding(.top, 120 * s)

                if let intro = model.introTitle {
                    TrackIntro(title: intro, artist: model.introArtist, scale: s,
                               accent: Color(nsColor: model.colors[0]))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.horizontal, 140 * s)
                        .padding(.top, 240 * s)
                        .padding(.bottom, 150 * s)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                        .zIndex(5)
                }

                center(scale: s)
                    .opacity(model.introTitle == nil ? 1 : 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.leading, 140 * s)
                    .padding(.trailing, (depth ? 780 : (cover ? 630 : 140)) * s)
                    .padding(.top, (depth ? 140 : 260) * s)
                    .padding(.bottom, 150 * s)

                if let state = model.state, state.running {
                    HStack(spacing: 10 * s) {
                        Image(systemName: state.playing ? "waveform" : "pause.fill")
                            .font(.system(size: 18 * s, weight: .bold))
                            .foregroundStyle(Color(nsColor: model.colors[0]))
                        VStack(alignment: .leading, spacing: 2 * s) {
                            Text(verbatim: state.title)
                                .font(.system(size: 20 * s, weight: .bold))
                            Text(verbatim: state.artist)
                                .font(.system(size: 15 * s, weight: .medium))
                                .opacity(0.7)
                        }
                        .lineLimit(1)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22 * s)
                    .padding(.vertical, 14 * s)
                    .background(Capsule().fill(Color.black.opacity(0.45)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 70 * s)
                }

                ClipCredit(visible: model.clipURL != nil, scale: max(0.6, s))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 14 * s)
                    .padding(.trailing, 18 * s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private func center(scale s: CGFloat) -> some View {
        if let state = model.state, state.running {
            if let lines = state.lyrics, !lines.isEmpty {
                StyledLyrics(lines: lines, position: { model.position(at: $0) + model.lyricsShift },
                             style: model.lyricsStyle == .minimal ? .karaoke : model.lyricsStyle,
                             scale: s, accent: Color(nsColor: model.colors[0]),
                             emojis: model.emojisEnabled)
            } else {
                NowPlayingTitle(title: state.title, artist: state.artist, fontSize: 80 * s)
            }
        } else if !model.connected {
            Text(T("Ouvre Mixtape Mac pour afficher ta musique ici"))
                .font(.system(size: 22 * s, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
        } else if model.state != nil {
            Text(T("Rien en lecture"))
                .font(.system(size: 22 * s, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
        }
    }
}
