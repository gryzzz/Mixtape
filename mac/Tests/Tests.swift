// Tests automatiques de Mixtape Mac : la logique qui ne dépend ni de Spotify ni de l'écran.
// Lancés par GitHub Actions à chaque push (voir mac/test.sh). Sortie non nulle = un test a échoué.
import AppKit
import Foundation

@main
@MainActor
enum MixtapeTests {
    nonisolated(unsafe) static var failures = 0
    nonisolated(unsafe) static var count = 0

    static func check(_ ok: Bool, _ name: String, _ detail: @autoclosure () -> String = "") {
        count += 1
        if ok { print("  ✓ \(name)") } else { failures += 1; print("  ✗ \(name) \(detail())") }
    }

    static func near(_ a: Double, _ b: Double, _ eps: Double = 0.001) -> Bool { abs(a - b) < eps }

    static func main() {
        print("Paroles : lecture du format LRC")
        lrc()
        print("Paroles : mots datés")
        wordTags()
        print("Paroles : ligne affichée et mots allumés")
        beat()
        frames()
        print("Style « Machine à écrire »")
        typewriter()
        print("Style « Clip de rap »")
        rapChunks()
        print("Paroles : recherche du bon titre")
        matching()
        print("Toutes les paroles : fenêtre et disque")
        lyricsPanel()
        print("Mode démo")
        demo()
        print("Emojis")
        emojis()
        print("Couleurs de la pochette")
        colors()
        print("Cadrage « horloge derrière l'artiste »")
        layout()
        print("Décalage des paroles")
        sync()
        print("Clip en fond")
        musicVideo()
        print("Signaler un bug : adresse du ticket")
        bugReport()
        print("Partager ce moment : nom du fichier")
        shareFile()
        print("Ta rétro")
        retro()
        print("Finitions")
        polish()
        print("\n\(count - failures)/\(count) tests réussis")
        exit(failures == 0 ? 0 : 1)
    }

    static func polish() {
        check(formatTime(65) == "1:05" && formatTime(3599) == "59:59", "durée d'une chanson")
        check(formatTime(4253) == "1:10:53", "durée d'un podcast", formatTime(4253))
        check(formatTime(-1) == "0:00" && formatTime(.nan) == "0:00", "durée inconnue")
        let show = TrackInfo(id: "spotify:episode:1", name: "Épisode", artist: "", album: "Émission", artworkURL: nil, duration: 4253)
        let song = TrackInfo(id: "spotify:track:1", name: "Pearls", artist: "Sade", album: "Love Deluxe", artworkURL: nil, duration: 273)
        check(show.subtitle == "Émission" && song.subtitle == "Sade", "podcast sans artiste : nom de l'émission")
        check(show.isSpoken && !song.isSpoken, "podcast : ni paroles ni tempo cherchés")
        check(AppleScriptRunner.status(code: -1743, message: "x") == .notAuthorized, "autorisation refusée")
        check(AppleScriptRunner.status(code: -609, message: "x") == .notRunning, "app en train de se fermer")
        check(AppleScriptRunner.status(code: -1728, message: "x") == .stopped, "app ouverte sans titre")
        check(AppleScriptRunner.status(code: -50, message: "") == .error("AppleScript -50"), "autre erreur")
        check(InstallPlace.needsMove(path: "/Volumes/Mixtape/Mixtape Mac.app", installed: true), "ouverte depuis l'image disque")
        check(InstallPlace.needsMove(path: "/private/var/folders/x/AppTranslocation/y/d/Mixtape Mac.app", installed: false), "jamais déplacée")
        check(!InstallPlace.needsMove(path: "/private/var/folders/x/AppTranslocation/y/d/Mixtape Mac.app", installed: true)
              && !InstallPlace.needsMove(path: "/Applications/Mixtape Mac.app", installed: true), "déjà installée : pas de message")
        check(AppModel.pollEvery(economy: false, lyricsPanel: false) == 1 && AppModel.pollEvery(economy: true, lyricsPanel: true) == 1
              && AppModel.pollEvery(economy: true, lyricsPanel: false) == 3, "bureau caché : moins de lectures")
    }

    static func retro() {
        // une écoute = 30 s, ou la moitié d'un titre court ; en boucle, elle recompte
        var meter = ListenMeter()
        var plays = 0
        for s in 1...200 where meter.add("a", position: Double(s), duration: 200, seconds: 1) { plays += 1; check(s == 30, "écoute comptée à 30 s", "\(s)") }
        for s in 0...60 where meter.add("a", position: Double(s), duration: 200, seconds: 1) { plays += 1 }
        check(plays == 2, "titre en boucle : deux écoutes", "\(plays)")
        for s in 1...20 where meter.add("b", position: Double(s), duration: 200, seconds: 1) { plays += 1 }
        check(plays == 2, "titre sauté : pas compté")
        for s in 1...20 where meter.add("c", position: Double(s), duration: 40, seconds: 1) { plays += 1 }
        check(plays == 3, "titre court : compté à la moitié", "\(plays)")

        check(ListenRules.mainArtist("Beyoncé feat. Jay-Z, X") == "Beyoncé" && ListenRules.mainArtist("Simon & Garfunkel") == "Simon & Garfunkel"
              && ListenRules.mainArtist("Daft Punk") == "Daft Punk", "artiste principal sans les invités")
        check(ListenRules.isSong(id: "spotify:track:1", title: "Pearls", artist: "Sade"), "une chanson compte")
        check(!ListenRules.isSong(id: "spotify:ad:1", title: "Pub", artist: "Marque")
              && !ListenRules.isSong(id: "spotify:episode:1", title: "Épisode", artist: "Émission")
              && !ListenRules.isSong(id: DemoSong.id, title: "Démo", artist: "Mixtape")
              && !ListenRules.isSong(id: "x", title: "Advertisement", artist: "A")
              && !ListenRules.isSong(id: "x", title: "Vidéo", artist: " "), "pub, podcast, démo : jamais")

        var rows: [ListenRow] = []
        ListenRules.add(&rows, day: "2026-12-01", hour: 9, artist: "Vieux", title: "Ancien", album: "", seconds: 6000, plays: 20)
        ListenRules.add(&rows, day: "2026-12-20", hour: 21, artist: "Beyoncé", title: "Halo", album: "I", seconds: 120, plays: 1)
        ListenRules.add(&rows, day: "2026-12-20", hour: 21, artist: "Sade", title: "Pearls", album: "", seconds: 30, plays: 0)
        ListenRules.add(&rows, day: "2026-12-20", hour: 21, artist: "Beyoncé", title: "Halo", album: "I", seconds: 60, plays: 1)
        ListenRules.add(&rows, day: "2026-12-22", hour: 22, artist: "BEYONCE", title: "halo", album: "I", seconds: 180, plays: 1)
        ListenRules.add(&rows, day: "2026-12-22", hour: 8, artist: "Tiakola", title: "Meuda", album: "", seconds: 90, plays: 2)
        check(rows.count == 5 && rows[1].s == 180 && rows[1].n == 2, "même titre, même heure : une seule ligne", "\(rows)")
        let r = Retro.make(rows, from: "2026-12-16")
        check(r.minutes == 8 && r.songCount == 2 && r.artistCount == 2, "minutes, titres et artistes de la semaine", "\(r)")
        check(r.songs.first == Retro.Song(title: "halo", artist: "BEYONCE", album: "I", plays: 3) && r.artists.first?.minutes == 6, "accents et majuscules réunis", "\(r.songs)")
        check(r.moment == 2 && near(r.hours[21], 3.5) && near(r.hours[9], 0), "moment préféré : le soir", "\(r.hours)")
        check(Retro.make(rows, from: "2026-11-01").songs.first?.title == "Ancien", "sur un mois : l'ancien titre passe devant")
        check(Retro.make([], from: "2026-01-01").isEmpty, "aucune écoute : bilan vide")
        check(Retro.slot(4) == 3 && Retro.slot(5) == 0 && Retro.slot(12) == 1 && Retro.slot(23) == 3, "heures rangées par moment")
        check(ListeningLog.day(Date(timeIntervalSince1970: 1_766_400_000)).count == 10, "jour au format fixe")
        let json = try? JSONEncoder().encode(rows)
        check(json.flatMap { try? JSONDecoder().decode([ListenRow].self, from: $0) } == rows, "journal relu à l'identique")
    }

