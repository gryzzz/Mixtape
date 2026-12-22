using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Threading.Tasks;

namespace Mixtape.Core
{
    // ── Modèles simples ─────────────────────────────────────────────

    public sealed class SArtist
    {
        public string Id, Name, Uri, ImageUrl;
        public List<string> Genres = new List<string>();
    }

    public sealed class SAlbum
    {
        public string Id, Name, Uri, ImageUrl, Year, Type, Artists;
    }

    public sealed class STrack
    {
        public string Id, Name, Uri, Artists, AlbumUri, ImageUrl;
        public double Duration;
        public string DurationText => $"{(int)Duration / 60}:{(int)Duration % 60:00}";
    }

    public sealed class SPlaylist
    {
        public string Id, Name, Uri, ImageUrl, Owner;
    }

    public sealed class SearchResults
    {
        public List<STrack> Tracks = new List<STrack>();
        public List<SArtist> Artists = new List<SArtist>();
        public List<SAlbum> Albums = new List<SAlbum>();
    }

    /// <summary>Réponse 429 : Spotify indique combien de temps attendre (en-tête Retry-After, en secondes).</summary>
    public static class RateLimit
    {
        public static int Seconds(string header) =>
            int.TryParse((header ?? "").Trim(), out var n) ? Math.Min(Math.Max(n, 1), 24 * 3600) : 30;

        public static string Label(int seconds) =>
            seconds < 60 ? Math.Max(1, seconds) + " s"
            : seconds < 3600 ? (seconds + 59) / 60 + " min"
            : (seconds + 3599) / 3600 + " h";
    }

    /// <summary>« Titres likés » : mots qui les appellent dans la recherche, et page des likes des services web.</summary>
    public static class LikedSongs
    {
        private static readonly string[] Exact = { "like", "liked", "likes", "favoris", "favorites", "favourites", "favorieten" };
        private static readonly string[] Starts =
        {
            "titres lik", "titre lik", "mes lik", "musiques lik", "liked s", "my lik", "gelikete", "coup de c", "coups de c",
            "mes favoris", "titres favoris", "favorite s", "favourite s",
        };

        /// <summary>Les mêmes mots que sur Mac (« Like a Prayer » reste une recherche normale).</summary>
        public static bool Matches(string query)
        {
            var q = (query ?? "").Trim().ToLowerInvariant();
            return Exact.Contains(q) || Starts.Any(w => q.StartsWith(w, StringComparison.Ordinal));
        }

        /// <summary>Page des likes du service en cours (null : pas de page connue).</summary>
        public static string PageUrl(string sourceKey) => sourceKey switch
        {
            "youtubemusic" => "https://music.youtube.com/playlist?list=LM",
            "soundcloud" => "https://soundcloud.com/you/likes",
            "tidal" => "https://listen.tidal.com/my-collection/tracks",
            _ => null,
        };
    }

    public sealed class SpotifyException : Exception
    {
        public int Status;
        public SpotifyException(int status, string message) : base(message) { Status = status; }
    }

    /// <summary>
    /// API Web de Spotify avec connexion PKCE (pas de mot de passe ni de secret dans l'app).
    /// Sert à la recherche, aux playlists et à « Ajouter à la file ».
    /// </summary>
    public sealed class SpotifyApi
    {
        public const int Port = 8898;
        public const string RedirectUri = "http://127.0.0.1:8898/callback";
        public const string Scopes = "user-read-playback-state user-read-currently-playing user-modify-playback-state playlist-read-private playlist-read-collaborative user-library-read user-library-modify";

        private static readonly HttpClient Http = new HttpClient { Timeout = TimeSpan.FromSeconds(15) };
        private string _accessToken;
        private DateTime _pausedUntil = DateTime.MinValue;

        /// <summary>Secondes à attendre avant la prochaine demande (0 = la voie est libre).</summary>
        public int WaitSeconds => Math.Max(0, (int)Math.Ceiling((_pausedUntil - DateTime.UtcNow).TotalSeconds));
        private DateTime _expiry = DateTime.MinValue;
        private TcpListener _listener;
        // Un seul renouvellement du jeton à la fois : deux demandes simultanées avec le même
        // jeton de renouvellement peuvent faire refuser la seconde (et déconnecter Spotify)
        private Task _refreshing;

