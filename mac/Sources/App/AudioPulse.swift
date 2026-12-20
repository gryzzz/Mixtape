import Foundation
import AppKit
import ScreenCaptureKit
import CoreMedia

/// Écoute le son de Spotify (ScreenCaptureKit) et en tire un niveau entre 0 et 1
/// pour faire battre le halo au rythme de la musique.
/// Demande l'autorisation « Enregistrement de l'écran » (seul le son est utilisé).
final class AudioPulse: NSObject, SCStreamOutput, SCStreamDelegate {
    var onLevel: ((CGFloat) -> Void)?
    var onStateChange: ((String?) -> Void)?   // nil = ça marche, sinon message d'erreur

    private var stream: SCStream?
    private let queue = DispatchQueue(label: "mixtape.audio", qos: .userInitiated)
    private var envelope: Float = 0
    private var peak: Float = 0.05
    private var lastEmit: CFTimeInterval = 0
    private var starting = false

    var isRunning: Bool { stream != nil }

    func start() {
        guard stream == nil, !starting else { return }
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess()
            onStateChange?("Autorise Mixtape Mac dans Réglages Système › Confidentialité et sécurité › Enregistrement de l'écran, puis relance l'app.")
            return
        }
        starting = true
        Task { [weak self] in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                guard let self else { return }
                guard let display = content.displays.first else {
                    self.finishStart(nil, error: "Aucun écran trouvé.")
                    return
                }
                let spotify = content.applications.filter { $0.bundleIdentifier == "com.spotify.client" }
                let filter = spotify.isEmpty
                    ? SCContentFilter(display: display, excludingWindows: [])
                    : SCContentFilter(display: display, including: spotify, exceptingWindows: [])

                let config = SCStreamConfiguration()
                config.capturesAudio = true
                config.excludesCurrentProcessAudio = true
                config.sampleRate = 24_000
                config.channelCount = 1
                // On ne veut pas l'image : la plus petite possible, très rarement
                config.width = 2
                config.height = 2
                config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
                config.queueDepth = 3

                let newStream = SCStream(filter: filter, configuration: config, delegate: self)
                try newStream.addStreamOutput(self, type: .audio, sampleHandlerQueue: self.queue)
                try await newStream.startCapture()
                self.finishStart(newStream, error: nil)
            } catch {
                self?.finishStart(nil, error: "Le son n'a pas pu être capté : \(error.localizedDescription)")
            }
        }
    }

    private func finishStart(_ newStream: SCStream?, error: String?) {
        DispatchQueue.main.async {
            self.starting = false
            self.stream = newStream
            self.onStateChange?(error)
        }
    }

    func stop() {
        let old = stream
        stream = nil
        Task { try? await old?.stopCapture() }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async {
            self.stream = nil
            self.onStateChange?("La capture du son s'est arrêtée.")
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard type == .audio, sampleBuffer.isValid else { return }

        var blockBuffer: CMBlockBuffer?
        var bufferList = AudioBufferList()
        let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer,
            bufferListSizeNeededOut: nil,
            bufferListOut: &bufferList,
            bufferListSize: MemoryLayout<AudioBufferList>.size,
            blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil,
            flags: 0,
            blockBufferOut: &blockBuffer)
        guard status == noErr, let raw = bufferList.mBuffers.mData else { return }

        let count = Int(bufferList.mBuffers.mDataByteSize) / MemoryLayout<Float>.size
        guard count > 0 else { return }
        let samples = raw.assumingMemoryBound(to: Float.self)
        var sum: Float = 0
        for i in 0..<count {
            let s = samples[i]
            sum += s * s
        }
        let rms = (sum / Float(count)).squareRoot()

        // Enveloppe rapide en montée, lente en descente + gain automatique
        envelope = max(rms, envelope * 0.82)
        peak = max(envelope, peak * 0.996, 0.02)
        let normalized = min(1, envelope / peak)
        let level = CGFloat(normalized * normalized)

        let now = CACurrentMediaTime()
        guard now - lastEmit > 1.0 / 30.0 else { return }
        lastEmit = now
        DispatchQueue.main.async { self.onLevel?(level) }
    }
}