    static func lrc() {
        let text = """
        [ar:Artiste]
        [ti:Titre]
        [00:12.50]Première ligne
        [00:05.00][00:30.00]Refrain
        [01:02,25]Virgule décimale
        [00:40.00]
        """
        let lines = LRCLib.parse(text)
        check(lines.count == 5, "5 lignes datées (balises d'info ignorées)", "\(lines.count)")
        check(lines.map(\.time) == lines.map(\.time).sorted(), "lignes triées par heure")
        check(lines.first?.text == "Refrain" && near(lines.first!.time, 5), "ligne répétée à 2 heures")
        check(lines.contains { $0.text == "Virgule décimale" && near($0.time, 62.25) }, "virgule acceptée comme décimale")
        check(lines.contains { $0.text.isEmpty && near($0.time, 40) }, "ligne vide gardée (pause)")
        check(Set(lines.map(\.id)).count == lines.count, "identifiants uniques")

        let shifted = LRCLib.parse("[offset:+500]\n[00:10.00]Plus tôt")
        check(near(shifted.first?.time ?? 0, 9.5), "[offset:+500] avance de 0,5 s", "\(shifted.first?.time ?? -1)")
        let early = LRCLib.parse("[offset:+5000]\n[00:01.00]Jamais négatif")
        check((early.first?.time ?? -1) >= 0, "heure jamais négative")
        check(LRCLib.parse("").isEmpty, "texte vide → aucune ligne")
        check(LRCLib.parse("pas de balise du tout").isEmpty, "texte sans heure → aucune ligne")
    }

    static func wordTags() {
        let (text, times) = LRCLib.wordTags("<00:01.00>Hello <00:01.50>big <00:02.00>world")
        check(text == "Hello big world", "texte nettoyé", text)
        check(times.map { $0.count } == 3 && near(times![1], 1.5), "heure de chaque mot")
        let (heart, heartTimes) = LRCLib.wordTags("I <3 you")
        check(heart == "I <3 you" && heartTimes == nil, "« <3 » gardé comme texte (pas de blocage)", heart)
        let (plain, none) = LRCLib.wordTags("  juste du texte  ")
        check(plain == "juste du texte" && none == nil, "ligne sans balise inchangée")
        let line = LRCLib.parse("[00:10.00]<00:10.00>Un <00:10.40>deux <00:10.90>trois").first
        check(line?.wordTimes?.count == 3, "mots datés gardés dans la ligne")
    }

    static func lyricsPanel() {
        let lines = LRCLib.parse("""
        [00:01.00]
        [00:05.00]Un
        [00:08.00]
        [00:09.00]Deux
        [00:12.00]
        [00:15.00]
        [00:30.00]Trois
        [00:40.00]
        """)
        let rows = LyricsFollow.rows(lines)
        check(rows.map(\.text) == ["Un", "Deux", "", "Trois"], "vides du début, de la fin et pauses courtes retirés", "\(rows.map(\.text))")
        check(LyricsFollow.rows([]).isEmpty && LyricsFollow.rows(LRCLib.parse("[00:01.00]")).isEmpty, "aucune parole : aucune ligne")
        check(LyricsFollow.current(rows, position: 0) == nil && LyricsFollow.current([], position: 9) == nil, "avant la première ligne : rien d'allumé")
        check(LyricsFollow.current(rows, position: 5) == 0 && LyricsFollow.current(rows, position: 29.9) == 2
              && LyricsFollow.current(rows, position: 999) == 3, "ligne chantée trouvée")
        for shift in [-0.2, 0, 1.5] {
            let target = LyricsFollow.seek(to: rows[3], shift: shift)
            check(LyricsFollow.current(rows, position: target + LyricsClock.lead + shift) == 3, "clic : la ligne s'allume (décalage \(shift))")
        }
        check(LyricsFollow.seek(to: LyricLine(id: 0, time: 0.1, text: "a"), shift: 1) == 0, "saut jamais avant le début")

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mixtape-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let day = 86_400.0, start = Date(timeIntervalSince1970: 1_700_000_000)
        LyricsDisk.save(.synced(lines), id: "a", in: folder, now: start)
        let back = LyricsDisk.load("a", in: folder, now: start + 10 * day)
        check(back?.state == .synced(lines) && back?.fresh == true, "paroles relues du disque")
        check(LyricsDisk.load("a", in: folder, now: start + 90 * day)?.fresh == false, "anciennes : à revérifier, mais affichées")
        LyricsDisk.save(.plainOnly("Texte"), id: "b", in: folder, now: start)
        check(LyricsDisk.load("b", in: folder, now: start + day)?.state == .plainOnly("Texte"), "paroles sans les heures gardées aussi")
        check(LyricsDisk.load("b", in: folder, now: start + 4 * day)?.fresh == false, "sans les heures : revérifiées plus vite")
        LyricsDisk.save(.notFound, id: "c", in: folder, now: start)
        check(LyricsDisk.load("c", in: folder) == nil, "« introuvable » jamais gardé")
        // a écoutée au jour 90, b au jour 4 : c'est b qui part
        LyricsDisk.clean(in: folder, keeping: 1)
        check(LyricsDisk.load("a", in: folder) != nil && LyricsDisk.load("b", in: folder) == nil, "ménage : la moins écoutée récemment part")
    }

