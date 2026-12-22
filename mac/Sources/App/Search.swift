import SwiftUI
import AppKit

/// Écran de recherche (ouvert avec ⌥ + Espace, par-dessus tout).
struct SearchView: View {
    enum Route: Hashable {
        case artist(SArtist)
        case album(SAlbum)
        case liked
    }

    @Environment(AppModel.self) var model
    @State var query = ""
    @State var results: SearchResponse?
    @State var songs: [MusicLibrary.Song]?
    @State var loading = false
    @State var errorText: String?
    @State var path: [Route] = []
    @State var searchTask: Task<Void, Never>?
    @FocusState var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let route = path.last {
                Button { withAnimation(.easeInOut(duration: 0.2)) { _ = path.popLast() } } label: {
                    Label(T("Retour"), systemImage: "chevron.left").font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                Group {
                    switch route {
                    case .artist(let artist):
                        ArtistPage(artist: artist) { album in push(.album(album)) }
                    case .album(let album):
                        AlbumPage(album: album)
                    case .liked:
                        LikedPage()
                    }
                }
                .id(route)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                searchField
                if !model.searchesAppleMusic && model.api.isConnected && !model.api.hasAllPermissions {
                    reconnectBanner
                }
                content
            }
        }
        .padding(20)
        .frame(width: 680, height: 600, alignment: .top)
        .overlay(alignment: .bottom) { ToastView() }
        .onAppear {
            fieldFocused = true
            model.loadPlaylists()
        }
        .onKeyPress(.escape) {
            if path.isEmpty { model.actions.closeSearch() } else { _ = path.popLast() }
            return .handled
        }
    }

    @MainActor private func push(_ route: Route) {
        withAnimation(.easeInOut(duration: 0.2)) { path.append(route) }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 18, weight: .semibold)).opacity(0.6)
            TextField(T("Titres, artistes, albums…"), text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 22, weight: .medium))
                .focused($fieldFocused)
                .onSubmit { schedule(delay: 0) }
                .onChange(of: query) { schedule(delay: 300) }
            if loading {
                ProgressView().controlSize(.small)
            } else if !query.isEmpty {
                Button { query = ""; results = nil; songs = nil } label: {
                    Image(systemName: "xmark.circle.fill").opacity(0.5)
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.09)))
    }

    private var reconnectBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles").foregroundStyle(model.palette[0])
            Text(T("Reconnecte Spotify pour activer « Ajouter à la file » et tes playlists."))
                .font(.system(size: 12))
            Spacer()
            Button(T("Reconnecter")) { model.api.connect() }.controlSize(.small)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(model.palette[0].opacity(0.15)))
    }

    @ViewBuilder
    private var content: some View {
        if model.searchesAppleMusic {
            musicView
        } else if !model.api.isConnected {
            if model.player.activeKind == .browser { LikedCard(open: nil) }
            ConnectPrompt(text: T("La recherche utilise ton compte Spotify. Connecte-le une seule fois."))
        } else if let errorText {
            Text(errorText).font(.system(size: 12)).foregroundStyle(.secondary)
        } else if let results, !query.isEmpty {
            resultsView(results)
        } else {
            homeView
        }
    }

    // MARK: Apple Music (bibliothèque de l'app Musique)

    private var musicView: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if query.isEmpty || LikedSongs.matches(query) { LikedCard(open: nil) }
                if let errorText {
                    Text(verbatim: errorText).font(.system(size: 12)).foregroundStyle(.secondary)
                } else if let songs, !query.isEmpty {
                    SectionTitle(T("Dans ta bibliothèque Apple Music"))
                    if songs.isEmpty {
                        Text(T("Rien trouvé dans ta bibliothèque.")).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    VStack(spacing: 2) {
                        ForEach(songs) { song in
                            MusicSongRow(song: song) {
                                model.rememberSearch(query)
                                model.player.stopDemo()
                                MusicLibrary.play(song)
                            }
                        }
                    }
                } else {
                    Text(T("Cherche un titre, un artiste ou un album de ta bibliothèque Apple Music."))
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, 10)
        }
    }

    // MARK: Accueil : récents + playlists

    private var homeView: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                LikedCard { push(.liked) }
                if !model.recentSearches.isEmpty {
                    HStack {
                        SectionTitle(T("Recherches récentes"))
                        Spacer()
                        Button(T("Effacer")) { model.clearRecentSearches() }
                            .buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    FlowChips(items: model.recentSearches) { text in
                        query = text
                        schedule(delay: 0)
                    }
                }

                if !model.playlists.isEmpty {
                    SectionTitle(T("Tes playlists"))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 14)],
                              alignment: .leading, spacing: 16) {
                        ForEach(model.playlists) { playlist in
                            PlaylistCard(playlist: playlist) {
                                model.player.playContext(playlist.uri, shuffle: false)
                            }
                        }
                    }
                } else if model.recentSearches.isEmpty {
                    Text(T("Cherche un son, un artiste ou un album."))
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }

                Text(T("Échap pour fermer · clic droit sur un titre pour plus d'options"))
                    .font(.system(size: 11)).foregroundStyle(.tertiary)
            }
            .padding(.bottom, 10)
        }
    }

    // MARK: Résultats

    private func resultsView(_ results: SearchResponse) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                if LikedSongs.matches(query) { LikedCard { push(.liked) } }
                if let top = results.artistList.first {
                    SectionTitle(T("Meilleur résultat"))
                    TopArtistCard(artist: top, accent: model.palette[0]) {
                        model.rememberSearch(query)
                        push(.artist(top))
                    }
                }

                if !results.trackList.isEmpty {
                    SectionTitle(T("Titres"))
                    VStack(spacing: 2) {
                        ForEach(results.trackList) { track in
                            TrackRow(track: track) {
                                model.rememberSearch(query)
                                model.player.play(uri: track.uri, inContext: track.album?.uri)
                            }
                        }
                    }
                }

                if results.artistList.count > 1 {
                    SectionTitle(T("Artistes"))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(results.artistList.dropFirst()) { artist in
                                ArtistBubble(artist: artist) {
                                    model.rememberSearch(query)
                                    push(.artist(artist))
                                }
                            }
                        }
                    }
                }

                if !results.albumList.isEmpty {
                    SectionTitle(T("Albums"))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(results.albumList) { album in
                                AlbumCard(album: album) {
                                    model.rememberSearch(query)
                                    push(.album(album))
                                }
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 10)
        }
    }

    @MainActor private func schedule(delay: Int) {
        searchTask?.cancel()
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else {
            results = nil
            songs = nil
            errorText = nil
            loading = false
            return
        }
        searchTask = Task {
            if delay > 0 { try? await Task.sleep(for: .milliseconds(delay)) }
            if Task.isCancelled { return }
            loading = true
            defer { loading = false }
            if model.searchesAppleMusic {
                let found = await MusicLibrary.search(text)
                if Task.isCancelled { return }
                songs = found ?? []
                errorText = found == nil ? T("L'app Musique n'a pas répondu. Vérifie qu'elle est ouverte.") : nil
                return
            }
            do {
                let r = try await model.api.search(text)
                if Task.isCancelled { return }
                withAnimation(.easeOut(duration: 0.15)) {
                    results = r
                    errorText = nil
                }
                if delay == 0 { model.rememberSearch(text) }
            } catch {
                if !Task.isCancelled { errorText = error.localizedDescription }
            }
        }
    }
}