        public event Action StatusChanged;
        public string Status { get; private set; }
        public bool IsConnecting { get; private set; }

        private Settings S => Settings.Current;
        public bool IsConnected => !string.IsNullOrEmpty(S.SpotifyRefreshToken);
        public bool HasAllPermissions =>
            Scopes.Split(' ').All(s => (S.SpotifyScopes ?? "").Split(' ').Contains(s));

        private void SetStatus(string text)
        {
            Status = text;
            StatusChanged?.Invoke();
        }

        // ── Connexion ───────────────────────────────────────────────

        public async void Connect()
        {
            var clientId = (S.SpotifyClientId ?? "").Trim();
            if (clientId.Length == 0)
            {
                SetStatus(L.T("Colle d'abord ton Client ID."));
                return;
            }
            S.SpotifyClientId = clientId;
            S.Save();

            _userId = null;   // c'est peut-être un autre compte
            var verifier = RandomString(64);
            var state = RandomString(16);
            string challenge;
            using (var sha = SHA256.Create())
                challenge = Base64Url(sha.ComputeHash(Encoding.ASCII.GetBytes(verifier)));

            TcpListener listener;
            try
            {
                _listener?.Stop();
                listener = new TcpListener(IPAddress.Loopback, Port);
                listener.Start();
                _listener = listener;
            }
            catch (Exception e)
            {
                SetStatus(L.T("Impossible d'ouvrir le port 8898 : ") + e.Message);
                return;
            }

            var url = "https://accounts.spotify.com/authorize?" + Form(new Dictionary<string, string>
            {
                ["client_id"] = clientId,
                ["response_type"] = "code",
                ["redirect_uri"] = RedirectUri,
                ["code_challenge_method"] = "S256",
                ["code_challenge"] = challenge,
                ["scope"] = Scopes,
                ["state"] = state,
            });
            IsConnecting = true;
            SetStatus(L.T("Valide la connexion dans ton navigateur…"));
            OpenUrl(url);

            try
            {
                var (code, gotState, error) = await WaitForCallback(listener);
                if (error != null)
                {
                    SetStatus(error == "access_denied" ? L.T("Connexion refusée.") : "Spotify : " + error);
                    return;
                }
                if (code == null || gotState != state)
                {
                    SetStatus(L.T("Réponse de connexion invalide, réessaie."));
                    return;
                }
                await TokenRequest(new Dictionary<string, string>
                {
                    ["grant_type"] = "authorization_code",
                    ["code"] = code,
                    ["redirect_uri"] = RedirectUri,
                    ["client_id"] = clientId,
                    ["code_verifier"] = verifier,
                });
                SetStatus(L.T("Connecté à Spotify ✓"));
            }
            catch (Exception e)
            {
                // Une nouvelle tentative a remplacé celle-ci : on ne touche pas à son état
                if (_listener != listener) return;
                SetStatus(L.T("Échec de la connexion : ") + e.Message);
            }
            finally
            {
                try { listener.Stop(); } catch { }
                if (_listener == listener)
                {
                    IsConnecting = false;
                    _listener = null;
                    StatusChanged?.Invoke();
                }
            }
        }

        public void Disconnect()
        {
            S.SpotifyRefreshToken = "";
            S.SpotifyScopes = "";
            S.PendingLikes?.Clear();   // jamais envoyés à un autre compte
            S.Save();
            _accessToken = null;
            _userId = null;
            SetStatus(L.T("Déconnecté."));
        }

