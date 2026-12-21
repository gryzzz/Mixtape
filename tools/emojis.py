"""
Liste des mots qui font jaillir un emoji avec les paroles (FR / EN / NL).
Génère mac/Sources/Shared/EmojiWords.swift et windows/Mixtape/Core/EmojiWords.cs.
Les mots sont écrits en minuscules et sans accents.
Lancer :  python3 tools/emojis.py            (régénère les listes)
          python3 tools/emojis.py --images   (télécharge aussi les images Twemoji pour Windows)
Images : Twemoji (https://github.com/jdecked/twemoji), licence CC-BY 4.0.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

GROUPS = {
    "❤️": "amour aime aimer love lover liefde hou houden coeur heart hart cheri cherie baby bebe darling",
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
    "🌊": "mer sea zee ocean vague wave waves",
    "🚗": "voiture car auto bolide whip",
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
    "💀": "mort dead dood death mourir die sterven",
    "🔫": "gun flingue arme",
    "👀": "yeux eyes ogen regard look kijk regarde",
    "💋": "bisou kiss kus bouche lips",
    "🌹": "rose roses fleur flower bloem",
    "🧠": "tete mind head hoofd",
    "⏰": "temps time tijd heure clock",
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
    "📱": "telephone phone telefoon",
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
    "💯": "vrai real echt",
    "🥶": "glace frozen",
}


def entries():
    seen = {}
    for emoji, words in GROUPS.items():
        for w in words.split():
            if w not in seen:
                seen[w] = emoji
    return seen


def swift(m):
    body = ",\n".join(f'        "{k}": "{v}"' for k, v in sorted(m.items()))
    return f'''// Fichier généré par tools/emojis.py : ne pas modifier à la main.
import Foundation

/// Mots des paroles qui font jaillir un emoji (FR / EN / NL).
enum EmojiWords {{
    static let map: [String: String] = [
{body}
    ]

    /// Le premier mot de la ligne qui a un emoji (au plus un par ligne).
    static func pick(_ line: String) -> (index: Int, emoji: String)? {{
        let words = line.split(separator: " ")
        for (i, raw) in words.enumerated() {{
            let w = normalize(String(raw))
            guard w.count >= 2 else {{ continue }}
            if let e = map[w] {{ return (i, e) }}
            if w.count > 3, w.hasSuffix("s"), let e = map[String(w.dropLast())] {{ return (i, e) }}
        }}
        return nil
    }}

    static func normalize(_ word: String) -> String {{
        var w = word.lowercased()
            .folding(options: [.diacriticInsensitive], locale: nil)
        if let cut = w.lastIndex(where: {{ $0 == "'" || $0 == "’" }}) {{
            w = String(w[w.index(after: cut)...])
        }}
        return String(w.filter {{ $0.isLetter }})
    }}
}}
'''


def csharp(m):
    body = ",\n".join(f'            ["{k}"] = "{v}"' for k, v in sorted(m.items()))
    return f'''// Fichier généré par tools/emojis.py : ne pas modifier à la main.
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace Mixtape.Core
{{
    /// <summary>Mots des paroles qui font jaillir un emoji (FR / EN / NL).</summary>
    public static class EmojiWords
    {{
        public static readonly Dictionary<string, string> Map = new Dictionary<string, string>
        {{
{body}
        }};

        /// <summary>Le premier mot de la ligne qui a un emoji (au plus un par ligne).</summary>
        public static (int Index, string Emoji)? Pick(string line)
        {{
            if (string.IsNullOrEmpty(line)) return null;
            var words = line.Split(' ', System.StringSplitOptions.RemoveEmptyEntries);
            for (int i = 0; i < words.Length; i++)
            {{
                var w = Normalize(words[i]);
                if (w.Length < 2) continue;
                if (Map.TryGetValue(w, out var e)) return (i, e);
                if (w.Length > 3 && w.EndsWith("s") && Map.TryGetValue(w.Substring(0, w.Length - 1), out e)) return (i, e);
            }}
            return null;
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
                if (char.IsLetter(c)) sb.Append(c);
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


def download_images():
    import subprocess
    out = os.path.join(ROOT, "windows/Mixtape/Emoji")
    os.makedirs(out, exist_ok=True)
    for e in GROUPS:
        name = twemoji_name(e)
        subprocess.run(["curl", "-sSf", "-o", os.path.join(out, name + ".png"),
                        f"https://raw.githubusercontent.com/jdecked/twemoji/main/assets/72x72/{name}.png"], check=True)
    print(f"✓ {len(GROUPS)} images")


if __name__ == "__main__":
    import sys
    if "--images" in sys.argv:
        download_images()
    m = entries()
    with open(os.path.join(ROOT, "mac/Sources/Shared/EmojiWords.swift"), "w", encoding="utf-8") as f:
        f.write(swift(m))
    with open(os.path.join(ROOT, "windows/Mixtape/Core/EmojiWords.cs"), "w", encoding="utf-8") as f:
        f.write(csharp(m))
    print(f"✓ {len(m)} mots")
