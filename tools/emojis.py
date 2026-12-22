"""
Liste des mots qui font jaillir un emoji avec les paroles (FR / EN / NL).
Génère mac/Sources/Shared/EmojiWords.swift et windows/Mixtape/Core/EmojiWords.cs.
Les mots sont écrits en minuscules et sans accents.
Lancer :  python3 tools/emojis.py            (régénère les listes)
          python3 tools/emojis.py --images   (refait toutes les images pour Windows, en 160 px)
Images : Fluent Emoji 3D de Microsoft (MIT) et, pour les drapeaux, Twemoji (CC-BY 4.0).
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


# ── Mots propres à une langue (tools/words/fr.txt, en.txt, nl.txt) ──
# Établis à partir des mots officiels d'Unicode (CLDR) pour chaque emoji. Ils ne servent que si la
# ligne est reconnue dans cette langue : « car » donne 🚗 en anglais, jamais en français.
LANGS = ("en", "fr", "nl")

# Petits mots qui trahissent la langue d'une ligne (aucun ne doit exister dans les deux autres).
MARKERS = {
    "fr": "le la les il elle nous vous des une mon mes ton tes avec pour pas que qui est suis sur ai as au du dans sans comme "
          "quand moi toi et je tu ils elles mais ou cest jai ses sa notre votre leur cette ces fait",
    "en": "the you my they and of with your for that this it im dont to i all when from be can got get she he his her our "
          "been was are not have just know its youre wanna gonna cant if what how",
    "nl": "ik jij het een van niet met voor maar zijn mijn jou wij als naar ook dat deze nog heb ben wil mij jouw geen "
          "wat hoe je we de te er zo dan om op uit bij hij zij heeft hebben kan moet",
}


def markers():
    sets = {l: {key(w) for w in ws.split()} for l, ws in MARKERS.items()}
    return {l: sorted(w for w in s if not any(w in o for k, o in sets.items() if k != l)) for l, s in sets.items()}


def lang_entries(lang):
    path = os.path.join(ROOT, "tools/words", lang + ".txt")
    never = {key(w) for w in _lexicon.NEVER}
    out = {}
    if not os.path.exists(path):
        return out
    for line in open(path, encoding="utf-8"):
        if "\t" not in line or line.startswith("#"):
            continue
        emoji, words = line.rstrip("\n").split("\t", 1)
        for w in words.split():
            w = key(w)
            if len(w) >= 2 and w not in never and w not in out and emoji.strip() not in TOO_NEW:
                out[w] = emoji.strip()
    # rien à garder si la liste commune donne déjà le même emoji
    common = entries()
    return {w: e for w, e in out.items() if common.get(w) != e}


def by_emoji(lang):
    groups = {}
    for w, e in sorted(lang_entries(lang).items()):
        groups.setdefault(e, []).append(w)
    return "\n".join("            " + e + " " + " ".join(ws) for e, ws in sorted(groups.items()))


# Emojis trop récents : macOS 14 et Twemoji 15 ne savent pas les dessiner (carré vide).
TOO_NEW = set("🫩🫆🪾🫜🪉🪏🫟🫪🫈🫍🪎🛘🪊")

# ── Mouvement de chaque emoji (sinon « pop ») ──
MOTIONS = {
    "beat": "❤️ 🩷 🧡 💛 💚 💙 🩵 💜 🤍 🤎 🖤 💕 💖 💗 💓 💞 💘 💝 ❣️ 😍 🥰 😘 💋 💍",
    "flicker": "🔥 ⚡ 💥 ☀️ 🌞 ⭐ 🌟 ✨ 💫 🕯️ 💡 🎆 🌠 🧨",
    "fall": "🌧️ ☔ ❄️ ⛄ 💧 💦 😭 😢 🍂 🍁 🌸 🌨️ 🪂 🩸 💔",
    "drive": "🚗 🚘 🏎️ 🚙 🚕 🚓 🚌 🚚 🏍️ 🛵 🚲 🛴 ✈️ 🚀 🚁 🚆 🚄 🚇 ⛵ 🚤 🚢 🏃 🐎 🏇 🛹",
    "rain": "💸 💰 💵 💶 🤑 💎 🎉 🎊 🍾 🎁 🎈",
    "sway": "🌹 🌷 🌻 🌺 🥀 💐 🌴 🌊 🎵 🎶 🕺 💃 🎸 🎹 🎷 🎺 🍃 🌙 🕊️ 🦋 👋 🏖️ 🌈 😴 💤",
    "shake": "😱 😤 😡 😠 🤬 👊 💪 🚨 ⏰ 📞 🔔 🥶 😨 👻 😈 💀 🥁 🌪️ ⚔️ 📱",
}


def motions():
    used = set(all_emojis())
    return {e: m for m, es in MOTIONS.items() for e in es.split() if e in used}


def swift(m, weak):
    langs = ",\n".join(f'        "{l}": parse("""\n{by_emoji(l)}\n            """)' for l in LANGS)
    marks = "\n".join(f'        "{l}": [' + ", ".join(f'"{w}"' for w in ws) + "]," for l, ws in sorted(markers().items()))
    moves = ", ".join(f'"{e}": .{k}' for e, k in sorted(motions().items()))
    body = ",\n".join(f'        "{k}": "{v}"' for k, v in sorted(m.items()))
    wbody = ",\n".join(f'        "{k}": "{v}"' for k, v in sorted(weak.items()))
    return f'''// Fichier généré par tools/emojis.py : ne pas modifier à la main.
import Foundation

/// Un emoji et l'indice du mot de la ligne qui le fait jaillir.
struct EmojiPick: Equatable, Hashable {{
    let index: Int
    let emoji: String
}}

/// Façon dont un emoji bouge quand il jaillit.
enum EmojiMotion: String {{ case pop, beat, flicker, fall, drive, rain, sway, shake }}

/// Mots des paroles qui font jaillir un emoji (FR / EN / NL, rap et argot compris).
enum EmojiWords {{
    /// Le mouvement de cet emoji : le cœur bat, la flamme vacille, la pluie tombe…
    static func motion(_ emoji: String) -> EmojiMotion {{ motions[emoji] ?? .pop }}

    private static let motions: [String: EmojiMotion] = [{moves}]

    /// Petits mots qui trahissent la langue d'une ligne.
    private static let markers: [String: Set<String>] = [
{marks}
    ]

    /// Mots propres à une langue : utilisés seulement si la ligne est reconnue dans cette langue.
    /// (un emoji puis ses mots par ligne : un dictionnaire de cette taille ralentirait trop le compilateur)
    static let byLanguage: [String: [String: String]] = [
{langs}
    ]

    private static func parse(_ text: String) -> [String: String] {{
        var out: [String: String] = [:]
        for line in text.split(separator: "\\n") {{
            let parts = line.split(separator: " ").map(String.init)
            guard let emoji = parts.first else {{ continue }}
            for word in parts.dropFirst() {{ out[word] = emoji }}
        }}
        return out
    }}

    /// « fr », « en » ou « nl », nil si la ligne ne permet pas de trancher.
    static func language(_ words: [String]) -> String? {{
        let scores = markers.map {{ (lang: $0.key, n: words.filter($0.value.contains).count) }}.sorted {{ $0.n > $1.n }}
        guard scores.count > 1, scores[0].n > scores[1].n else {{ return nil }}
        return scores[0].lang
    }}

    static let map: [String: String] = [
{body}
    ]

    /// Mots très courants : seulement si la ligne n'a aucun mot plus fort.
    static let weak: [String: String] = [
{wbody}
    ]

    /// Au plus trois emojis par ligne, différents l'un de l'autre.
    static let maxPerLine = 3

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
        // les mots de la langue de la ligne d'abord : ils sont plus sûrs que la liste commune
        if let lang = language(words), let table = byLanguage[lang] {{ collect(words, from: table, into: &out) }}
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
    langs = "\n".join(
        f'            ["{l}"] = new Dictionary<string, string>\n            {{\n'
        + ",\n".join(f'                ["{k}"] = "{v}"' for k, v in sorted(lang_entries(l).items())) + "\n            }," for l in LANGS)
    marks = "\n".join(f'            ["{l}"] = new HashSet<string> {{ ' + ", ".join(f'"{w}"' for w in ws) + " }," for l, ws in sorted(markers().items()))
    moves = ", ".join(f'["{e}"] = EmojiMotion.{k.capitalize()}' for e, k in sorted(motions().items()))
    body = ",\n".join(f'            ["{k}"] = "{v}"' for k, v in sorted(m.items()))
    wbody = ",\n".join(f'            ["{k}"] = "{v}"' for k, v in sorted(weak.items()))
    return f'''// Fichier généré par tools/emojis.py : ne pas modifier à la main.
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace Mixtape.Core
{{
    /// <summary>Façon dont un emoji bouge quand il jaillit.</summary>
    public enum EmojiMotion {{ Pop, Beat, Flicker, Fall, Drive, Rain, Sway, Shake }}

    /// <summary>Mots des paroles qui font jaillir un emoji (FR / EN / NL, rap et argot compris).</summary>
    public static class EmojiWords
    {{
        /// <summary>Le mouvement de cet emoji : le cœur bat, la flamme vacille, la pluie tombe…</summary>
        public static EmojiMotion Motion(string emoji) => emoji != null && Motions.TryGetValue(emoji, out var m) ? m : EmojiMotion.Pop;

        private static readonly Dictionary<string, EmojiMotion> Motions = new Dictionary<string, EmojiMotion> {{ {moves} }};

        private static readonly Dictionary<string, HashSet<string>> Markers = new Dictionary<string, HashSet<string>>
        {{
{marks}
        }};

        /// <summary>Mots propres à une langue : utilisés seulement si la ligne est reconnue dans cette langue.</summary>
        public static readonly Dictionary<string, Dictionary<string, string>> ByLanguage = new Dictionary<string, Dictionary<string, string>>
        {{
{langs}
        }};

        /// <summary>« fr », « en » ou « nl », null si la ligne ne permet pas de trancher.</summary>
        public static string Language(string[] words)
        {{
            string best = null;
            int top = 0;
            bool tie = false;
            foreach (var kv in Markers)
            {{
                int n = 0;
                foreach (var w in words) if (kv.Value.Contains(w)) n++;
                if (n > top) {{ best = kv.Key; top = n; tie = false; }}
                else if (n == top) tie = true;
            }}
            return top == 0 || tie ? null : best;
        }}

        public static readonly Dictionary<string, string> Map = new Dictionary<string, string>
        {{
{body}
        }};

        /// <summary>Mots très courants : seulement si la ligne n'a aucun mot plus fort.</summary>
        public static readonly Dictionary<string, string> Weak = new Dictionary<string, string>
        {{
{wbody}
        }};

        /// <summary>Au plus trois emojis par ligne, différents l'un de l'autre.</summary>
        public const int MaxPerLine = 3;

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
            // les mots de la langue de la ligne d'abord : ils sont plus sûrs que la liste commune
            var lang = Language(words);
            if (lang != null) Collect(words, ByLanguage[lang], result);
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
    out = set(m.values()) | set(weak_entries().values())
    for l in LANGS:
        out |= set(lang_entries(l).values())
    return sorted(out)


def download_images(only_missing=False):
    """Images pour Windows, en 160 px :
    - Fluent Emoji 3D de Microsoft (licence MIT, paquet npm @lobehub/fluent-emoji-3d) ;
    - Twemoji (CC-BY 4.0, paquet npm @twemoji/svg) pour les drapeaux, absents de Fluent.
    Les emojis d'Apple ne sont pas libres : jamais dans l'app Windows."""
    import io, subprocess, tarfile, tempfile
    out = os.path.join(ROOT, "windows/Mixtape/Emoji")
    os.makedirs(out, exist_ok=True)
    todo = [e for e in all_emojis() if not only_missing or not os.path.exists(os.path.join(out, twemoji_name(e) + ".png"))]
    if not todo:
        return
    from PIL import Image

    def package(name, tmp):
        subprocess.run(["npm", "pack", name, "--silent"], cwd=tmp, check=True, stdout=subprocess.DEVNULL)
        tar = tarfile.open(os.path.join(tmp, next(f for f in os.listdir(tmp) if f.endswith(".tgz"))))
        return tar, {plain(os.path.splitext(os.path.basename(n))[0]): n for n in tar.getnames() if n.endswith((".svg", ".webp"))}

    def plain(name):
        return "-".join(c for c in name.lower().split("-") if c != "fe0f")

    with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
        fluent, fluent_files = package("@lobehub/fluent-emoji-3d", a)
        twemoji, twemoji_files = package("@twemoji/svg", b)
        for e in todo:
            name = plain(twemoji_name(e))
            flag = 0x1F1E6 <= ord(e[0]) <= 0x1F1FF or e[0] == "🏴"
            if name in fluent_files and not flag:
                img = Image.open(io.BytesIO(fluent.extractfile(fluent_files[name]).read())).convert("RGBA").resize((160, 160), Image.LANCZOS)
            elif name in twemoji_files:
                import cairosvg
                img = Image.open(io.BytesIO(cairosvg.svg2png(twemoji.extractfile(twemoji_files[name]).read(), output_width=160, output_height=160))).convert("RGBA")
            else:
                print("  ⚠️ image introuvable :", e, name)
                continue
            img.quantize(256, method=2).save(os.path.join(out, twemoji_name(e) + ".png"))
    print(f"✓ {len(todo)} images")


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