        private static async Task<(string code, string state, string error)> WaitForCallback(TcpListener listener)
        {
            while (true)
            {
                using var client = await listener.AcceptTcpClientAsync();
                using var stream = client.GetStream();
                var buffer = new byte[16384];
                int n = await stream.ReadAsync(buffer, 0, buffer.Length);
                var request = Encoding.UTF8.GetString(buffer, 0, n);
                var firstLine = request.Split(new[] { "\r\n" }, StringSplitOptions.None)[0];
                var parts = firstLine.Split(' ');
                var path = parts.Length >= 2 ? parts[1] : "/";
                bool isCallback = path.StartsWith("/callback");

                string code = null, state = null, error = null;
                if (isCallback)
                {
                    var q = path.Contains('?') ? path.Substring(path.IndexOf('?') + 1) : "";
                    foreach (var pair in q.Split('&'))
                    {
                        var kv = pair.Split(new[] { '=' }, 2);
                        if (kv.Length != 2) continue;
                        var v = WebUtility.UrlDecode(kv[1]);
                        if (kv[0] == "code") code = v;
                        else if (kv[0] == "state") state = v;
                        else if (kv[0] == "error") error = v;
                    }
                }

                bool ok = isCallback && code != null;
                var body = "<!doctype html><html><head><meta charset=\"utf-8\"><title>Mixtape</title></head>" +
                           "<body style=\"background:#0b0b0f;color:#fff;font-family:Segoe UI,sans-serif;display:flex;align-items:center;justify-content:center;height:100vh;margin:0\">" +
                           "<div style=\"text-align:center\"><div style=\"font-size:64px\">" + (ok ? "🎧" : "⚠️") + "</div><h1>" +
                           (ok ? L.T("Connecté !") : L.T("Connexion non terminée")) + "</h1><p style=\"opacity:.7\">" +
                           (ok ? L.T("Tu peux fermer cet onglet et retourner dans Mixtape.") : L.T("Retourne dans Mixtape et réessaie.")) +
                           "</p></div></body></html>";
                var bytes = Encoding.UTF8.GetBytes(body);
                var header = Encoding.ASCII.GetBytes(
                    $"HTTP/1.1 {(isCallback ? "200 OK" : "404 Not Found")}\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: {bytes.Length}\r\nConnection: close\r\n\r\n");
                await stream.WriteAsync(header, 0, header.Length);
                await stream.WriteAsync(bytes, 0, bytes.Length);

                if (isCallback) return (code, state, error);
            }
        }

        private async Task TokenRequest(Dictionary<string, string> form)
        {
            var content = new StringContent(Form(form), Encoding.UTF8, "application/x-www-form-urlencoded");
            using var resp = await Http.PostAsync("https://accounts.spotify.com/api/token", content);
            var text = await resp.Content.ReadAsStringAsync();
            if (!resp.IsSuccessStatusCode) throw new SpotifyException((int)resp.StatusCode, text);
            using var doc = JsonDocument.Parse(text);
            var root = doc.RootElement;
            _accessToken = root.GetProperty("access_token").GetString();
            _expiry = DateTime.UtcNow.AddSeconds(root.GetProperty("expires_in").GetInt32() - 60);
            if (root.TryGetProperty("refresh_token", out var r) && r.ValueKind == JsonValueKind.String)
                S.SpotifyRefreshToken = r.GetString();
            if (root.TryGetProperty("scope", out var sc) && sc.ValueKind == JsonValueKind.String)
                S.SpotifyScopes = sc.GetString();
            S.Save();
        }

        private async Task<string> ValidToken()
        {
            if (_accessToken != null && _expiry > DateTime.UtcNow) return _accessToken;
            if (!IsConnected) throw new SpotifyException(401, L.T("Spotify n'est pas connecté."));
            var task = _refreshing ??= RefreshToken();
            try { await task; }
            finally { if (_refreshing == task) _refreshing = null; }
            return _accessToken;
        }

        private async Task RefreshToken()
        {
            try
            {
                await TokenRequest(new Dictionary<string, string>
                {
                    ["grant_type"] = "refresh_token",
                    ["refresh_token"] = S.SpotifyRefreshToken,
                    ["client_id"] = S.SpotifyClientId,
                });
            }
            catch (SpotifyException e) when (e.Status == 400 || e.Status == 401)
            {
                S.SpotifyRefreshToken = "";
                S.Save();
                SetStatus(L.T("Session Spotify expirée, reconnecte-toi."));
                throw;
            }
        }

