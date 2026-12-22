import SwiftUI
import AppKit
import Observation

// « Ta rétro » : ta semaine, ton mois, ton année en musique.
// Tout est compté et gardé sur ce Mac (un petit fichier par mois). Rien n'est envoyé.
// Même logique que Core/Listening.cs côté Windows : garder les deux identiques.

// MARK: - Compter une écoute (logique pure, testée)

/// Une ligne du journal : un titre, pendant une heure d'une journée.
struct ListenRow: Codable, Equatable {
    var d: String      // jour : 2026-12-22
    var h: Int         // heure : 0…23
    var a: String      // artiste principal
    var t: String      // titre
    var b: String      // album (pour retrouver la pochette)
    var s: Double      // secondes écoutées
    var n: Int         // écoutes comptées
}

/// Décide quand un titre compte comme « écouté » : 30 secondes, ou la moitié s'il est plus court qu'une minute.
struct ListenMeter {
    private var key = ""
    private var heard = 0.0
    private var counted = false
    private var last = 0.0

    /// Ajoute `seconds` de lecture. Vrai une seule fois par écoute (le même titre en boucle recompte).
    mutating func add(_ key: String, position: Double, duration: Double, seconds: Double) -> Bool {
        let restarted = counted && position < 10 && last > position + 15
        if key != self.key || restarted {
            self.key = key
            heard = 0
            counted = false
        }
        last = position
        heard += seconds
        guard !counted, heard >= (duration > 0 ? min(30, duration / 2) : 30) else { return false }
        counted = true
        return true
    }
}

enum ListenRules {
    /// Pubs, podcasts, démo : jamais dans la rétro.
    static func isSong(id: String, title: String, artist: String) -> Bool {
        if id == DemoSong.id || id.hasPrefix("spotify:ad") || id.hasPrefix("spotify:episode") { return false }
        let t = title.trimmingCharacters(in: .whitespaces).lowercased()
        let a = artist.trimmingCharacters(in: .whitespaces).lowercased()
        if t.isEmpty || a.isEmpty || a == "spotify" { return false }
        return !["advertisement", "publicité", "advertentie", "spotify"].contains(t)
    }

    /// L'artiste principal, sans les invités : « Beyoncé feat. Jay-Z, X » → « Beyoncé ». Les duos en « & » restent entiers.
    static func mainArtist(_ artist: String) -> String {
        let first = artist.components(separatedBy: ",").first ?? artist
        let alone = first.replacingOccurrences(of: #"\s+[\(\[]?(feat\.?|ft\.?|featuring)\s.*$"#, with: "",
                                               options: [.regularExpression, .caseInsensitive])
        return alone.trimmingCharacters(in: .whitespaces)
    }

    /// Ajoute du temps au journal : même titre, même heure = même ligne.
    static func add(_ rows: inout [ListenRow], day: String, hour: Int, artist: String, title: String, album: String,
                    seconds: Double, plays: Int) {
        // les lignes sont dans l'ordre : on remonte seulement l'heure en cours
        var i = rows.count - 1
        while i >= 0, rows[i].d == day, rows[i].h == hour {
            if rows[i].t == title, rows[i].a == artist {
                rows[i].s += seconds
                rows[i].n += plays
                return
            }
            i -= 1
        }
        rows.append(ListenRow(d: day, h: hour, a: artist, t: title, b: album, s: seconds, n: plays))
    }
}

// MARK: - Le bilan (logique pure, testée)

enum RetroPeriod: Int, CaseIterable, Identifiable {
    case week = 7, month = 30, year = 365

    var id: Int { rawValue }

    /// Bouton de la fenêtre
    var label: String {
        switch self {
        case .week: return T("7 jours")
        case .month: return T("30 jours")
        case .year: return T("12 mois")
        }
    }

    /// Titre de la carte
    var title: String {
        switch self {
        case .week: return T("Ma semaine")
        case .month: return T("Mon mois")
        case .year: return T("Mon année")
        }
    }
}

struct Retro: Equatable {
    struct Artist: Equatable { var name: String; var minutes: Int }
    struct Song: Equatable { var title: String; var artist: String; var album: String; var plays: Int }

    var minutes = 0
    var songCount = 0
    var artistCount = 0
    var artists: [Artist] = []
    var songs: [Song] = []
    /// Minutes écoutées pour chaque heure de la journée (24 valeurs)
    var hours = [Double](repeating: 0, count: 24)