    static func beat() {
        let lines = [LyricLine(id: 0, time: 10, text: "un deux trois", wordTimes: [10, 10.1, 11]), LyricLine(id: 1, time: 11.2, text: "quatre")]
        let hits = Beat.hits(lines)
        check(hits.map(\.time) == [10, 11.2], "halo : mots trop serrés sautés, début de phrase gardé")
        check(Beat.level(position: 10, hits: hits) > 0.99 && Beat.level(position: 10.6, hits: hits) < 0.3, "halo : coup sur la phrase, puis retombée")
        check(Beat.level(position: 40, hits: hits) <= 0.36 && Beat.level(position: 3, hits: []) >= 0, "halo : calme quand personne ne chante")
        check(Beat.hits([LyricLine(id: 0, time: 1, text: "")]).isEmpty, "halo : pas de coup sur une ligne vide")
    }

    static func frames() {
        let lines = [
            LyricLine(id: 0, time: 10, text: "un deux trois"),
            LyricLine(id: 1, time: 14, text: ""),
            LyricLine(id: 2, time: 20, text: "fin", wordTimes: [20]),
        ]
        let before = LyricsFrame.make(lines: lines, position: 2)
        check(before.index == -1 && before.next == "un deux trois", "avant la 1re ligne : on annonce la suivante")
        let first = LyricsFrame.make(lines: lines, position: 10.01)
        check(first.index == 0 && first.litWords >= 1, "au début d'une ligne : au moins 1 mot allumé")
        let later = LyricsFrame.make(lines: lines, position: 13.9)
        check(later.litWords == 3, "en fin de ligne : tous les mots allumés", "\(later.litWords)")
        var last = 0, monotone = true
        for step in 0...40 {
            let f = LyricsFrame.make(lines: lines, position: 10 + Double(step) * 0.1)
            if f.index == 0 { if f.litWords < last { monotone = false }; last = f.litWords }
        }
        check(monotone, "les mots allumés ne reculent jamais pendant une ligne")
        let pause = LyricsFrame.make(lines: lines, position: 15)
        check(pause.current == "♪" && pause.previous == "un deux trois", "ligne vide affichée « ♪ »")
        let end = LyricsFrame.make(lines: lines, position: 999)
        check(end.index == 2 && end.next.isEmpty, "après la dernière ligne")
        check(LyricsFrame.make(lines: [], position: 5).index == -1, "sans paroles : pas de plantage")
    }

    static func typewriter() {
        let line = LyricLine(id: 0, time: 10, text: "un  deux trois")
        check(Typewriter.text(line) == "un deux trois", "espaces en trop retirées", Typewriter.text(line))
        check(Typewriter.text(LyricLine(id: 1, time: 0, text: "")) == "♪", "ligne vide → « ♪ »")
        check(Typewriter.characters(line, next: 14, position: 9) == 0, "avant la ligne : rien d'écrit")
        let start = Typewriter.characters(line, next: 14, position: 10)
        check(start >= 1 && start < 3, "au début : la 1re lettre", "\(start)")
        let full = Typewriter.text(line).count
        check(Typewriter.characters(line, next: 14, position: 13.9) == full, "en fin de ligne : tout est écrit")
        check(Typewriter.characters(line, next: 14, position: 99) == full, "jamais plus que la ligne")
        var last = 0, monotone = true, synced = true
        let words = Typewriter.text(line).split(separator: " ")
        for step in 0...80 {
            let p = 10 + Double(step) * 0.05
            let n = Typewriter.characters(line, next: 14, position: p)
            if n < last { monotone = false }
            last = n
            // les mots déjà allumés (sauf le dernier) sont entièrement écrits
            let lit = LyricsFrame.make(lines: [line], position: p).litWords
            let needed = words.prefix(max(0, lit - 1)).map(\.count).reduce(0, +) + max(0, lit - 1)
            if n < needed { synced = false }
        }
        check(monotone, "les lettres ne reculent jamais")
        check(synced, "synchronisé avec les mots allumés")

        let timed = LyricLine(id: 2, time: 20, text: "Hello big world", wordTimes: [20, 21, 22])
        check(Typewriter.characters(timed, next: 30, position: 20.95) == 5, "mots datés : 1er mot fini avant le 2e",
              "\(Typewriter.characters(timed, next: 30, position: 20.95))")
        check(Typewriter.characters(timed, next: 30, position: 21.0) == 7, "mots datés : le 2e commence à son heure",
              "\(Typewriter.characters(timed, next: 30, position: 21.0))")
        check(Typewriter.characters(timed, next: 30, position: 23) == 15, "mots datés : ligne complète")
        check(Typewriter.characters(LyricLine(id: 3, time: 5, text: ""), next: nil, position: 6) == 1, "ligne vide : « ♪ » affiché")
    }

    static func rapChunks() {
        let words = ["un", "deux", "trois", "quatre", "cinq"]
        check(RapChunk.range(words: words, lit: 1) == 0..<1, "1er mot seul")
        check(RapChunk.range(words: words, lit: 3) == 0..<3, "3 mots ensemble")
        check(RapChunk.range(words: words, lit: 4) == 3..<4, "4e mot : nouveau paquet")
        check(RapChunk.range(words: words, lit: 99) == 3..<5, "jamais au-delà de la ligne")
        check(RapChunk.range(words: ["anticonstitutionnellement", "oui"], lit: 2) == 1..<2, "mot très long : seul dans son paquet")
        check(RapChunk.range(words: [], lit: 3).isEmpty, "ligne vide : pas de plantage")
        check(RapChunk.range(words: words, lit: 0) == 0..<1, "0 mot allumé : le 1er quand même")
    }

