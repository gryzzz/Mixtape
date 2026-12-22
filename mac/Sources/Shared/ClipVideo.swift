import SwiftUI
import AppKit
import AVFoundation
import CoreImage

/// Extrait du clip en fond : muet (jamais de son), en boucle, plein écran (recadré au centre),
/// à peine flouté et assombri pour garder les paroles lisibles. Apparaît en fondu dès la première image.
/// Utilisé par le fond d'écran (fichier en cache) et par l'économiseur (adresse de l'extrait).
struct ClipVideo: NSViewRepresentable {
    let url: URL
    var playing: Bool
    var mono: Bool = false

    func makeNSView(context: Context) -> ClipVideoView {
        let v = ClipVideoView()
        v.set(url: url)
        v.set(mono: mono)
        v.set(playing: playing)
        return v
    }

    func updateNSView(_ v: ClipVideoView, context: Context) {
        v.set(url: url)
        v.set(mono: mono)
        v.set(playing: playing)
    }

    static func dismantleNSView(_ v: ClipVideoView, coordinator: ()) {
        v.stop()
    }
}

final class ClipVideoView: NSView {
    private let container = CALayer()
    private let playerLayer = AVPlayerLayer()
    private let dim = CALayer()
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var url: URL?
    private var readyObservation: NSKeyValueObservation?
    private var playing = false
    private var mono: Bool?

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layerUsesCoreImageFilters = true
        let root = CALayer()
        root.masksToBounds = true
        root.backgroundColor = NSColor.clear.cgColor
        layer = root
        playerLayer.videoGravity = .resizeAspectFill
        container.opacity = 0
        container.addSublayer(playerLayer)
        root.addSublayer(container)
        // voile sombre : les paroles restent lisibles sur n'importe quel clip
        dim.backgroundColor = NSColor.black.withAlphaComponent(0.35).cgColor
        dim.opacity = 0
        root.addSublayer(dim)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // un peu plus grand que l'écran : le flou ne laisse pas de bord clair
        container.frame = bounds.insetBy(dx: -30, dy: -30)
        playerLayer.frame = container.bounds
        dim.frame = bounds
        CATransaction.commit()
    }

    func set(url newURL: URL) {
        guard newURL != url else { return }
        stop()
        url = newURL
        let item = AVPlayerItem(url: newURL)
        let q = AVQueuePlayer()
        q.isMuted = true
        q.volume = 0
        // une vidéo d'ambiance ne doit jamais empêcher l'écran de se mettre en veille
        q.preventsDisplaySleepDuringVideoPlayback = false
        q.allowsExternalPlayback = false
        looper = AVPlayerLooper(player: q, templateItem: item)
        player = q
        playerLayer.player = q
        container.opacity = 0
        dim.opacity = 0
        readyObservation = playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] layer, _ in
            guard layer.isReadyForDisplay else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.fadeIn() } }
        }
        if playing { q.play() }
    }

    func set(playing value: Bool) {
        playing = value
        if value { player?.play() } else { player?.pause() }
    }

    func set(mono value: Bool) {
        guard value != mono else { return }
        mono = value
        var filters: [CIFilter] = []
        if let blur = CIFilter(name: "CIGaussianBlur") {
            blur.setValue(2, forKey: kCIInputRadiusKey)
            filters.append(blur)
        }
        if value, let gray = CIFilter(name: "CIColorControls") {
            gray.setValue(0, forKey: kCIInputSaturationKey)
            filters.append(gray)
        }
        container.filters = filters
    }

    private func fadeIn() {
        guard container.opacity == 0 else { return }
        for l in [container, dim] {
            let a = CABasicAnimation(keyPath: "opacity")
            a.fromValue = 0
            a.toValue = 1
            a.duration = 1.0
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            l.add(a, forKey: "fade")
            l.opacity = 1
        }
    }

    func stop() {
        readyObservation?.invalidate()
        readyObservation = nil
        player?.pause()
        looper?.disableLooping()
        looper = nil
        player?.removeAllItems()
        playerLayer.player = nil
        player = nil
        url = nil
    }
}

/// Mention demandée par Apple pour les extraits : petite, peu visible.
struct ClipCredit: View {
    let visible: Bool
    var scale: CGFloat = 1

    var body: some View {
        Text(verbatim: T("Extrait du clip") + " · Apple Music")
            .font(.system(size: 11 * scale, weight: .medium))
            .foregroundStyle(.white.opacity(0.38))
            .shadow(color: .black.opacity(0.5), radius: 2)
            .opacity(visible ? 1 : 0)
            .animation(.easeInOut(duration: 0.8), value: visible)
    }
}