        private async Task<JsonDocument> Send(HttpMethod method, string path, string jsonBody = null)
        {
            for (int attempt = 0; attempt < 2; attempt++)
            {
                // Spotify a dit stop : plus aucune demande avant la fin de l'attente
                if (WaitSeconds > 0)
                    throw new SpotifyException(429, L.T("Spotify limite les demandes, réessaie dans ") + RateLimit.Label(WaitSeconds));
                var token = await ValidToken();
                using var req = new HttpRequestMessage(method, "https://api.spotify.com/v1" + path);
                req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
                if (jsonBody != null) req.Content = new StringContent(jsonBody, Encoding.UTF8, "application/json");
                else if (method != HttpMethod.Get) req.Content = new StringContent("");
                using var resp = await Http.SendAsync(req);
                int code = (int)resp.StatusCode;
                if (code == 401 && attempt == 0) { _accessToken = null; continue; }
                if (code == 429)
                {
                    int wait = RateLimit.Seconds(resp.Headers.TryGetValues("Retry-After", out var h) ? h.FirstOrDefault() : null);
                    _pausedUntil = DateTime.UtcNow.AddSeconds(wait);
                    throw new SpotifyException(429, L.T("Spotify limite les demandes, réessaie dans ") + RateLimit.Label(wait));
                }
                var text = await resp.Content.ReadAsStringAsync();
                if (code < 200 || code >= 300)
                {
                    var msg = code == 403 ? L.T("Spotify refuse l'accès (403). Ton compte doit être Premium et autorisé.")
                            : code == 404 && path.StartsWith("/me/player") ? L.T("Ouvre Spotify sur ce PC, puis réessaie.")
                            : "Spotify " + code;
                    throw new SpotifyException(code, msg);
                }
                if (string.IsNullOrWhiteSpace(text)) return null;
                return JsonDocument.Parse(text);
            }
            return null;
        }

        // ── Recherche et lecture ────────────────────────────────────

        public async Task<SearchResults> Search(string text)
        {
            using var doc = await Send(HttpMethod.Get, "/search?type=artist,track,album&limit=8&q=" + Uri.EscapeDataString(text));
            var res = new SearchResults();
            if (doc == null) return res;
            var root = doc.RootElement;
            if (root.TryGetProperty("tracks", out var t)) res.Tracks = Items(t).Select(ParseTrack).Where(x => x != null).ToList();
            if (root.TryGetProperty("artists", out var a)) res.Artists = Items(a).Select(ParseArtist).Where(x => x != null).ToList();
            if (root.TryGetProperty("albums", out var al)) res.Albums = Items(al).Select(ParseAlbum).Where(x => x != null).ToList();
            return res;
        }

        public async Task<SArtist> Artist(string id)
        {
            using var doc = await Send(HttpMethod.Get, "/artists/" + id);
            return doc == null ? null : ParseArtist(doc.RootElement);
        }

        /// <summary>Spotify a retiré « top titres » : on cherche les titres de l'artiste.</summary>
        public async Task<List<STrack>> ArtistTracks(SArtist artist)
        {
            var q = "artist:\"" + artist.Name.Replace("\"", "") + "\"";
            using var doc = await Send(HttpMethod.Get, "/search?type=track&limit=10&q=" + Uri.EscapeDataString(q));
            if (doc == null || !doc.RootElement.TryGetProperty("tracks", out var t)) return new List<STrack>();
            return Items(t).Select(ParseTrack).Where(x => x != null).ToList();
        }

        public async Task<List<SAlbum>> ArtistAlbums(string id)
        {
            using var doc = await Send(HttpMethod.Get, "/artists/" + id + "/albums?include_groups=album,single&limit=10");
            return doc == null ? new List<SAlbum>() : Items(doc.RootElement).Select(ParseAlbum).Where(x => x != null).ToList();
        }

        public async Task<List<STrack>> AlbumTracks(SAlbum album)
        {
            using var doc = await Send(HttpMethod.Get, "/albums/" + album.Id);
            if (doc == null || !doc.RootElement.TryGetProperty("tracks", out var t)) return new List<STrack>();
            return Items(t).Select(e =>
            {
                var tr = ParseTrack(e);
                if (tr != null) { tr.AlbumUri = album.Uri; tr.ImageUrl = album.ImageUrl; }
                return tr;
            }).Where(x => x != null).ToList();
        }