    var isEmpty: Bool { minutes < 1 || songs.isEmpty }

    /// Moment préféré : 0 matin (5 h–12 h), 1 après-midi (12 h–18 h), 2 soir (18 h–23 h), 3 nuit (23 h–5 h)
    var moment: Int {
        var sums = [0.0, 0.0, 0.0, 0.0]
        for h in 0..<24 { sums[Self.slot(h)] += hours[h] }
        var best = 0
        for i in 1..<4 where sums[i] > sums[best] { best = i }
        return best
    }

    static func slot(_ hour: Int) -> Int {
        switch hour {
        case 5..<12: return 0
        case 12..<18: return 1
        case 18..<23: return 2
        default: return 3
        }
    }

    /// « Beyoncé » et « BEYONCE » sont la même artiste.
    static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).trimmingCharacters(in: .whitespaces)
    }

    /// `from` : premier jour compté (compris), au format 2026-12-22.
    static func make(_ rows: [ListenRow], from: String) -> Retro {
        var out = Retro()
        var seconds = 0.0
        var byArtist: [String: (name: String, seconds: Double)] = [:]
        var bySong: [String: (row: ListenRow, plays: Int, seconds: Double)] = [:]
        for r in rows where r.d >= from {
            seconds += r.s
            if (0..<24).contains(r.h) { out.hours[r.h] += r.s / 60 }
            let a = fold(r.a), t = a + "\n" + fold(r.t)
            // le nom le plus récent est affiché
            byArtist[a] = (r.a, (byArtist[a]?.seconds ?? 0) + r.s)
            bySong[t] = (r, (bySong[t]?.plays ?? 0) + r.n, (bySong[t]?.seconds ?? 0) + r.s)
        }
        out.minutes = Int(seconds / 60)
        // un titre sauté tout de suite ne compte pas comme découvert
        let heard = bySong.values.filter { $0.plays > 0 }
        out.songCount = heard.count
        out.artistCount = Set(heard.map { fold($0.row.a) }).count
        out.artists = byArtist.values
            .sorted { $0.seconds != $1.seconds ? $0.seconds > $1.seconds : $0.name < $1.name }
            .prefix(5).map { Artist(name: $0.name, minutes: Int($0.seconds / 60)) }
        out.songs = heard
            .sorted {
                if $0.plays != $1.plays { return $0.plays > $1.plays }
                return $0.seconds != $1.seconds ? $0.seconds > $1.seconds : $0.row.t < $1.row.t
            }
            .prefix(5).map { Song(title: $0.row.t, artist: $0.row.a, album: $0.row.b, plays: $0.plays) }
        return out
    }
}

// MARK: - Le journal, sur ce Mac

@MainActor
@Observable
final class ListeningLog {
    private(set) var enabled = UserDefaults.standard.object(forKey: "retroEnabled") as? Bool ?? true
    @ObservationIgnored private var rows: [ListenRow] = []   // le mois en cours
    @ObservationIgnored private var month = ""
    @ObservationIgnored private var dirty = false
    @ObservationIgnored private var stopped = false
    @ObservationIgnored private var meter = ListenMeter()
    @ObservationIgnored private var lastTick: Date?
    @ObservationIgnored private var lastSave = Date()

