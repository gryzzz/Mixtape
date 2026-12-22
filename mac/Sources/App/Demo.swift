import Foundation

/// Mode démo : chanson et artiste inventés : paroles et pochette créées pour Mixtape, aucun contenu protégé.
/// Sert à montrer l'app sans musique, et à filmer sans pochette ni paroles d'un vrai artiste.
enum DemoSong {
    static let id = "demo:mixtape"
    static let bpm = 84.0
    static let duration = 40.0
    static let lrc = """
    [00:02.86]Bruxelles la nuit, les néons dans les yeux
    [00:05.71]Moula dans la poche, on vise les cieux
    [00:08.57]Décollage pour Casablanca, je déploie mes ailes
    [00:11.43]212 sur l'écran, maman qui m'appelle
    [00:14.29]City on fire, we never sleep
    [00:17.14]Crown on my head, the love runs deep
    [00:20.00]From London to Tokyo, the music don't stop
    [00:22.86]Rocket to the moon, straight to the top
    [00:25.71]Antwerpen in de nacht, de stad is van mij
    [00:28.57]Doekoe komt later, vanavond ben ik vrij
    [00:31.43]Fais tourner le son, que le quartier danse
    [00:34.29]Champion du monde, on tente notre chance
    [00:37.14]
    """

    static var track: TrackInfo {
        TrackInfo(id: id, name: "De Bruxelles à Casa", artist: "Mixtape", album: "",
                  artworkURL: LocalArtwork.url(for: id), duration: duration)
    }

    static var lines: [LyricLine] { LRCLib.parse(lrc) }
    static var cover: Data? { file("demo.jpg") }
    /// Masque exact de l'artiste dessiné (Vision n'est pas fiable sur un dessin)
    static var mask: Data? { file("demo-mask.png") }

    private static func file(_ name: String) -> Data? {
        #if MIXTAPE_TESTS
        return try? Data(contentsOf: URL(fileURLWithPath: "Demo/" + name))
        #else
        return Bundle.main.resourceURL.flatMap { try? Data(contentsOf: $0.appendingPathComponent(name)) }
        #endif
    }
}
