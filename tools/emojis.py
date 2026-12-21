"""
Liste des mots qui font jaillir un emoji avec les paroles (FR / EN / NL).
Génère mac/Sources/Shared/EmojiWords.swift et windows/Mixtape/Core/EmojiWords.cs.
Les mots sont écrits en minuscules et sans accents.
Lancer :  python3 tools/emojis.py            (régénère les listes)
          python3 tools/emojis.py --images   (télécharge aussi les images Twemoji pour Windows)
Images : Twemoji (https://github.com/jdecked/twemoji), licence CC-BY 4.0.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

GROUPS = {
    "❤️": "cœur amour aime aimer love lover liefde hou houden coeur heart hart cheri cherie baby bebe darling",
    "💔": "brise broken heartbreak kapot larmes tears tranen pleure pleurer cry crying huilen",
    "🔥": "feu fire flamme flame flames brule bruler burn burning vuur hot chaud heet",
    "💸": "argent money cash oseille thune billets dollars euros geld paper bands",
    "💰": "riche rich rijk millions million millionaire fortune",
    "💎": "diamant diamond diamonds ice bling",
    "👑": "roi king koning reine queen koningin couronne crown boss",
    "🌙": "nuit night nacht lune moon maan minuit midnight",
    "☀️": "soleil sun zon sunshine ete summer zomer",
    "⭐": "etoile star stars ster sterren",
    "🌧️": "pluie rain regen orage storm",
    "❄️": "froid cold koud neige snow sneeuw hiver winter",
    "🌊": "mer sea zee ocean wave waves",
    "🚗": "voiture auto bolide whip",
    "🏎️": "vitesse speed fast vite snel",
    "✈️": "avion plane vliegtuig vol fly flying vliegen",
    "🚀": "fusee rocket espace space ruimte",
    "🎵": "musique music muziek chanson song lied melodie melody",
    "🎤": "micro mic rap rapper flow",
    "🕺": "danse danser dance dancing dansen",
    "🎉": "fete party feest celebrate",
    "🍾": "champagne bouteille bottle fles",
    "🥂": "cheers sante proost toast",
    "😈": "diable devil duivel demon",
    "😇": "ange angel engel paradis paradise heaven ciel hemel",
    "🙏": "dieu god prie pray priere bidden",
    "💀": "mort dead dood death mourir sterven",
    "🔫": "gun flingue arme",
    "💋": "bisou kiss kus bouche lips",
    "🌹": "rose roses fleur flower bloem",
    "🧠": "cerveau brain mind",
    "⏰": "horloge clock minuit chrono",
    "🏙️": "ville city stad rue street straat quartier hood",
    "🏠": "maison home huis thuis",
    "👻": "fantome ghost spook",
    "😭": "triste sad verdrietig",
    "😂": "rire laugh lachen mdr lol",
    "😎": "cool style swag drip",
    "💪": "force strong sterk",
    "⚡": "eclair lightning electrique electric energie energy",
    "🌍": "monde world wereld terre earth",
    "🔑": "cle key sleutel",
    "🎮": "jeu game spel",
    "🍀": "chance luck geluk",
    "🖤": "noir black zwart sombre dark",
    "💤": "dormir sleep slapen reve dream droom",
    "🏆": "gagner win winner winnen champion victoire",
    "🎯": "objectif goal doel",
    "🐍": "serpent snake slang traitre",
    "🐺": "loup wolf meute pack",
    "🦁": "lion leeuw",
    "🕊️": "paix peace vrede libre free vrij",
    "🥶": "glace frozen",
}

# ── Rap français, argot (et un peu de rap anglais / néerlandais) ──
RAP = {
    "💸": "moula biff bif thunes maille lovés loves kichta liasse liasses billet flouze fric pognon tune benef racks doekoe poen",
    "🏎️": "lambo lamborghini ferrari porsche bolide gamos mclaren",
    "🚘": "gova bentley mercedes merco audi bmw range waggie",
    "🏍️": "becane moto tmax bike kawasaki yamaha",
    "🚨": "keuf keufs condé conde flic flics schmitt police politie gyrophare sirene",
    "⛓️": "zonzon taule cellule mitard prison chaine chaines chains",
    "🔒": "menottes enferme",
    "🏚️": "bendo binks trap hall",
    "🏙️": "tieks bloc cite teci",
    "🤝": "frerot frero frérot khey kho poto potes reuf frere frangin bro brother broer mattie gang equipe team",
    "👪": "mif famille family familie",
    "👩‍👦": "daronne maman mama mere mother moeder",
    "👨": "daron pere father vader",
    "⛏️": "charbon charbonne charbonner grind hustle",
    "💼": "taff taffer bosser boulot travail werk business",
    "🌿": "beuh weed zeb joint spliff",
    "💨": "fumee fume smoke rook",
    "🔫": "glock kalash kalashnikov calibre shooter",
    "😤": "seum rage haine hate haat nerveux",
    "😩": "hess galere galère",
    "😍": "belle jolie mignonne beaute bae shawty",
    "👟": "baskets sneakers nike jordan requin",
    "👜": "gucci prada vuitton dior chanel",
    "🎙️": "studio freestyle couplet refrain",
    "💿": "album disque platine certif",
    "⚔️": "guerre war oorlog bataille combat",
    "👊": "bagarre embrouille clash fight baston",
    "🙏": "hamdoulah hamdoullah hamdulillah inchallah bismillah",
    "🌴": "bled miami marbella palmier",
    "🏖️": "plage vacances beach",
    "🥃": "vodka whisky henny hennessy alcool",
    "🍾": "teille",
    "⌚": "rolex montre patek",
    "🩸": "sang blood bloed",
    "😱": "cauchemar nightmare",
    "👶": "gosse gamin gamins enfant enfants kid kids",
    "⚽": "foot football ballon psg",
    "🗼": "paris",
    "⚓": "marseille",
    "🇧🇪": "bruxelles brussel bxl belgique",
    "🐐": "goat chevre",
    "🔌": "plug",
    "😎": "sauce",
    "📸": "insta photo snap",
    "🥀": "seul solo alone",
    }

for _e, _w in RAP.items():
    GROUPS[_e] = (GROUPS.get(_e, "") + " " + _w).strip()

# Drapeaux de tous les pays (noms FR / EN / NL et habitants), voir tools/flags.py
import flags as _flags
for _e, _w in _flags.groups().items():
    GROUPS[_e] = (GROUPS.get(_e, "") + " " + _w).strip()

# Grand lexique (tools/lexicon.py) : ne remplace jamais un mot déjà rangé plus haut
import lexicon as _lexicon
_EXTRA_GROUPS = _lexicon.LEXICON

# Mots très courants : un emoji seulement si la ligne n'a aucun mot plus fort.
WEAK = {
    "💯": "vrai real echt sah wallah wolla",
    "👋": "wesh salam yo hello",
    "👀": "yeux eyes ogen regard look kijk regarde",
    "⏰": "temps time tijd heure",
    "🧠": "tete head hoofd",
    "📱": "telephone phone telefoon bigo portable",
    "🌱": "vie life leven",
}


def key(word):
    """Même nettoyage que dans l'app : minuscules, sans accents (œ reste œ), lettres et chiffres."""
    import unicodedata
    w = unicodedata.normalize("NFD", word.lower())
    return "".join(c for c in w if not unicodedata.combining(c) and (c.isalpha() or c in "0123456789"))