// MARK: - Petits éléments

struct FlowChips: View {
    let items: [String]
    let action: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { item in
                    Button { action(item) } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "clock.arrow.circlepath").font(.system(size: 10))
                            Text(verbatim: item).font(.system(size: 12, weight: .medium))
                        }
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Capsule().fill(.white.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct ToastView: View {
    @Environment(AppModel.self) var model
    var body: some View {
        if let toast = model.toast {
            HStack(spacing: 8) {
                Image(systemName: model.toastWarning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(model.toastWarning ? Color.orange : model.palette[0])
                Text(verbatim: toast).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Capsule().fill(Color(white: 0.12)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.12)))
            .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
            .padding(.bottom, 4)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

/// La grande carte du « meilleur résultat », comme dans la vidéo.
struct TopArtistCard: View {
    @Environment(AppModel.self) var model
    let artist: SArtist
    let accent: Color
    let open: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            RemoteImage(url: artist.smallImageURL ?? artist.largeImageURL, corner: 14)
                .frame(width: 130, height: 130)
                .shadow(color: .black.opacity(0.4), radius: 12, y: 6)
            VStack(alignment: .leading, spacing: 8) {
                Text(T("ARTISTE")).font(.system(size: 10, weight: .bold)).tracking(1.5).opacity(0.7)
                Text(verbatim: artist.name)
                    .font(.system(size: 30, weight: .black).width(.condensed))
                    .lineLimit(2)
                HStack(spacing: 8) {
                    PillButton(title: T("Lecture"), icon: "play.fill", filled: true) {
                        model.player.playContext(artist.uri, shuffle: false)
                    }
                    PillButton(title: T("Aléatoire"), icon: "shuffle") {
                        model.player.playContext(artist.uri, shuffle: true)
                    }
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").opacity(0.5)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: [accent.opacity(0.75), accent.opacity(0.22)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.15)))
        .contentShape(Rectangle())
        .onTapGesture { open() }
    }
}

struct ArtistBubble: View {
    let artist: SArtist
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                RemoteImage(url: artist.smallImageURL, circle: true)
                    .frame(width: 86, height: 86)
                Text(verbatim: artist.name).font(.system(size: 11, weight: .semibold))
                    .lineLimit(1).frame(width: 90)
            }
        }
        .buttonStyle(.plain)
    }
}

struct AlbumCard: View {
    let album: SAlbum
    var width: CGFloat = 130
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                RemoteImage(url: album.mediumImageURL, corner: 10)
                    .frame(width: width, height: width)
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                Text(verbatim: album.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(verbatim: [album.year, (album.album_type ?? "").capitalized]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: width, alignment: .leading)
        }
        .buttonStyle(.plain)
    }
}

struct PlaylistCard: View {
    let playlist: SPlaylist
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                ZStack(alignment: .bottomTrailing) {
                    RemoteImage(url: playlist.imageURL, corner: 10)
                        .frame(width: 140, height: 140)
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(.white))
                        .padding(8)
                }
                Text(verbatim: playlist.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(verbatim: playlist.owner?.display_name ?? T("Playlist"))
                    .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: 140, alignment: .leading)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Page artiste (prend la couleur de sa photo)

struct ArtistPage: View {
    @Environment(AppModel.self) var model
    let artist: SArtist
    let openAlbum: (SAlbum) -> Void

    @State var full: SArtist?
    @State var tracks: [STrack] = []
    @State var albums: [SAlbum] = []
    @State var bio: String?
    @State var tint: Color?
    @State var loading = true

    var body: some View {
        let info = full ?? artist
        let accent = tint ?? model.palette[0]
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: [accent.opacity(0.9), accent.opacity(0.25)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    HStack(alignment: .bottom, spacing: 18) {
                        RemoteImage(url: info.largeImageURL, corner: 16)
                            .frame(width: 190, height: 190)
                            .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(T("ARTISTE")).font(.system(size: 10, weight: .bold)).tracking(1.5).opacity(0.75)
                            Text(verbatim: info.name)
                                .font(.system(size: 46, weight: .black).width(.condensed))
                                .lineLimit(2)
                                .minimumScaleFactor(0.6)
                            if let genres = info.genres, !genres.isEmpty {
                                Text(genres.prefix(3).map { $0.capitalized }.joined(separator: " · "))
                                    .font(.system(size: 12, weight: .medium)).opacity(0.85)
                            }
                            HStack(spacing: 8) {
                                PillButton(title: T("Lecture"), icon: "play.fill", filled: true) {
                                    model.player.playContext(info.uri, shuffle: false)
                                }
                                PillButton(title: T("Aléatoire"), icon: "shuffle") {
                                    model.player.playContext(info.uri, shuffle: true)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(20)
                }
                .frame(height: 230)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                if let bio {
                    Text(bio)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(6)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if loading && tracks.isEmpty {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity)
                }

                if !tracks.isEmpty {
                    SectionTitle(T("Titres populaires"))
                    VStack(spacing: 2) {
                        ForEach(Array(tracks.enumerated()), id: \.offset) { i, track in
                            TrackRow(track: track, number: i + 1) {
                                model.player.play(uri: track.uri, inContext: track.album?.uri)
                            }
                        }
                    }
                }

                if !albums.isEmpty {
                    SectionTitle(T("Albums et singles"))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 14)],
                              alignment: .leading, spacing: 16) {
                        ForEach(albums) { album in
                            AlbumCard(album: album, width: 140) { openAlbum(album) }
                        }
                    }
                }
            }
            .padding(.bottom, 12)
        }
        .task(id: artist.id) { await load() }
    }

    @MainActor private func load() async {
        loading = true
        let api = model.api
        let id = artist.id
        let name = artist.name
        let imageURL = artist.smallImageURL ?? artist.largeImageURL
        let fullTask = Task { try? await api.artist(id: id) }
        let tracksTask = Task { (try? await api.artistTracks(name: name, id: id)) ?? [] }
        let albumsTask = Task { (try? await api.artistAlbums(id: id)) ?? [] }
        let bioTask = Task { await Wikipedia.bio(for: name) }
        let tintTask = Task.detached { () -> NSColor? in
            guard let imageURL, let (data, _) = try? await URLSession.shared.data(from: imageURL) else { return nil }
            return ArtworkProcessing.colorsOnly(data).first
        }

        let f = await fullTask.value
        let t = await tracksTask.value
        let a = await albumsTask.value
        let b = await bioTask.value
        let c = await tintTask.value
        withAnimation(.easeOut(duration: 0.25)) {
            full = f
            tracks = t
            albums = a
            bio = b
            if let c { tint = Color(nsColor: c) }
            loading = false
        }
    }
}

