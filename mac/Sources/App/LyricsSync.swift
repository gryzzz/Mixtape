import Foundation
import CoreAudio
import Observation

/// Sortie audio du Mac (enceintes, casque, AirPods, AirPlay…) et son retard.
enum AudioOutput {
    struct Info: Equatable {
        var name: String
        /// Retard du son en secondes (ce qu'on entend arrive après la position de Spotify)
        var latency: Double
        var wireless: Bool
    }

    /// Retard minimum d'un casque Bluetooth quand macOS en annonce moins (souvent sous-estimé)
    static let bluetoothDefault = 0.2

    static func current() -> Info? {
        var device = AudioDeviceID(0)
        guard read(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice,
                   kAudioObjectPropertyScopeGlobal, &device), device != 0 else { return nil }

        var transport: UInt32 = 0
        _ = read(device, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, &transport)
        var rate: Float64 = 0
        _ = read(device, kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal, &rate)

        // Retard annoncé par CoreAudio : appareil + marge de sécurité + tampon + flux de sortie
        var frames: UInt32 = 0
        var value: UInt32 = 0
        if read(device, kAudioDevicePropertyLatency, kAudioDevicePropertyScopeOutput, &value) { frames += value }
        if read(device, kAudioDevicePropertySafetyOffset, kAudioDevicePropertyScopeOutput, &value) { frames += value }
        if read(device, kAudioDevicePropertyBufferFrameSize, kAudioObjectPropertyScopeGlobal, &value) { frames += value }
        if let stream = firstOutputStream(device),
           read(stream, kAudioStreamPropertyLatency, kAudioObjectPropertyScopeGlobal, &value) { frames += value }
        var latency = rate > 0 ? Double(frames) / rate : 0

        let bluetooth = transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
        let airplay = transport == kAudioDeviceTransportTypeAirPlay
        if bluetooth { latency = max(latency, bluetoothDefault) }
        latency = min(max(0, latency), 2.5)

        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        let label = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &name) == noErr
            ? (name?.takeRetainedValue() as String? ?? "") : ""
        return Info(name: label, latency: latency, wireless: bluetooth || airplay)
    }

    private static func firstOutputStream(_ device: AudioDeviceID) -> AudioStreamID? {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams,
                                              mScope: kAudioDevicePropertyScopeOutput,
                                              mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &addr, 0, nil, &size) == noErr,
              size >= UInt32(MemoryLayout<AudioStreamID>.size) else { return nil }
        var streams = [AudioStreamID](repeating: 0, count: Int(size) / MemoryLayout<AudioStreamID>.size)
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &streams) == noErr else { return nil }
        return streams.first
    }

    private static func read<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                                _ scope: AudioObjectPropertyScope, _ value: inout T) -> Bool {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: scope,
                                              mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<T>.size)
        return withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(object, &addr, 0, nil, &size, UnsafeMutableRawPointer($0))
        } == noErr
    }
}

/// Réglage fin de la synchronisation des paroles :
/// décalage général (réglages), décalage mémorisé par titre (raccourcis clavier) et retard de la sortie audio.
@MainActor
@Observable
final class LyricsSync {
    static let range = -1.5...1.5

    /// Décalage général. Positif = les paroles arrivent plus tôt.
    private(set) var offset: Double = UserDefaults.standard.double(forKey: "lyricsOffset")
    /// Compenser le retard de la sortie audio (Bluetooth, AirPlay…)
    private(set) var autoLatency: Bool = UserDefaults.standard.object(forKey: "lyricsAutoLatency") as? Bool ?? true
    private(set) var output: AudioOutput.Info?
    /// Décalage propre au titre en cours
    private(set) var trackOffset: Double = 0
    @ObservationIgnored private var trackID = ""
    @ObservationIgnored private var perTrack: [String: Double] =
        UserDefaults.standard.dictionary(forKey: "lyricsTrackOffsets") as? [String: Double] ?? [:]
    @ObservationIgnored private var listening = false

    var latency: Double { autoLatency ? (output?.latency ?? 0) : 0 }