def base_entries(groups=None):
    seen = {}
    items = list((groups or GROUPS).items())
    if groups is None:
        items += list(_EXTRA_GROUPS)
    for emoji, words in items:
        for w in words.split():
            w = key(w)
            if w and w not in seen:
                seen[w] = emoji
    return seen


def additions():
    """[(mot, emoji, type, langue, source)] : villes, argot des pays, indicatifs, nouveaux mots."""
    out = list(_flags.places())
    for emoji, words, lang, src in _lexicon.NEW:
        for w in words.split():
            out.append((key(w), emoji, "mot", lang, src))
    return out


_BUILT = None


def build():
    """Liste finale et lignes du récapitulatif CSV.
    Ordre : anciennes listes → nouveaux mots (sans rien écraser) → FIXES → DROP / NEVER."""
    global _BUILT
    if _BUILT:
        return _BUILT
    m = base_entries()
    rows = []
    never = {key(w) for w in _lexicon.NEVER}
    drop = {key(w): why for w, why in _lexicon.DROP.items()}
    for w, e, kind, lang, src in additions():
        if not w or w in never or w in drop:
            continue
        if w in m:
            status = "déjà présent" if m[w] == e else f"gardé {m[w]} (déjà rangé)"
        else:
            m[w] = e
            status = "ajouté"
        rows.append((w, e, kind, lang, status, src))
    for e, words, src in _lexicon.FIXES:
        for w in words.split():
            w = key(w)
            old = m.get(w)
            m[w] = e
            rows.append((w, e, "correction", "", f"avant : {old}" if old else "ajouté", src))
    for w, why in drop.items():
        if w in m:
            rows.append((w, "", "retiré", "", f"avant : {m.pop(w)}", why))
    for w in sorted(never):
        if w in m:
            rows.append((w, "", "retiré", "", f"avant : {m.pop(w)}", "mot ethnique ou insultant : jamais d'emoji"))
    _BUILT = (m, rows)
    return _BUILT