// MARK: - Page album

struct AlbumPage: View {
    @Environment(AppModel.self) var model
    let album: SAlbum
    @State var full: SAlbumFull?
    @State var tint: Color?

    var body: some View {
        let accent = tint ?? model.palette[0]
        let tracks = full?.trackList ?? []
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .bottom, spacing: 18) {
                    RemoteImage(url: album.mediumImageURL, corner: 12)
                        .frame(width: 180, height: 180)
                        .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
                    VStack(alignment: .leading, spacing: 8) {
                        Text((album.album_type ?? T("album")).uppercased())
                            .font(.system(size: 10, weight: .bold)).tracking(1.5).opacity(0.75)
                        Text(verbatim: album.name)
                            .font(.system(size: 34, weight: .black).width(.condensed))
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                        Text(verbatim: [(album.artists ?? []).map(\.name).joined(separator: ", "), album.year,
                                        tracks.isEmpty ? "" : "\(tracks.count) " + T("titres")]
                                .filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 12, weight: .medium)).opacity(0.85)
                        HStack(spacing: 8) {
                            PillButton(title: T("Lecture"), icon: "play.fill", filled: true) {
                                model.player.playContext(album.uri, shuffle: false)
                            }
                            PillButton(title: T("Aléatoire"), icon: "shuffle") {
                                model.player.playContext(album.uri, shuffle: true)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(20)
                .background(
                    LinearGradient(colors: [accent.opacity(0.85), accent.opacity(0.2)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                if full == nil {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity)
                }

                VStack(spacing: 2) {
                    ForEach(Array(tracks.enumerated()), id: \.offset) { i, track in
                        TrackRow(track: track, number: i + 1, showArtwork: false) {
                            model.player.play(uri: track.uri, inContext: album.uri)
                        }
                    }
                }
            }
            .padding(.bottom, 12)
        }
        .task(id: album.id) {
            let api = model.api
            let id = album.id
            let imageURL = album.smallImageURL
            async let colorTask: NSColor? = Self.color(from: imageURL)
            let loaded = try? await api.album(id: id)
            let c = await colorTask
            withAnimation(.easeOut(duration: 0.25)) {
                full = loaded ?? nil
                if let c { tint = Color(nsColor: c) }
            }
        }
    }

    private static func color(from url: URL?) async -> NSColor? {
        guard let url, let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return ArtworkProcessing.colorsOnly(data).first
    }
}