        public async Task<List<SPlaylist>> MyPlaylists()
        {
            using var doc = await Send(HttpMethod.Get, "/me/playlists?limit=20");
            if (doc == null) return new List<SPlaylist>();
            return Items(doc.RootElement).Select(e =>
            {
                try
                {
                    return new SPlaylist
                    {
                        Id = e.GetProperty("id").GetString(),
                        Name = e.GetProperty("name").GetString(),
                        Uri = e.GetProperty("uri").GetString(),
                        ImageUrl = PickImage(e, 200),
                        Owner = e.TryGetProperty("owner", out var o) && o.TryGetProperty("display_name", out var dn) && dn.ValueKind == JsonValueKind.String ? dn.GetString() : "",
                    };
                }
                catch { return null; }
            }).Where(x => x != null).ToList();
        }

        public Task AddToQueue(string uri) =>
            Send(HttpMethod.Post, "/me/player/queue?uri=" + Uri.EscapeDataString(uri));

        /// <summary>Lit un titre (dans son album si possible) ou une playlist / un album / un artiste.</summary>
        public Task Play(string uri, string contextUri = null)
        {
            string body;
            if (uri.StartsWith("spotify:track:") && contextUri != null)
                body = JsonSerializer.Serialize(new { context_uri = contextUri, offset = new { uri } });
            else if (uri.Length == 0 && contextUri != null)
                body = JsonSerializer.Serialize(new { context_uri = contextUri });
            else if (uri.StartsWith("spotify:track:"))
                body = JsonSerializer.Serialize(new { uris = new[] { uri } });
            else
                body = JsonSerializer.Serialize(new { context_uri = uri });
            return Send(HttpMethod.Put, "/me/player/play", body);
        }

        // ── Titres likés (endpoint « bibliothèque » de 2026) ─────────

        /// <summary>Lien spotify:track:… du titre en cours et son nom (Windows ne le donne pas).</summary>
        public async Task<(string uri, string name)?> CurrentTrack()
        {
            using var doc = await Send(HttpMethod.Get, "/me/player/currently-playing");
            if (doc == null) return null;
            if (!doc.RootElement.TryGetProperty("item", out var item) || item.ValueKind != JsonValueKind.Object) return null;
            var uri = item.TryGetProperty("uri", out var u) ? u.GetString() : null;
            var name = item.TryGetProperty("name", out var n) ? n.GetString() : "";
            if (uri == null || !uri.StartsWith("spotify:track:")) return null;
            return (uri, name);
        }

        public async Task<bool> IsSaved(string uri)
        {
            using var doc = await Send(HttpMethod.Get, "/me/library/contains?uris=" + Uri.EscapeDataString(uri));
            if (doc == null || doc.RootElement.ValueKind != JsonValueKind.Array || doc.RootElement.GetArrayLength() == 0) return false;
            return doc.RootElement[0].ValueKind == JsonValueKind.True;
        }

        /// <summary>Les titres likés, du plus récent au plus ancien (50 par demande).</summary>
        public async Task<List<STrack>> LikedTracks(int offset = 0) => (await LikedPage(offset)).tracks;

        public const int LikedPageSize = 50;

        /// <summary>Une page de titres likés, et s'il en reste après.</summary>
        public async Task<(List<STrack> tracks, bool more)> LikedPage(int offset)
        {
            using var doc = await Send(HttpMethod.Get, "/me/tracks?limit=" + LikedPageSize + "&offset=" + offset);
            return doc == null ? (new List<STrack>(), false) : ParseLikedPage(doc.RootElement);
        }

        public static (List<STrack> tracks, bool more) ParseLikedPage(JsonElement root)
        {
            var tracks = Items(root)
                .Select(e => e.TryGetProperty("track", out var t) && t.ValueKind == JsonValueKind.Object ? ParseTrack(t) : null)
                .Where(x => x != null).ToList();
            bool more = root.TryGetProperty("next", out var next) && next.ValueKind == JsonValueKind.String;
            return (tracks, more);
        }

        /// <summary>Les prochains titres de la file d'attente.</summary>
        public async Task<List<STrack>> Queue(int max)
        {
            using var doc = await Send(HttpMethod.Get, "/me/player/queue");
            return doc == null ? new List<STrack>() : ParseQueue(doc.RootElement, max);
        }