    init() {
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.save() }
        }
    }

    nonisolated static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Mixtape/Ecoutes", isDirectory: true)
    }

    nonisolated static func day(_ date: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func setEnabled(_ on: Bool) {
        enabled = on
        UserDefaults.standard.set(on, forKey: "retroEnabled")
        if !on { save() }
    }

    /// Appelé chaque seconde. `known` : on est sûr que c'est une chanson (pas une vidéo quelconque du navigateur).
    /// Renvoie vrai pour la toute première écoute notée.
    func tick(_ track: TrackInfo?, playing: Bool, position: Double, known: Bool) -> Bool {
        let now = Date()
        let step = lastTick.map { now.timeIntervalSince($0) } ?? 0
        lastTick = now
        if dirty, now.timeIntervalSince(lastSave) > 60 { save() }
        // plus de 5 s sans passer ici : le Mac dormait, ce temps ne compte pas
        guard !stopped, enabled, playing, known, let track, step > 0, step < 5,
              ListenRules.isSong(id: track.id, title: track.name, artist: track.artist) else { return false }
        let artist = ListenRules.mainArtist(track.artist)
        let play = meter.add(track.id + "\n" + track.name, position: position, duration: track.duration, seconds: step)
        let today = Self.day(now)
        openMonth(String(today.prefix(7)))
        ListenRules.add(&rows, day: today, hour: Calendar.current.component(.hour, from: now), artist: artist,
                        title: track.name, album: track.album, seconds: step, plays: play ? 1 : 0)
        dirty = true
        guard play, !UserDefaults.standard.bool(forKey: "retroTold") else { return false }
        UserDefaults.standard.set(true, forKey: "retroTold")
        return true
    }

    private func openMonth(_ wanted: String) {
        guard month != wanted else { return }
        save()
        month = wanted
        rows = Self.read(Self.file(wanted)) ?? []
    }

    nonisolated private static func file(_ month: String) -> URL { folder.appendingPathComponent(month + ".json") }

    /// nil : fichier absent. Un fichier abîmé est mis de côté, jamais écrasé.
    nonisolated private static func read(_ url: URL) -> [ListenRow]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let rows = try? JSONDecoder().decode([ListenRow].self, from: data) { return rows }
        let aside = url.deletingPathExtension().appendingPathExtension("abime")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return nil
    }

    func save() {
        lastSave = Date()
        guard dirty, !month.isEmpty, let data = try? JSONEncoder().encode(rows) else { return }
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        if (try? data.write(to: Self.file(month), options: .atomic)) != nil { dirty = false }
    }

    /// Le bilan des derniers jours, aujourd'hui compris.
    func retro(_ period: RetroPeriod) async -> Retro {
        save()
        let start = Calendar.current.date(byAdding: .day, value: 1 - period.rawValue, to: Date()) ?? Date()
        let from = Self.day(start)
        return await Task.detached(priority: .userInitiated) {
            let files = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
            let wanted = files.filter { $0.pathExtension == "json" && $0.deletingPathExtension().lastPathComponent >= String(from.prefix(7)) }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            return Retro.make(wanted.flatMap { Self.read($0) ?? [] }, from: from)
        }.value
    }

    /// Désinstallation : plus rien n'est noté ni réécrit en quittant.
    func stop() {
        forget()
        stopped = true
    }

    private func forget() {
        rows = []
        month = ""
        dirty = false
        meter = ListenMeter()
    }

    /// Efface tout l'historique (seulement les fichiers de Mixtape).
    func erase() {
        forget()
        try? FileManager.default.removeItem(at: Self.folder)
    }
}

extension AppModel {
    /// Chaque seconde : note ce qui joue pour la rétro.
    func tickRetro() {
        // plus de 15 minutes sans paroles : un podcast ou un mix, pas une chanson (comme sous Windows)
        var song = player.activeKind != .browser && (player.track?.duration ?? 0) <= 15 * 60
        if !song {
            // navigateur ou titre très long : seulement si des paroles existent, donc si c'est vraiment une chanson
            switch lyrics.state {
            case .synced, .plainOnly, .instrumental: song = true
            default: break
            }
        }
        if listening.tick(player.demo ? nil : player.track, playing: player.isPlaying,
                          position: player.currentPosition(at: Date()), known: song) {
            showToast(T("Ta rétro commence. Tout reste sur cet ordinateur."))
        }
    }
}

// MARK: - La carte à partager (1080 × 1920)

struct RetroCard: View {
    let retro: Retro
    let period: RetroPeriod
    let dates: String
    let art: ProcessedArtwork

    private var accent: Color { Color(nsColor: art.colors.first ?? Palette.defaultColors[0]) }
    private var second: Color {
        let c = art.colors.count > 1 ? art.colors : Palette.defaultColors
        return Color(nsColor: c.count > 1 ? c[1] : c[0])
    }