def entries(groups=None):
    if groups is not None:
        return base_entries(groups)
    return build()[0]


def weak_entries():
    strong = entries()
    weak = dict(entries(WEAK))
    for w, e in entries(_lexicon.WEAK_LEX).items():
        weak.setdefault(w, e)
    banned = set(_lexicon.NEVER) | set(_lexicon.DROP)
    return {w: e for w, e in weak.items() if w not in strong and w not in banned}


def swift(m, weak):
    body = ",\n".join(f'        "{k}": "{v}"' for k, v in sorted(m.items()))
    wbody = ",\n".join(f'        "{k}": "{v}"' for k, v in sorted(weak.items()))
    return f'''// Fichier généré par tools/emojis.py : ne pas modifier à la main.
import Foundation

/// Un emoji et l'indice du mot de la ligne qui le fait jaillir.
struct EmojiPick: Equatable, Hashable {{
    let index: Int
    let emoji: String
}}

/// Mots des paroles qui font jaillir un emoji (FR / EN / NL, rap et argot compris).
enum EmojiWords {{
    static let map: [String: String] = [
{body}
    ]

    /// Mots très courants : seulement si la ligne n'a aucun mot plus fort.
    static let weak: [String: String] = [
{wbody}
    ]

    /// Au plus deux emojis par ligne, différents l'un de l'autre.
    static let maxPerLine = 2

    private static var cache: [String: [EmojiPick]] = [:]

    /// Mots dont l'emoji a été retiré à la main (clic droit sur le bureau) : gardés dans les réglages.
    private(set) static var blocked: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "emojiBlocked") ?? [])

    /// Retire l'emoji de ce mot pour toujours (la forme normalisée est gardée).
    static func block(_ word: String) {{
        let w = normalize(word)
        guard !w.isEmpty else {{ return }}
        blocked.insert(w)
        UserDefaults.standard.set(Array(blocked).sorted(), forKey: "emojiBlocked")
        cache.removeAll()
    }}

    /// L'économiseur d'écran reçoit la liste de l'app (il n'a pas les mêmes réglages).
    static func setBlocked(_ words: [String]) {{
        let set = Set(words)
        guard set != blocked else {{ return }}
        blocked = set
        cache.removeAll()
    }}

    /// Le mot (tel qu'écrit dans la ligne) qui déclenche cet emoji.
    static func word(at index: Int, in line: String) -> String? {{
        let raw = line.split(separator: " ").map(String.init)
        guard index >= 0, index < raw.count else {{ return nil }}
        return raw[index].trimmingCharacters(in: .punctuationCharacters.union(.symbols))
    }}

    /// Les emojis de la ligne, dans l'ordre des mots qui les déclenchent.
    /// Les mots forts passent d'abord ; les mots courants complètent s'il reste de la place.
    static func picks(_ line: String) -> [EmojiPick] {{
        if let hit = cache[line] {{ return hit }}
        let words = line.split(separator: " ").map {{ normalize(String($0)) }}
        var out: [EmojiPick] = []
        collect(words, from: map, into: &out)
        if out.count < maxPerLine {{ collect(words, from: weak, into: &out) }}
        out.sort {{ $0.index < $1.index }}
        if cache.count > 400 {{ cache.removeAll() }}
        cache[line] = out
        return out
    }}

    private static func collect(_ words: [String], from table: [String: String], into out: inout [EmojiPick]) {{
        for (i, w) in words.enumerated() where w.count >= 2 && !blocked.contains(w) {{
            if out.count >= maxPerLine {{ return }}
            if out.contains(where: {{ $0.index == i }}) {{ continue }}
            var hit = table[w]
            if hit == nil, w.count > 3, w.hasSuffix("s") {{ hit = table[String(w.dropLast())] }}
            if let e = hit, !out.contains(where: {{ $0.emoji == e }}) {{
                out.append(EmojiPick(index: i, emoji: e))
            }}
        }}
    }}

    static func normalize(_ word: String) -> String {{
        var w = word.lowercased()
            .folding(options: [.diacriticInsensitive], locale: nil)
        if let cut = w.lastIndex(where: {{ $0 == "'" || $0 == "’" }}) {{
            w = String(w[w.index(after: cut)...])
        }}
        // lettres et chiffres : « +212 », « (212) » et « 212, » donnent 212
        return String(w.filter {{ $0.isLetter || ("0"..."9").contains($0) }})
    }}
}}
'''