    static func matching() {
        let v = LyricsMatch.titleVariants("Sicko Mode (feat. Drake) - Remastered 2019")
        check(v.contains("Sicko Mode"), "titre nu trouvé", v.description)
        check(v.first?.contains("feat") == true, "titre complet essayé d'abord")
        check(LyricsMatch.titleVariants("Bohemian Rhapsody - Remastered 2011").contains("Bohemian Rhapsody"), "« - Remastered » retiré")
        check(LyricsMatch.titleVariants("Live Forever").contains("Live Forever"), "« Live » dans le vrai titre gardé")
        check(LyricsMatch.titleVariants("").count >= 1, "titre vide : pas de plantage")
        let a = LyricsMatch.artists("Quality Control, Lil Baby feat. DaBaby")
        check(a.contains("Lil Baby") && a.contains("DaBaby"), "artistes séparés", a.description)
        check(LyricsMatch.sameTitle("Beyoncé – Halo", ["beyonce - halo"]), "accents et tirets ignorés")
        check(LyricsMatch.sameTitle("Paris c'est magique", ["Paris c’est magique"]), "apostrophes ignorées")
        check(!LyricsMatch.sameTitle("Halo", ["Hello"]), "titres différents refusés")
        check(LyricsMatch.sameArtist("Werenoi", ["Werenoi"]), "même artiste")
        check(!LyricsMatch.sameArtist("Drake", ["Ninho"]), "artiste différent refusé")
        for (t, a, video, wantT, wantA) in [
            ("Sade - Pearls (Official Video)", "SadeVEVO", true, "Pearls", "Sade"),
            ("Pearls", "Sade - Topic", false, "Pearls", "Sade"),
            ("Pearls", "Sade", false, "Pearls", "Sade"),
            ("Bohemian Rhapsody - Remastered 2011", "Queen", false, "Bohemian Rhapsody - Remastered 2011", "Queen"),
            ("Werenoi – Pyramide [Clip officiel]", "Label Music", true, "Pyramide", "Werenoi"),
            ("Pearls - Sade", "Sade", true, "Pearls", "Sade"),
        ] {
            let r = LyricsMatch.web(title: t, artist: a, video: video)
            check(r.title == wantT && r.artist == wantA, "titre web « \(t) »", "\(r)")
        }
        // issue #2 : « Today » de Guy2Bezbar affichait les paroles d'un autre artiste
        func score(_ t: String, _ a: String, _ d: Double, _ want: String = "Today") -> Double? {
            LyricsMatch.score(title: t, artist: a, length: d, titles: LyricsMatch.titleVariants(want),
                              artists: LyricsMatch.artists("Guy2Bezbar"), duration: 180)
        }
        check(score("Today", "Jack Stauber", 180) == nil, "même titre, autre artiste : refusé")
        check(score("Today", "", 180) == nil, "artiste inconnu : refusé")
        check(score("Today", "Guy2Bezbar", 181) == 1, "bon titre, bon artiste : accepté")
        check(score("Today", "Guy2Bezbar, Autre", 180) == 0, "artiste parmi plusieurs : accepté")
        check(score("Today", "Guy2Bezbar", 195) == nil, "durée trop différente : refusé")
        check(score("Today Again", "Guy2Bezbar", 186) == nil, "titre proche, autre durée : refusé")
        check((score("Today Again", "Guy2Bezbar", 180) ?? 0) > 3, "titre proche : seulement en dernier recours")
    }

    static func demo() {
        let lines = DemoSong.lines
        check(lines.count == 13 && lines.last!.time < DemoSong.duration, "chanson inventée : 12 lignes et une fin")
        let shown = lines.flatMap { EmojiWords.picks($0.text).map(\.emoji) }
        for e in ["🇧🇪", "🇲🇦", "💰", "🔥"] { check(shown.contains(e), "la démo montre \(e)") }
        let art = DemoSong.cover.map { ArtworkProcessing.process($0, mask: DemoSong.mask) }
        check(art?.sharp != nil && art?.colors.isEmpty == false, "pochette de la démo lisible")
        check(art?.depth != nil, "la démo montre l'horloge derrière l'artiste")
        if let d = art?.depth { check(d.headTop > 0.2 && d.headTop < 0.32, "haut de la casquette bien repéré", "\(d.headTop)") }
    }

    static func emojis() {
        for line in ["Oui à la chaleur, ah-ah-ah", "Is happy with a good guy", "All these things they helped",
                     "money money money cash fire love", "", "a", "🔥🔥 ok"] {
            let picks = EmojiWords.picks(line)
            let words = line.split(separator: " ").count
            check(picks.count <= EmojiWords.maxPerLine, "« \(line) » : au plus \(EmojiWords.maxPerLine) emojis")
            check(Set(picks.map(\.emoji)).count == picks.count, "« \(line) » : emojis différents")
            check(picks.map(\.index) == picks.map(\.index).sorted(), "« \(line) » : dans l'ordre des mots")
            check(picks.allSatisfy { $0.index >= 0 && $0.index < max(words, 1) }, "« \(line) » : index valide")
        }
        check(!EmojiWords.picks("le feu brûle").isEmpty || !EmojiWords.picks("fire burning").isEmpty, "un mot connu donne un emoji")
        // retirer un emoji
        let line = "fire fire everywhere"
        if let first = EmojiWords.picks(line).first, let word = EmojiWords.word(at: first.index, in: line) {
            let before = EmojiWords.blocked
            EmojiWords.setBlocked(Array(before) + [word])
            check(!EmojiWords.picks(line).contains { EmojiWords.word(at: $0.index, in: line)?.lowercased() == word.lowercased() },
                  "un mot retiré n'a plus d'emoji")
            EmojiWords.setBlocked(Array(before))
        }
        check(EmojiWords.word(at: 1, in: "Oui chaleur, ah") == "chaleur", "ponctuation retirée du mot", EmojiWords.word(at: 1, in: "Oui chaleur, ah") ?? "nil")
        check(EmojiWords.word(at: 9, in: "deux mots") == nil, "index hors de la ligne")
        // pays : indicatifs, villes, argot, mots écartés
        func first(_ line: String) -> String? { EmojiWords.picks(line).first?.emoji }
        check(EmojiWords.normalize("+212") == "212" && EmojiWords.normalize("(212),") == "212", "les chiffres restent dans le mot",
              EmojiWords.normalize("+212"))
        check(first("212") == "🇲🇦", "212 → Maroc", first("212") ?? "nil")
        check(first("on est +212") == "🇲🇦", "+212 → Maroc", first("on est +212") ?? "nil")
        check(first("212, la famille") == "🇲🇦", "« 212, » → Maroc", first("212, la famille") ?? "nil")
        check(first("971 dans la place") == "🇬🇵", "971 → Guadeloupe", first("971 dans la place") ?? "nil")
        check(first("direction Casablanca") == "🇲🇦", "Casablanca → Maroc", first("direction Casablanca") ?? "nil")
        check(first("Antwerpen centraal") == "🇧🇪", "Antwerpen → Belgique", first("Antwerpen centraal") ?? "nil")
        check(first("Bruxelles la nuit") == "🇧🇪", "Bruxelles → Belgique", first("Bruxelles la nuit") ?? "nil")
        check(first("j'arrive d'Anvers") == "🇧🇪", "d'Anvers → Belgique", first("j'arrive d'Anvers") ?? "nil")
        check(!EmojiWords.picks("nice car").contains { $0.emoji == "🇫🇷" }, "« nice car » : pas de drapeau français")
        for (line, want) in [("I drive my car all night", "🚗"), ("elle pleure car il est parti", "😭"), ("ik dans met jou in de regen", "🕺"), ("she is crying in the rain", "😭"), ("je suis malade sans toi", "🤒")] {
            check(EmojiWords.picks(line).contains { $0.emoji == want }, "« \(line) » donne \(want)", "\(EmojiWords.picks(line))")
        }
        check(!EmojiWords.picks("elle pleure car il est parti").contains { $0.emoji == "🚗" }, "« car » en français : pas de voiture")
        check(EmojiWords.picks("monkey").isEmpty && EmojiWords.picks("the black one").isEmpty, "mots qui peuvent viser une personne : aucun emoji")
        check(EmojiWords.byLanguage.values.allSatisfy { $0.count > 800 }, "listes par langue bien lues", "\(EmojiWords.byLanguage.mapValues(\.count))")
        check(EmojiWords.motion("❤️") == .beat && EmojiWords.motion("🚗") == .drive && EmojiWords.motion("🥖") == .pop, "mouvement selon l'emoji")
        for line in ["vous êtes comme ça", "never mind what they told you", "the way that you are", "het is echt niet zo", "bouffon"] {
            check(EmojiWords.picks(line).allSatisfy { $0.emoji == "♾️" }, "« \(line) » : pas de faux emoji", "\(EmojiWords.picks(line))")
        }
        check(EmojiWords.picks("rebeu").isEmpty && EmojiWords.picks("les rebeus").isEmpty, "mot ethnique : aucun emoji")
        check(first("no cap") == "🧢", "cap → 🧢", first("no cap") ?? "nil")
        check(first("ik moet gaan") == nil, "néerlandais « moet » : pas de champagne", first("ik moet gaan") ?? "nil")
    }