    var body: some View {
        ZStack {
            background
            VStack(alignment: .leading, spacing: 0) {
                Text(period.title)
                    .font(.system(size: 132, weight: .black).width(.condensed))
                    .foregroundStyle(LinearGradient(colors: [accent, second], startPoint: .leading, endPoint: .trailing))
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(verbatim: dates)
                    .font(.system(size: 36, weight: .semibold)).foregroundStyle(.white.opacity(0.6))

                HStack(alignment: .center, spacing: 44) {
                    cover
                        .frame(width: 440, height: 440)
                        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                        .shadow(color: accent.opacity(0.5), radius: 50)
                    VStack(alignment: .leading, spacing: 26) {
                        number(retro.minutes, T("minutes"), big: true)
                        number(retro.songCount, T("titres"))
                        number(retro.artistCount, T("artistes"))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, 56)

                HStack(alignment: .top, spacing: 44) {
                    column(T("Mes artistes"), retro.artists.map { ($0.name, "\(max(1, $0.minutes)) min") })
                    column(T("Mes titres"), retro.songs.map { ($0.title, $0.artist) })
                }
                .padding(.top, 70)

                Spacer(minLength: 30)
                hoursChart
                HStack(spacing: 10) {
                    Image(systemName: "music.note")
                    Text(verbatim: "Mixtape")
                }
                .font(.system(size: 30, weight: .heavy))
                .foregroundStyle(.white.opacity(0.45))
                .frame(maxWidth: .infinity)
                .padding(.top, 54)
            }
            .padding(.horizontal, 78)
            .padding(.top, 130)
            .padding(.bottom, 90)
        }
        .frame(width: ShareCard.size.width, height: ShareCard.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var background: some View {
        Color.black
        if let img = art.blurred {
            Image(decorative: img, scale: 1).resizable().aspectRatio(contentMode: .fill)
                .frame(width: ShareCard.size.width, height: ShareCard.size.height)
                .blur(radius: 60).scaleEffect(1.2).clipped()
            LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.8)], startPoint: .top, endPoint: .bottom)
        } else {
            LinearGradient(colors: [accent.opacity(0.45), .black, second.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    @ViewBuilder private var cover: some View {
        if let img = art.sharp {
            Image(decorative: img, scale: 1).resizable().aspectRatio(contentMode: .fill)
        } else {
            LinearGradient(colors: [accent, second], startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay(Image(systemName: "music.note").font(.system(size: 150)).foregroundStyle(.white.opacity(0.85)))
        }
    }

    private func number(_ value: Int, _ label: String, big: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value.formatted(.number.locale(L10n.locale)))
                .font(.system(size: big ? 124 : 66, weight: .black).width(.condensed))
                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5)
            Text(label).font(.system(size: 32, weight: .semibold)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
        }
    }

    private func column(_ title: String, _ items: [(String, String?)]) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            Text(title).font(.system(size: 34, weight: .heavy)).foregroundStyle(accent).lineLimit(1)
            ForEach(items.indices, id: \.self) { i in
                HStack(alignment: .top, spacing: 16) {
                    Text(verbatim: "\(i + 1)").font(.system(size: 36, weight: .black).width(.condensed))
                        .foregroundStyle(.white.opacity(0.45)).frame(width: 28, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: items[i].0).font(.system(size: 36, weight: .bold)).foregroundStyle(.white).lineLimit(1)
                        if let sub = items[i].1 {
                            Text(verbatim: sub).font(.system(size: 26, weight: .medium)).foregroundStyle(.white.opacity(0.55)).lineLimit(1)
                        }
                    }
                }
                .frame(height: 78, alignment: .topLeading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var hoursChart: some View {
        let top = max(retro.hours.max() ?? 0, 0.01)
        return VStack(alignment: .leading, spacing: 18) {
            Text(retro.momentText).font(.system(size: 34, weight: .heavy)).foregroundStyle(.white).lineLimit(1)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<24, id: \.self) { h in
                    Capsule()
                        .fill(Retro.slot(h) == retro.moment ? accent : Color.white.opacity(0.28))
                        .frame(maxWidth: .infinity)
                        .frame(height: 10 + 130 * retro.hours[h] / top)
                }
            }
            .frame(height: 140, alignment: .bottom)
            HStack {
                ForEach([0, 6, 12, 18], id: \.self) { h in
                    Text(verbatim: "\(h) h").frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .font(.system(size: 24, weight: .medium)).foregroundStyle(.white.opacity(0.45))
        }
    }
}

extension Retro {
    var momentText: String {
        switch moment {
        case 0: return T("J'écoute surtout le matin")
        case 1: return T("J'écoute surtout l'après-midi")
        case 2: return T("J'écoute surtout le soir")
        default: return T("J'écoute surtout la nuit")
        }
    }
}

// MARK: - La fenêtre

struct RetroView: View {
    @Environment(AppModel.self) var model
    @State var period: RetroPeriod = .week
    @State var retro: Retro?
    @State var art: ProcessedArtwork = .empty
    @State var asking = false
    @State var erased = 0

    private let scale = 0.32

    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            card
                .frame(width: ShareCard.size.width * scale, height: ShareCard.size.height * scale)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.14)))

            VStack(alignment: .leading, spacing: 16) {
                Text(T("Ta rétro")).font(.system(size: 34, weight: .black).width(.condensed))
                Picker("", selection: $period) {
                    ForEach(RetroPeriod.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()

                PillButton(title: T("Partager ma rétro"), icon: "square.and.arrow.up", filled: true) {
                    if let retro { model.shareRetro(RetroCard(retro: retro, period: period, dates: dates, art: art), period: period) }
                }
                .disabled(retro?.isEmpty != false)
                .opacity(retro?.isEmpty != false ? 0.4 : 1)

                Spacer()
                Divider()
                Toggle(T("Compter mes écoutes"), isOn: Binding(get: { model.listening.enabled }, set: { model.listening.setEnabled($0) }))
                    .toggleStyle(.switch).font(.system(size: 13, weight: .medium))
                Text(T("Tout reste sur cet ordinateur, rien n'est envoyé. Une vidéo du navigateur ne compte que si c'est une chanson connue."))
                    .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                PillButton(title: T("Effacer mon historique"), icon: "trash") { asking = true }
            }
            .frame(width: 270, alignment: .leading)
        }
        .padding(28)
        .frame(height: ShareCard.size.height * scale + 56)
        .background(Color(white: 0.06))
        .environment(\.colorScheme, .dark)
        .task(id: "\(period.rawValue)-\(erased)") { await load() }
        .alert(T("Effacer tout ton historique d'écoute ? On ne pourra pas le récupérer."), isPresented: $asking) {
            Button(T("Effacer"), role: .destructive) { model.listening.erase(); erased += 1 }
            Button(T("Annuler"), role: .cancel) {}
        }
    }

    @ViewBuilder private var card: some View {
        if let retro, !retro.isEmpty {
            RetroCard(retro: retro, period: period, dates: dates, art: art)
                .scaleEffect(scale)
                .frame(width: ShareCard.size.width * scale, height: ShareCard.size.height * scale)
        } else {
            VStack(spacing: 14) {
                Image(systemName: "chart.bar.fill").font(.system(size: 44)).foregroundStyle(model.palette[0])
                Text(retro == nil ? T("Un instant…") : T("Rien pour l'instant. Écoute quelques titres et reviens : ta rétro se remplit toute seule."))
                    .font(.system(size: 14, weight: .medium)).multilineTextAlignment(.center)
                    .foregroundStyle(.secondary).padding(.horizontal, 34)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white.opacity(0.05))
        }
    }

    private var dates: String {
        let f = DateFormatter()
        f.locale = L10n.locale
        f.setLocalizedDateFormatFromTemplate(period == .year ? "yMMM" : "dMMM")
        let start = Calendar.current.date(byAdding: .day, value: 1 - period.rawValue, to: Date()) ?? Date()
        return f.string(from: start) + " – " + f.string(from: Date())
    }

    private func load() async {
        let fresh = await model.listening.retro(period)
        if Task.isCancelled { return }
        let previous = retro?.songs.first
        retro = fresh
        guard let best = fresh.songs.first else { art = .empty; return }
        if best.title == previous?.title, best.artist == previous?.artist, art.sharp != nil { return }
        art = .empty
        let titles = LyricsMatch.titleVariants(best.title), artists = LyricsMatch.artists(best.artist)
        guard let url = await HighResArtwork.find(artist: best.artist, album: best.album, title: titles.last ?? best.title,
                                                  matches: { LyricsMatch.exactTitle($0, titles) && LyricsMatch.sameArtist($1, artists) },
                                                  check: nil),
              // 1200 px suffisent pour la carte
              let small = URL(string: url.absoluteString.replacingOccurrences(of: "3000x3000bb", with: "1200x1200bb")),
              let (data, _) = try? await URLSession.shared.data(from: small) else { return }
        let done = await Task.detached(priority: .userInitiated) { ArtworkProcessing.process(data) }.value
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: 0.4)) { art = done }
    }
}

extension AppModel {
    func shareRetro(_ card: RetroCard, period: RetroPeriod) {
        publish(card, name: ShareFile.name(title: period.title, artist: nil))
    }
}