def csharp(m, weak):
    body = ",\n".join(f'            ["{k}"] = "{v}"' for k, v in sorted(m.items()))
    wbody = ",\n".join(f'            ["{k}"] = "{v}"' for k, v in sorted(weak.items()))
    return f'''// Fichier généré par tools/emojis.py : ne pas modifier à la main.
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace Mixtape.Core
{{
    /// <summary>Mots des paroles qui font jaillir un emoji (FR / EN / NL, rap et argot compris).</summary>
    public static class EmojiWords
    {{
        public static readonly Dictionary<string, string> Map = new Dictionary<string, string>
        {{
{body}
        }};

        /// <summary>Mots très courants : seulement si la ligne n'a aucun mot plus fort.</summary>
        public static readonly Dictionary<string, string> Weak = new Dictionary<string, string>
        {{
{wbody}
        }};

        /// <summary>Au plus deux emojis par ligne, différents l'un de l'autre.</summary>
        public const int MaxPerLine = 2;

        private static readonly List<(int Index, string Emoji)> None = new List<(int, string)>();
        private static readonly Dictionary<string, List<(int Index, string Emoji)>> Cache = new Dictionary<string, List<(int, string)>>();

        /// <summary>Mots dont l'emoji a été retiré à la main (gardés dans les réglages).</summary>
        public static readonly HashSet<string> Blocked = new HashSet<string>();

        /// <summary>Retire l'emoji de ce mot pour toujours. Renvoie la forme gardée.</summary>
        public static string Block(string word)
        {{
            var w = Normalize(word);
            if (w.Length == 0) return w;
            Blocked.Add(w);
            Cache.Clear();
            return w;
        }}

        public static void SetBlocked(IEnumerable<string> words)
        {{
            Blocked.Clear();
            if (words != null) foreach (var w in words) Blocked.Add(w);
            Cache.Clear();
        }}

        /// <summary>Le mot (tel qu'écrit dans la ligne) qui déclenche l'emoji.</summary>
        public static string WordAt(int index, string line)
        {{
            var raw = (line ?? "").Split(' ', System.StringSplitOptions.RemoveEmptyEntries);
            if (index < 0 || index >= raw.Length) return null;
            return raw[index].Trim(',', '.', '!', '?', ';', ':', '(', ')', '"', '«', '»', '…');
        }}

        /// <summary>
        /// Les emojis de la ligne, dans l'ordre des mots qui les déclenchent.
        /// Les mots forts passent d'abord ; les mots courants complètent s'il reste de la place.
        /// </summary>
        public static IReadOnlyList<(int Index, string Emoji)> Picks(string line)
        {{
            if (string.IsNullOrEmpty(line)) return None;
            if (Cache.TryGetValue(line, out var hit)) return hit;
            var raw = line.Split(' ', System.StringSplitOptions.RemoveEmptyEntries);
            var words = new string[raw.Length];
            for (int i = 0; i < raw.Length; i++) words[i] = Normalize(raw[i]);
            var result = new List<(int Index, string Emoji)>();
            Collect(words, Map, result);
            if (result.Count < MaxPerLine) Collect(words, Weak, result);
            result.Sort((a, b) => a.Index.CompareTo(b.Index));
            if (Cache.Count > 400) Cache.Clear();
            Cache[line] = result;
            return result;
        }}

        private static void Collect(string[] words, Dictionary<string, string> table, List<(int Index, string Emoji)> result)
        {{
            for (int i = 0; i < words.Length && result.Count < MaxPerLine; i++)
            {{
                var w = words[i];
                if (w.Length < 2 || Blocked.Contains(w) || result.Exists(r => r.Index == i)) continue;
                if (!table.TryGetValue(w, out var e)
                    && !(w.Length > 3 && w.EndsWith("s") && table.TryGetValue(w.Substring(0, w.Length - 1), out e)))
                    continue;
                if (!result.Exists(r => r.Emoji == e)) result.Add((i, e));
            }}
        }}

        public static string Normalize(string word)
        {{
            var w = word.ToLowerInvariant();
            int cut = System.Math.Max(w.LastIndexOf('\\''), w.LastIndexOf('’'));
            if (cut >= 0) w = w.Substring(cut + 1);
            var sb = new StringBuilder();
            foreach (var c in w.Normalize(NormalizationForm.FormD))
            {{
                if (CharUnicodeInfo.GetUnicodeCategory(c) == UnicodeCategory.NonSpacingMark) continue;
                // lettres et chiffres : « +212 », « (212) » et « 212, » donnent 212
                if (char.IsLetter(c) || (c >= '0' && c <= '9')) sb.Append(c);
            }}
            return sb.ToString();
        }}
    }}
}}
'''