    /// À ajouter à la position de Spotify pour allumer les mots au bon moment.
    var shift: Double { offset + trackOffset - latency }

    func start() {
        refreshOutput()
        guard !listening else { return }
        listening = true
        // La sortie audio change (AirPods connectés…) : on relit son retard
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &addr, .main) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.refreshOutput()
                // certains casques annoncent leur retard un peu après la connexion
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.refreshOutput() }
            }
        }
    }

    func refreshOutput() {
        let info = AudioOutput.current()
        if info != output { output = info }
    }

    func setTrack(_ id: String) {
        trackID = id
        trackOffset = perTrack[id] ?? 0
        refreshOutput()
    }

    func setOffset(_ value: Double) {
        offset = Self.clamp(value)
        UserDefaults.standard.set(offset, forKey: "lyricsOffset")
    }

    func setAutoLatency(_ on: Bool) {
        autoLatency = on
        UserDefaults.standard.set(on, forKey: "lyricsAutoLatency")
    }

    /// Raccourci clavier : avance (+) ou recule (−) les paroles du titre en cours. Mémorisé.
    func nudge(_ delta: Double) {
        guard !trackID.isEmpty else { return }
        setTrackOffset(trackOffset + delta)
    }

    func resetTrack() { setTrackOffset(0) }

    private func setTrackOffset(_ value: Double) {
        trackOffset = Self.clamp(value)
        if abs(trackOffset) < 0.05 {
            trackOffset = 0
            perTrack.removeValue(forKey: trackID)
        } else {
            perTrack[trackID] = trackOffset
            // on garde seulement les derniers réglages (quelques centaines de titres)
            if perTrack.count > 400, let any = perTrack.keys.first(where: { $0 != trackID }) {
                perTrack.removeValue(forKey: any)
            }
        }
        UserDefaults.standard.set(perTrack, forKey: "lyricsTrackOffsets")
    }

    private static func clamp(_ v: Double) -> Double {
        (min(range.upperBound, max(range.lowerBound, v)) * 10).rounded() / 10
    }

    /// « +0,3 s », « −0,2 s », « 0 s » (virgule ou point selon la langue)
    static func format(_ v: Double) -> String {
        let r = (v * 100).rounded() / 100
        if abs(r) < 0.005 { return "0 s" }
        let f = NumberFormatter()
        f.locale = L10n.locale
        f.minimumFractionDigits = 1
        f.maximumFractionDigits = 2
        let n = f.string(from: NSNumber(value: abs(r))) ?? String(abs(r))
        return (r > 0 ? "+" : "−") + n + " s"
    }
}

extension AppModel {
    /// Position à utiliser pour les paroles : Spotify + décalages.
    /// Les mots de la ligne en cours (et de la précédente) qui ont un emoji : pour en retirer un au clic droit.
    var currentEmojiWords: [(word: String, emoji: String)] {
        _ = emojiBlockVersion
        guard case .synced(let lines) = lyrics.state, !lines.isEmpty else { return [] }
        let pos = lyricsPosition(at: Date())
        let index = lines.lastIndex(where: { $0.time <= pos }) ?? -1
        var out: [(word: String, emoji: String)] = []
        for i in [index - 1, index] where i >= 0 && i < lines.count {
            let text = lines[i].text
            for pick in EmojiWords.picks(text) {
                guard let word = EmojiWords.word(at: pick.index, in: text), !word.isEmpty,
                      !out.contains(where: { $0.word.lowercased() == word.lowercased() }) else { continue }
                out.append((word: word, emoji: pick.emoji))
            }
        }
        return out
    }

    func lyricsPosition(at date: Date) -> Double {
        player.currentPosition(at: date) + sync.shift
    }

    /// Raccourcis ⌃⌥⌘ ← / → : recule ou avance les paroles du titre en cours de 0,1 s.
    func nudgeLyrics(_ delta: Double) {
        guard lyrics.state.isSynced else { return }
        sync.nudge(delta)
        showToast(T("Paroles de ce titre") + " : " + LyricsSync.format(sync.trackOffset))
    }
}