        /// <summary>File vide : Spotify répète le titre en cours, on ne montre alors rien.</summary>
        public static List<STrack> ParseQueue(JsonElement root, int max)
        {
            if (!root.TryGetProperty("queue", out var queue) || queue.ValueKind != JsonValueKind.Array) return new List<STrack>();
            var tracks = queue.EnumerateArray().Where(e => e.ValueKind == JsonValueKind.Object)
                .Select(ParseTrack).Where(t => t != null).ToList();
            var current = root.TryGetProperty("currently_playing", out var c) && c.ValueKind == JsonValueKind.Object ? ParseTrack(c)?.Uri : null;
            if (tracks.All(t => t.Uri == current)) return new List<STrack>();
            return tracks.Take(max).ToList();
        }

        private string _userId;

        private async Task<string> UserId()
        {
            if (_userId != null) return _userId;
            using var doc = await Send(HttpMethod.Get, "/me");
            if (doc != null && doc.RootElement.TryGetProperty("id", out var id) && id.ValueKind == JsonValueKind.String)
                _userId = id.GetString();
            return _userId;
        }

        /// <summary>
        /// Lance les titres likés, à partir de `fromUri` si donné. Si Spotify refuse la collection
        /// entière, on envoie les 100 derniers titres.
        /// </summary>
        public async Task PlayLiked(string fromUri = null, bool shuffle = false)
        {
            if (shuffle) await SetShuffle(true);
            try
            {
                var id = await UserId();
                if (!string.IsNullOrEmpty(id))
                {
                    await Play(fromUri ?? "", "spotify:user:" + Uri.EscapeDataString(id) + ":collection");
                    return;
                }
            }
            catch (SpotifyException e) when (e.Status == 400 || e.Status == 403 || e.Status == 404) { }

            var uris = (await LikedTracks()).Select(t => t.Uri).ToList();
            if (uris.Count >= 40) uris.AddRange((await LikedTracks(50)).Select(t => t.Uri));
            if (fromUri != null)
            {
                int start = uris.IndexOf(fromUri);
                uris = start >= 0 ? uris.Skip(start).ToList() : new List<string> { fromUri };
            }
            if (uris.Count == 0) throw new SpotifyException(0, L.T("Tu n'as pas encore de titres likés."));
            await Send(HttpMethod.Put, "/me/player/play", JsonSerializer.Serialize(new { uris }));
        }

        public Task SetSaved(string uri, bool saved) =>
            Send(saved ? HttpMethod.Put : HttpMethod.Delete, "/me/library?uris=" + Uri.EscapeDataString(uri));

        public Task SetShuffle(bool on) => Send(HttpMethod.Put, "/me/player/shuffle?state=" + (on ? "true" : "false"));

        public async Task<(double position, bool playing)?> PlayerState()
        {
            using var doc = await Send(HttpMethod.Get, "/me/player");
            if (doc == null) return null;
            var root = doc.RootElement;
            if (!root.TryGetProperty("progress_ms", out var p) || p.ValueKind != JsonValueKind.Number) return null;
            bool playing = root.TryGetProperty("is_playing", out var ip) && ip.ValueKind == JsonValueKind.True;
            return (p.GetDouble() / 1000.0, playing);
        }

        /// <summary>Position, lecture en cours et nom du titre (pour vérifier qu'on parle du même morceau).</summary>
        public async Task<(double position, bool playing, string name)?> PlayerStateWithName()
        {
            using var doc = await Send(HttpMethod.Get, "/me/player");
            if (doc == null) return null;
            var root = doc.RootElement;
            if (!root.TryGetProperty("progress_ms", out var p) || p.ValueKind != JsonValueKind.Number) return null;
            bool playing = root.TryGetProperty("is_playing", out var ip) && ip.ValueKind == JsonValueKind.True;
            string name = "";
            if (root.TryGetProperty("item", out var item) && item.ValueKind == JsonValueKind.Object
                && item.TryGetProperty("name", out var n) && n.ValueKind == JsonValueKind.String)
                name = n.GetString();
            return (p.GetDouble() / 1000.0, playing, name);
        }

        // ── Lecture du JSON ─────────────────────────────────────────