def twemoji_name(e):
    cps = [f"{ord(c):x}" for c in e]
    if "200d" not in cps:
        cps = [c for c in cps if c != "fe0f"]
    return "-".join(cps)


def all_emojis():
    m = entries()
    return sorted(set(m.values()) | set(weak_entries().values()))


def download_images(only_missing=False):
    import subprocess
    out = os.path.join(ROOT, "windows/Mixtape/Emoji")
    os.makedirs(out, exist_ok=True)
    for e in all_emojis():
        name = twemoji_name(e)
        if only_missing and os.path.exists(os.path.join(out, name + ".png")):
            continue
        print("  image", e, name)
        r = subprocess.run(["curl", "-sSf", "-o", os.path.join(out, name + ".png"),
                            f"https://raw.githubusercontent.com/jdecked/twemoji/main/assets/72x72/{name}.png"],
                           check=not only_missing)
        if r.returncode:
            print("  ⚠️ image introuvable (hors ligne ?) :", e, name)
    print("✓ images")


def write_csv(rows):
    """Récapitulatif (non suivi par git) : tools/out/emojis-pays.csv"""
    import csv
    out = os.path.join(ROOT, "tools/out")
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "emojis-pays.csv"), "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(["mot", "emoji", "type", "langue", "statut", "source"])
        w.writerows(rows)


if __name__ == "__main__":
    import sys
    if "--images" in sys.argv:
        download_images()
    else:
        download_images(only_missing=True)   # nouvelles images seulement
    weak = weak_entries()
    m = entries()
    with open(os.path.join(ROOT, "mac/Sources/Shared/EmojiWords.swift"), "w", encoding="utf-8") as f:
        f.write(swift(m, weak))
    with open(os.path.join(ROOT, "windows/Mixtape/Core/EmojiWords.cs"), "w", encoding="utf-8") as f:
        f.write(csharp(m, weak))
    write_csv(build()[1])
    print(f"✓ {len(m)} mots")