    /// Image 64 × 64 : surtout gris-bleu terne, avec un petit carré rouge vif (≈ 6 %).
    static func image(_ fill: (Int, Int) -> (UInt8, UInt8, UInt8)) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 64, pixelsHigh: 64, bitsPerSample: 8,
                                   samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        for y in 0..<64 { for x in 0..<64 {
            let (r, g, b) = fill(x, y)
            rep.setColor(NSColor(deviceRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1), atX: x, y: y)
        } }
        return rep.representation(using: .png, properties: [:])!
    }

    static func colors() {
        let data = image { x, y in (x < 16 && y < 16) ? (235, 20, 30) : (90, 100, 120) }
        let c = ArtworkProcessing.colorsOnly(data)
        check(!c.isEmpty, "une couleur trouvée")
        if let first = c.first?.usingColorSpace(.deviceRGB) {
            let hue = first.hueComponent
            check(hue < 0.06 || hue > 0.94, "la couleur la plus vive (rouge) gagne sur la plus présente", "teinte \(hue)")
            check(first.saturationComponent >= 0.84 && first.brightnessComponent >= 0.99, "couleur poussée à fond")
        }
        let gray = ArtworkProcessing.colorsOnly(image { _, _ in (128, 128, 128) })
        check(gray == Palette.silver, "pochette grise : blanc et argent", "\(gray)")
        check(ArtworkProcessing.colorsOnly(Data([1, 2, 3])).isEmpty, "image illisible : pas de plantage")

        // pochettes en haute définition
        for (found, wanted, rank) in [
            ("Love Deluxe", "Love Deluxe", 0), ("Take Care (Deluxe)", "Take Care", 1), ("Pyramide - Single", "Pyramide", 1),
            ("Stronger Than Pride", "Stronger Than Pride Remastered", 2),
            ("Love Story", "Love", nil), ("Scorpion", "Views", nil), ("", "Views", nil),
        ] as [(String, String, Int?)] {
            check(HighResArtwork.albumRank(found, wanted) == rank, "album « \(found) » pour « \(wanted) »")
        }
        check(HighResArtwork.sameArtist("Ninho & Jul", "Ninho") && HighResArtwork.sameArtist("Beyoncé", "Beyonce")
              && !HighResArtwork.sameArtist("Drake", "Sade") && !HighResArtwork.sameArtist("Drake", ""), "artiste de la pochette")
        check(HighResArtwork.sized("https://a.mzstatic.com/x/100x100bb.jpg", 3000)?.absoluteString == "https://a.mzstatic.com/x/3000x3000bb.jpg"
              && HighResArtwork.sized("https://a.mzstatic.com/x.jpg", 3000) == nil, "adresse de la pochette HD")
        check(ArtworkProcessing.enlargement(side: 640) == 1.875 && ArtworkProcessing.enlargement(side: 300) == 2
              && ArtworkProcessing.enlargement(side: 3000) == 1 && ArtworkProcessing.enlargement(side: 32) == 1, "agrandissement mesuré")
        check(ArtworkProcessing.squareCrop(width: 1280, height: 720) == CGRect(x: 280, y: 0, width: 720, height: 720)
              && ArtworkProcessing.squareCrop(width: 640, height: 638) == nil, "vignette 16:9 : carré du milieu")
        let one = ArtworkProcessing.fingerprint(data), other = ArtworkProcessing.fingerprint(image { _, _ in (240, 240, 235) })
        if let one, let other {
            check(ArtworkProcessing.sameCover(one, one) && !ArtworkProcessing.sameCover(one, other), "même pochette reconnue, une autre refusée")
        } else { check(false, "résumé de la pochette lisible") }
        check(ArtworkProcessing.process(data, mask: Data()).sharp?.width == 64, "image minuscule laissée telle quelle")
        // petite pochette : agrandie 2 fois, mêmes couleurs, pas d'image vide
        if let ctx = CGContext(data: nil, width: 200, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
                               space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
            ctx.setFillColor(CGColor(srgbRed: 0.9, green: 0.9, blue: 0.9, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            ctx.setFillColor(CGColor(srgbRed: 0.8, green: 0.1, blue: 0.1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 200))
            if let cg = ctx.makeImage(), let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                let big = ArtworkProcessing.process(png, mask: Data()).sharp
                check(big?.width == 400, "petite pochette agrandie", "\(big?.width ?? 0)")
                if let before = Palette.pixels(cg), let after = big.flatMap({ Palette.pixels($0) }) {
                    let gap = ArtworkProcessing.distance(before, after)
                    check(gap < 0.05, "agrandissement : mêmes couleurs", "\(gap)")
                }
            }
        }
    }

    static func layout() {
        let pixel = CGImage(width: 1, height: 1, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                            provider: CGDataProvider(data: Data(count: 4) as CFData)!, decode: nil,
                            shouldInterpolate: false, intent: .defaultIntent)!
        func art(_ subject: CGRect, headTop: CGFloat, focus: CGFloat) -> DepthAnalysis {
            DepthAnalysis(cutout: pixel, halo: pixel, subject: subject, headTop: headTop, headCut: headTop < 0.02,
                          focusX: focus, headWidth: 0.2, faceHeight: 0.15,
                          touchesLeft: subject.minX < 0.01, touchesRight: subject.maxX > 0.99,
                          touchesTop: subject.minY < 0.01, touchesBottom: subject.maxY > 0.99,
                          grid: [Bool](repeating: false, count: 32 * 32), lum: [CGFloat](repeating: 0.4, count: 256),
                          meanLum: 0.4)
        }
        let cases: [(String, DepthAnalysis)] = [
            ("artiste au centre", art(CGRect(x: 0.3, y: 0.2, width: 0.4, height: 0.8), headTop: 0.2, focus: 0.5)),
            ("artiste à gauche", art(CGRect(x: 0.0, y: 0.1, width: 0.45, height: 0.9), headTop: 0.1, focus: 0.2)),
            ("tête coupée en haut", art(CGRect(x: 0.2, y: 0.0, width: 0.6, height: 1.0), headTop: 0.0, focus: 0.5)),
            ("petit artiste", art(CGRect(x: 0.4, y: 0.6, width: 0.15, height: 0.3), headTop: 0.6, focus: 0.47)),
        ]
        for (W, H) in [(CGFloat(1440), CGFloat(900)), (2560, 1440), (1280, 1024)] {
            for (name, d) in cases {
                let r = DepthStage.layout(W: W, H: H, depth: d, side: .right)
                // la pochette retournée, placée à gauche, doit donner l'image miroir exacte
                let flipped = art(CGRect(x: 1 - d.subject.maxX, y: d.subject.minY, width: d.subject.width, height: d.subject.height),
                                  headTop: d.headTop, focus: 1 - d.focusX)
                let l = DepthStage.layout(W: W, H: H, depth: flipped, side: .left)
                let label = "\(name) \(Int(W))×\(Int(H))"
                check(r.size > 0 && r.size.isFinite && r.clock > 0 && r.clock.isFinite, "\(label) : tailles valides")
                check(r.clockX > 0 && r.clockX < W, "\(label) : horloge dans l'écran", "x \(r.clockX)")
                check(r.clockTop >= -1 && r.clockTop < H * 0.6, "\(label) : horloge en haut de l'écran", "haut \(r.clockTop)")
                check(r.x + r.size > W * 0.4, "\(label) : artiste à droite")
                check(abs((W - l.clockX) - r.clockX) < 0.5 && abs((W - l.x - l.size) - r.x) < 0.5 && abs(l.y - r.y) < 0.5,
                      "\(label) : côté gauche = miroir du droit", "\(l.clockX) / \(r.clockX)")
            }
        }
    }

    static func sync() {
        check(LyricsSync.range.contains(0) && LyricsSync.range.lowerBound == -1.5, "plage de réglage −1,5…+1,5 s")
        check(!LyricsSync.format(0.3).isEmpty && LyricsSync.format(0.3).hasPrefix("+"), "format « +0,3 s »", LyricsSync.format(0.3))
        check(LyricsSync.format(-0.2).hasPrefix("−"), "format négatif", LyricsSync.format(-0.2))
    }
    static func musicVideo() {
        func json(_ items: [(String, String, String?)], kind: String = "music-video") -> Data {
            let results = items.map { item -> [String: Any] in
                var r: [String: Any] = ["wrapperType": "track", "kind": kind, "artistName": item.0, "trackName": item.1,
                                        "trackViewUrl": "https://music.apple.com/be/music-video/x/1"]
                if let p = item.2 { r["previewUrl"] = p }
                return r
            }
            return try! JSONSerialization.data(withJSONObject: ["resultCount": results.count, "results": results])
        }
        let v = "https://video-ssl.itunes.apple.com/clip.m4v"

        let good = json([("Autre Artiste", "Paris", v + "?bad"), ("Ninho", "Paris c'est magique (Clip officiel)", v)])
        let pick = MusicVideoMatch.pick(good, title: "Paris c'est magique", artist: "Ninho")
        check(pick?.previewURL == v, "bon artiste et bon titre (autre artiste ignoré)", pick?.previewURL ?? "nil")
        check(pick?.pageURL?.hasPrefix("https://music.apple.com") == true, "lien Apple Music gardé")

        let live = json([("Dua Lipa", "Levitating (Live at the BRITs)", v + "?live"),
                         ("Dua Lipa", "Levitating (Lyric Video)", v + "?lyric"),
                         ("Dua Lipa", "Levitating (Official Music Video)", v)])
        check(MusicVideoMatch.pick(live, title: "Levitating", artist: "Dua Lipa")?.previewURL == v,
              "version live et lyric video écartées")
        check(MusicVideoMatch.pick(json([("Dua Lipa", "Levitating (Live)", v)]), title: "Levitating", artist: "Dua Lipa") != nil,
              "seulement du live → accepté faute de mieux")
        check(MusicVideoMatch.pick(json([("Dua Lipa", "Levitating (Live)", v + "?live"), ("Dua Lipa", "Levitating", v)]),
                                   title: "Levitating", artist: "Dua Lipa")?.previewURL == v, "le clip officiel passe avant le live")
        check(MusicVideoMatch.pick(json([("Dua Lipa", "Levitating (Lyric Video)", v)]), title: "Levitating", artist: "Dua Lipa") == nil,
              "vidéo de paroles toujours refusée")
        let plan = MusicVideoMatch.searches(artist: "Ninho, Jul", title: "Un pur", region: "BE")
        check(plan.map(\.country) == ["be", "fr", "us", "gb", "ca", "be"] && plan.last?.term == "Jul Un pur",
              "région, grands catalogues, puis deuxième artiste", "\(plan)")
        check(MusicVideoMatch.searches(artist: "Ninho", title: "Un pur", region: "FR").map(\.country) == ["fr", "us", "gb", "be", "ca"],
              "pas de pays en double")
        check(MusicVideoMatch.pick(json([("Artiste", "Chanson (Live)", v)]), title: "Chanson (Live)", artist: "Artiste") != nil,
              "live accepté si le titre joué est live")

        check(MusicVideoMatch.pick(json([("Taylor Swift", "Love Story", v)]), title: "Love", artist: "Taylor Swift") == nil,
              "« Love » ≠ « Love Story »")
        check(MusicVideoMatch.pick(json([("Drake Bell", "Found a Way", v)]), title: "Found a Way", artist: "Drake") == nil,
              "« Drake » ≠ « Drake Bell »")
        check(MusicVideoMatch.pick(json([("Beyonce", "Halo", v)]), title: "Halo", artist: "Beyoncé")?.previewURL == v,
              "accents ignorés (Beyoncé = Beyonce)")
        check(MusicVideoMatch.pick(json([("Ninho & Jul", "Un pur", v)]), title: "Un pur (feat. Jul)", artist: "Ninho")?.previewURL == v,
              "feat. et duo reconnus")
        check(MusicVideoMatch.pick(json([("Ninho", "Paris", nil)]), title: "Paris", artist: "Ninho") == nil,
              "sans extrait vidéo → pas de clip")
        check(MusicVideoMatch.pick(json([("Ninho", "Paris", v)], kind: "song"), title: "Paris", artist: "Ninho") == nil,
              "un morceau audio n'est pas un clip")
        check(MusicVideoMatch.pick(json([("Ninho", "Paris", "http://insecure/clip.m4v")]), title: "Paris", artist: "Ninho") == nil,
              "adresse non sécurisée refusée")
        check(MusicVideoMatch.pick(Data("pas du json".utf8), title: "Paris", artist: "Ninho") == nil, "réponse illisible → pas de clip")
        check(MusicVideoMatch.pick(json([]), title: "Paris", artist: "Ninho") == nil, "aucun résultat → pas de clip")

        check(MusicVideoMatch.cacheKey(artist: "Ninho, Jul", title: "Un pur (feat. Jul) - Remastered 2020")
              == MusicVideoMatch.cacheKey(artist: "Ninho", title: "Un pur"), "même clé de cache pour le même titre")
        for (name, artist, title, want) in [
            ("Sade - Pearls", "Sade", "Pearls", true),
            ("Pearls - Sade", "Sade", "Pearls", true),
            ("Sade - Pearls (Official Video)", "Sade", "Pearls - Remastered 2011", true),
            ("Ninho - Un pur", "Ninho, Jul", "Un pur (feat. Jul)", true),
            ("Beyonce\u{301} - De\u{301}ja\u{300} Vu", "Beyoncé", "Déjà Vu", true),
            ("Pearls", "Sade", "Pearls", false),
            ("Sade - Pearls", "Sade", "Smooth Operator", false),
            ("Drake - Pearls", "Sade", "Pearls", false),
            ("Sade - Love", "Sade", "Love Story", false),
            ("", "Sade", "Pearls", false),
        ] {
            check(ClipFolder.matches(name: name, artist: artist, title: title) == want,
                  "dossier de clips : « \(name) » pour « \(title) »")
        }
        check(MusicVideoMatch.searchTerm(artist: "Ninho", title: "Un pur (feat. Jul)") == "Ninho Un pur",
              "recherche sans « feat. » dans le titre")

        let now = Date()
        let files: [(name: String, size: Int64, date: Date)] = [
            ("vieux", 200, now.addingTimeInterval(-300)), ("moyen", 200, now.addingTimeInterval(-200)),
            ("recent", 200, now.addingTimeInterval(-100)),
        ]
        check(MusicVideoMatch.evict(files, limit: 450) == ["vieux"], "cache plein : le plus ancien part")
        check(MusicVideoMatch.evict(files, limit: 1000).isEmpty, "cache sous la limite : rien ne part")
        check(MusicVideoMatch.hash("a") == MusicVideoMatch.hash("a") && MusicVideoMatch.hash("a") != MusicVideoMatch.hash("b")
              && MusicVideoMatch.hash("a").count == 16, "nom de fichier stable")
        check(MusicVideoMatch.hash("a") == "af63dc4c8601ec8c", "même nom de fichier que sur Windows (FNV-1a)", MusicVideoMatch.hash("a"))

        var rate = RateWindow(max: 3, seconds: 60)
        let t0 = Date()
        let first3 = [rate.allow(t0), rate.allow(t0), rate.allow(t0)]
        let fourth = rate.allow(t0)
        check(first3 == [true, true, true] && !fourth, "au plus 3 requêtes par minute")
        let later = rate.allow(t0.addingTimeInterval(61))
        check(later, "de nouveau permis une minute plus tard")
    }

    static func query(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
    }

    static func bugReport() {
        let report = BugReport(kind: .bug, version: "3.12.1", system: "macOS 15.2.0 (Apple Silicon)",
                               source: "Spotify", title: "Paris c'est magique & #1 ?", artist: "Ninho",
                               trackOffset: "+0,3 s", globalOffset: "0 s", latency: "0,2 s",
                               lyricsStyle: "Karaoké (karaoke)", lyricsState: "synchronisées",
                               trackID: "spotify:track:abc")
        let url = report.url()
        let s = url.absoluteString
        check(s.hasPrefix("https://github.com/gryzzz/mixtape/issues/new?"), "adresse du dépôt", s)
        let q = query(url)
        check(q["labels"] == "bug", "étiquette bug", q["labels"] ?? "nil")
        check(q["title"]?.isEmpty == false, "titre présent")
        let body = q["body"] ?? ""
        for needle in ["3.12.1", "macOS 15.2.0", "Spotify", "Ninho – Paris c'est magique & #1 ?", "+0,3 s", "karaoke", "spotify:track:abc"] {
            check(body.contains(needle), "corps : « \(needle) »", body)
        }
        check(body.contains("###"), "zone « Que s'est-il passé ? »")
        check(!s.contains(" ") && !s.contains("#1") && !s.contains("&#") && !s.contains("é"), "caractères spéciaux encodés", s)
        check(s.components(separatedBy: "&").count == 3, "seulement 3 paramètres (le « & » du titre est encodé)")
        check(BugReport.encode("a b&c=d/é🎵") == "a%20b%26c%3Dd%2F%C3%A9%F0%9F%8E%B5", "encodage strict", BugReport.encode("a b&c=d/é🎵"))

        var lyrics = report
        lyrics.kind = .lyricsOffset
        let lq = query(lyrics.url())
        check(lq["labels"] == "lyrics", "paroles décalées : étiquette lyrics", lq["labels"] ?? "nil")
        check((lq["title"] ?? "").hasSuffix("Ninho – Paris c'est magique & #1 ?"), "paroles décalées : « Artiste – Titre » dans le titre", lq["title"] ?? "")

        var long = report
        long.title = String(repeating: "🎵é", count: 3000)
        long.artist = String(repeating: "ø", count: 3000)
        long.source = String(repeating: "x", count: 5000)
        let longURL = long.url().absoluteString
        check(longURL.count <= BugReport.maxLength, "adresse limitée à \(BugReport.maxLength) caractères", "\(longURL.count)")
        check(query(long.url())["body"]?.contains("3.12.1") == true, "version gardée même quand c'est long")

        var empty = report
        empty.title = nil; empty.artist = nil; empty.trackID = nil
        let eb = query(empty.url())["body"] ?? ""
        check(!eb.contains("spotify:track") && !eb.contains("Ninho"), "rien en lecture : pas de titre inventé")
    }

    static func shareFile() {
        let date = Date(timeIntervalSince1970: 0)
        let name = ShareFile.name(title: "A/B: C?", artist: "Ninho", date: date)
        check(name.hasPrefix("Mixtape – Ninho – A B C") && name.hasSuffix(".png"), "nom lisible", name)
        check(!name.contains("/") && !name.contains(":") && !name.contains("?"), "aucun caractère interdit", name)
        check(ShareFile.name(title: nil, artist: nil, date: date).hasPrefix("Mixtape – 19"), "sans titre", ShareFile.name(title: nil, artist: nil, date: date))
        check(ShareFile.clean(String(repeating: "a", count: 200)).count == 60, "nom coupé à 60 caractères")
        check(UpdateNotifier.shouldNotify(version: "3.16.0", last: nil, enabled: true), "nouvelle version : notification")
        check(!UpdateNotifier.shouldNotify(version: "3.16.0", last: "3.16.0", enabled: true), "même version : pas deux fois")
        check(UpdateNotifier.shouldNotify(version: "3.16.1", last: "3.16.0", enabled: true), "version suivante : notification")
        check(!UpdateNotifier.shouldNotify(version: "3.16.0", last: nil, enabled: false), "notifications coupées : rien")
        for q in ["titres likés", "Titres likes", "liked songs", "mes favoris", "coups de cœur", "like"] {
            check(LikedSongs.matches(q), "titres likés reconnus : « \(q) »")
        }
        for q in ["", "li", "Like a Prayer", "Lil Baby", "Likke Li"] {
            check(!LikedSongs.matches(q), "recherche normale : « \(q) »")
        }
        check(LikedSongs.webPage(host: "music.youtube.com") != nil && LikedSongs.webPage(host: "www.deezer.com") == nil, "page des likes du lecteur web")
        let songs = MusicLibrary.parse("A1B2|~|Pearls|~|Sade|~|Love Deluxe|~|273,5\nligne cassée\n")
        check(songs.count == 1 && songs[0].name == "Pearls" && songs[0].duration == 273.5, "réponse de Musique lue", "\(songs)")
        check(MusicLibrary.quoted("a\"b\\c\nd") == "\"a\\\"b\\\\c d\"", "texte protégé pour AppleScript", MusicLibrary.quoted("a\"b\\c\nd"))
        // chorégraphies d'emojis : invisible au départ et à la fin, visible au milieu
        for motion in [EmojiMotion.pop, .beat, .flicker, .fall, .drive, .rain, .sway, .shake] {
            var seen = true
            for copy in 0..<EmojiChoreography.copies(motion) {
                let start = EmojiChoreography.pose(motion, copy: copy, t: 0)
                let middle = EmojiChoreography.pose(motion, copy: copy, t: 0.5)
                let end = EmojiChoreography.pose(motion, copy: copy, t: 1)
                seen = seen && start.opacity == 0 && end.opacity == 0 && middle.opacity > 0.5 && abs(middle.x) < 2 && abs(middle.y) < 2
            }
            check(seen, "animation d'emoji « \(motion.rawValue) »")
            let seconds = EmojiChoreography.duration(motion)
            check(seconds >= 1.6 && seconds <= 2.4, "durée de l'animation « \(motion.rawValue) »", "\(seconds)")
        }
        let sides = EmojiSides.split([EmojiPick(index: 4, emoji: "🌍"), EmojiPick(index: 5, emoji: "🔥"), EmojiPick(index: 9, emoji: "🌙")], words: [4, 5, 6])
        check(sides.left.map(\.emoji) == ["🌍"] && sides.right.map(\.emoji) == ["🔥"], "emoji au bout de la ligne de son mot", "\(sides)")
        let alone = EmojiSides.split([EmojiPick(index: 3, emoji: "🌍")], words: [3])
        check(alone.left.isEmpty && alone.right.count == 1, "mot seul sur sa ligne : emoji à droite")
        for motion in [EmojiMotion.fall, .rain, .drive] {
            var outside = true
            for copy in 0..<EmojiChoreography.copies(motion) {
                for step in 0...20 {
                    let p = EmojiChoreography.pose(motion, copy: copy, t: Double(step) / 20).beside(-1, motion: motion)
                    if p.opacity > 0.1 && p.x > 0.5 { outside = false }
                }
            }
            check(outside, "emoji à gauche : « \(motion.rawValue) » ne revient pas sur les paroles")
        }
        // fond animé : une couleur par nappe, trajets dans l'écran, gris qui reste gris
        check(Aurora.tones(Palette.defaultColors).count == Aurora.sheets.count, "fond animé : une couleur par nappe")
        check(Aurora.tones([]).isEmpty, "fond animé sans couleur : pas de plantage")
        let inside = Aurora.sheets.allSatisfy { s in s.path.allSatisfy { $0.x >= 0 && $0.x <= 1 && $0.y >= 0 && $0.y <= 1 } }
        check(inside, "fond animé : trajets dans l'écran")
        let greyTones = Aurora.tones(Palette.silver).allSatisfy { max($0.redComponent, $0.greenComponent, $0.blueComponent)
            - min($0.redComponent, $0.greenComponent, $0.blueComponent) < 0.06 }
        check(greyTones, "pochette grise : fond animé gris")
        check(Aurora.opacity(.white) < Aurora.opacity(NSColor(srgbRed: 0.4, green: 0, blue: 0.6, alpha: 1)), "couleur claire : nappe plus discrète")
        func flat(_ list: [(UInt8, UInt8, UInt8)]) -> [UInt8] {
            var out: [UInt8] = []
            for c in list { for _ in 0..<200 { out += [c.0, c.1, c.2, 255] } }
            return out
        }
        func rgb(_ c: NSColor) -> [Int] { [c.redComponent, c.greenComponent, c.blueComponent].map { Int(($0 * 255).rounded()) } }
        let grey = Palette.colors(rgba: flat([(20, 20, 20), (240, 240, 240)])).map(rgb)
        check(grey == [[242, 242, 247], [168, 171, 181]], "pochette grise : néons argent", "\(grey)")
        check(Palette.colors(rgba: flat([(130, 122, 112)])).map(rgb) == grey, "sépia très léger : argent aussi")
        let red = Palette.colors(rgba: flat([(160, 10, 10)])).map(rgb)
        check(red.count == 2 && red.allSatisfy { $0[0] == 255 && $0[1] < 160 && abs($0[1] - $0[2]) < 4 }, "pochette rouge : deux rouges", "\(red)")
        let duo = Palette.colors(rgba: flat([(20, 60, 230), (240, 130, 20)])).map(rgb)
        check(duo.contains { $0[2] == 255 } && duo.contains { $0[0] == 255 }, "bleu et orange : les deux", "\(duo)")
        check(RateLimit.seconds("42") == 42 && RateLimit.seconds(nil) == 30 && RateLimit.seconds("abc") == 30, "limite Spotify : attente lue")
        check(RateLimit.seconds("0") == 1 && RateLimit.seconds("999999") == 86400, "limite Spotify : attente bornée")
        check(RateLimit.label(42) == "42 s" && RateLimit.label(61) == "2 min" && RateLimit.label(7000) == "2 h", "limite Spotify : durée lisible")
    }
}