        private static IEnumerable<JsonElement> Items(JsonElement page) =>
            page.TryGetProperty("items", out var items) && items.ValueKind == JsonValueKind.Array
                ? items.EnumerateArray().Where(i => i.ValueKind == JsonValueKind.Object).ToList()
                : new List<JsonElement>();

        private static string PickImage(JsonElement e, int minWidth)
        {
            if (!e.TryGetProperty("images", out var imgs) || imgs.ValueKind != JsonValueKind.Array) return null;
            var list = imgs.EnumerateArray()
                .Select(i => (url: i.TryGetProperty("url", out var u) ? u.GetString() : null,
                              w: i.TryGetProperty("width", out var w) && w.ValueKind == JsonValueKind.Number ? w.GetInt32() : 0))
                .Where(i => i.url != null).OrderBy(i => i.w).ToList();
            if (list.Count == 0) return null;
            return (list.FirstOrDefault(i => i.w >= minWidth).url) ?? list.Last().url;
        }

        private static string Names(JsonElement e) =>
            e.TryGetProperty("artists", out var a) && a.ValueKind == JsonValueKind.Array
                ? string.Join(", ", a.EnumerateArray().Select(x => x.TryGetProperty("name", out var n) ? n.GetString() : ""))
                : "";

        private static STrack ParseTrack(JsonElement e)
        {
            try
            {
                if (!e.TryGetProperty("id", out var id) || id.ValueKind != JsonValueKind.String) return null;
                var t = new STrack
                {
                    Id = id.GetString(),
                    Name = e.GetProperty("name").GetString(),
                    Uri = e.GetProperty("uri").GetString(),
                    Duration = e.GetProperty("duration_ms").GetDouble() / 1000.0,
                    Artists = Names(e),
                };
                if (e.TryGetProperty("album", out var al) && al.ValueKind == JsonValueKind.Object)
                {
                    t.AlbumUri = al.TryGetProperty("uri", out var u) ? u.GetString() : null;
                    t.ImageUrl = PickImage(al, 64);
                }
                return t;
            }
            catch { return null; }
        }

        private static SArtist ParseArtist(JsonElement e)
        {
            try
            {
                var a = new SArtist
                {
                    Id = e.GetProperty("id").GetString(),
                    Name = e.GetProperty("name").GetString(),
                    Uri = e.GetProperty("uri").GetString(),
                    ImageUrl = PickImage(e, 300),
                };
                if (e.TryGetProperty("genres", out var g) && g.ValueKind == JsonValueKind.Array)
                    a.Genres = g.EnumerateArray().Select(x => x.GetString()).Where(x => x != null).ToList();
                return a;
            }
            catch { return null; }
        }

        private static SAlbum ParseAlbum(JsonElement e)
        {
            try
            {
                var date = e.TryGetProperty("release_date", out var d) && d.ValueKind == JsonValueKind.String ? d.GetString() : "";
                return new SAlbum
                {
                    Id = e.GetProperty("id").GetString(),
                    Name = e.GetProperty("name").GetString(),
                    Uri = e.GetProperty("uri").GetString(),
                    ImageUrl = PickImage(e, 300),
                    Year = date.Length >= 4 ? date.Substring(0, 4) : "",
                    Type = e.TryGetProperty("album_type", out var t) && t.ValueKind == JsonValueKind.String ? t.GetString() : "album",
                    Artists = Names(e),
                };
            }
            catch { return null; }
        }

        // ── Utilitaires ─────────────────────────────────────────────

        public static void OpenUrl(string url)
        {
            try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); } catch { }
        }

        private static string RandomString(int length)
        {
            const string chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~";
            var bytes = RandomNumberGenerator.GetBytes(length);
            return new string(bytes.Select(b => chars[b % chars.Length]).ToArray());
        }

        private static string Base64Url(byte[] data) =>
            Convert.ToBase64String(data).Replace('+', '-').Replace('/', '_').TrimEnd('=');

        private static string Form(Dictionary<string, string> values) =>
            string.Join("&", values.Select(kv => Uri.EscapeDataString(kv.Key) + "=" + Uri.EscapeDataString(kv.Value ?? "")));
    }
}
