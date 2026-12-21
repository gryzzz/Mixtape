"""
Drapeaux de tous les pays pour les emojis des paroles.
Noms des pays en français, anglais et néerlandais (Babel / CLDR),
plus les habitants (marocain, moroccan, Marokkaan…) et quelques surnoms courants.
Utilisé par tools/emojis.py.
"""
import unicodedata

# Codes sans vrai drapeau, ou dont le nom est un mot courant
SKIP = {"EU", "UN", "EZ", "QO", "XA", "XB", "ZZ", "AC", "CP", "DG", "EA", "IC", "TA", "CQ"}
SKIP_WORDS = {"jersey", "maurice", "man", "reunion", "georgia", "christmas", "norfolk", "dominique", "grenade", "chad", "guernsey"}

# Habitants et surnoms. Les formes féminines françaises sont ajoutées toutes seules.
EXTRA = {
    "MA": "marocain moroccan marokkaan marokkanen marokkaanse",
    "DZ": "algerien algerian algerijn algerijnse dz",
    "TN": "tunisien tunisian tunesier tunesische",
    "EG": "egyptien egyptian egyptenaar",
    "LY": "libyen libyan",
    "SN": "senegalais senegalese",
    "ML": "malien malian",
    "CI": "ivoirien ivorian ivoire",
    "CM": "camerounais cameroonian",
    "CD": "congolais congolese congo rdc zaire kinshasa",
    "GN": "guineen guinean",
    "NG": "nigerian nigeriaan",
    "GH": "ghaneen ghanaian",
    "BF": "burkinabe",
    "TG": "togolais",
    "BJ": "beninois",
    "GA": "gabonais",
    "MR": "mauritanien",
    "KM": "comorien comoros",
    "MG": "malgache malagasy",
    "ET": "ethiopien ethiopian",
    "SO": "somalien somali somalian",
    "ZA": "sudafricain southafrican",
    "BE": "belge belgian belg belgen",
    "FR": "francais french fransman fransen",
    "NL": "neerlandais hollandais dutch nederlander nederlanders holland hollande",
    "DE": "allemand german duitser",
    "ES": "espagnol spanish spaans spanjaard",
    "IT": "italien italian italiaan",
    "PT": "portugais portuguese portugees",
    "GB": "anglais english brits british uk angleterre england engeland london londres",
    "IE": "irlandais irish ier",
    "CH": "suisse swiss zwitser",
    "AT": "autrichien austrian oostenrijker",
    "PL": "polonais polish pool",
    "RO": "roumain romanian roemeen",
    "AL": "albanais albanian albanees",
    "XK": "kosovar kosovo",
    "RS": "serbe serbian serviër",
    "BA": "bosniaque bosnian bosnie",
    "HR": "croate croatian kroaat",
    "GR": "grec greek griek",
    "TR": "turc turque turkish turk turken",
    "RU": "russe russian rus",
    "UA": "ukrainien ukrainian oekraiener",
    "SE": "suedois swedish zweed",
    "NO": "norvegien norwegian noor",
    "DK": "danois danish deen",
    "FI": "finlandais finnish fin",
    "US": "americain american amerikaan usa amerique america amerika",
    "CA": "canadien canadian canadees",
    "MX": "mexicain mexican mexicaan",
    "BR": "bresilien brazilian braziliaan",
    "AR": "argentin argentinian argentijn",
    "CO": "colombien colombian colombiaan",
    "VE": "venezuelien venezuelan",
    "CU": "cubain cuban cubaan",
    "JM": "jamaicain jamaican jamaicaan",
    "HT": "haitien haitian",
    "DO": "dominicain dominican",
    "PE": "peruvien peruvian",
    "CL": "chilien chilean",
    "JP": "japonais japanese japanner tokyo",
    "CN": "chinois chinese chinees",
    "KR": "coreen korean koreaan coree korea",
    "KP": "nordcoreen",
    "IN": "indien indian indiaas",
    "PK": "pakistanais pakistani",
    "AF": "afghan afghaan",
    "IR": "iranien iranian iraniër",
    "IQ": "irakien iraqi irakees",
    "SY": "syrien syrian syriër",
    "LB": "libanais lebanese libanees",
    "PS": "palestinien palestinian palestijn",
    "JO": "jordanien jordanian",
    "SA": "saoudien saudi",
    "AE": "emirati emirats emirates dubai",
    "QA": "qatari",
    "TH": "thailandais thai",
    "VN": "vietnamien vietnamese",
    "PH": "philippin filipino",
    "ID": "indonesien indonesian",
    "AU": "australien australian australiër",
    "NZ": "neozelandais",
    "VA": "vatican",
    "CG": "brazzaville",
    "GF": "guyanais",
    "GP": "guadeloupeen",
    "MQ": "martiniquais",
}

FR_FEM = (("ien", "ienne"), ("een", "eenne"), ("ain", "aine"), ("ais", "aise"), ("ois", "oise"),
          ("an", "ane"), ("ol", "ole"), ("in", "ine"), ("and", "ande"), ("ard", "arde"), ("ar", "are"))


def key(word):
    w = unicodedata.normalize("NFD", word.lower())
    return "".join(c for c in w if not unicodedata.combining(c) and c.isalpha())


def flag(code):
    return "".join(chr(0x1F1E6 + ord(c) - ord("A")) for c in code)


def groups():
    """{drapeau: "mots séparés par des espaces"}"""
    from babel import Locale
    locales = [Locale("fr"), Locale("en"), Locale("nl")]
    codes = [c for c in locales[1].territories if len(c) == 2 and c.isalpha() and c not in SKIP]
    if "XK" not in codes:
        codes.append("XK")
    out = {}
    for code in codes:
        words = set()
        for loc in locales:
            name = loc.territories.get(code)
            # Seuls les noms d'un seul mot marchent (les paroles sont lues mot par mot) ;
            # les noms à trait d'union sont collés : « États-Unis » → etatsunis.
            if name and " " not in name.replace("\u00a0", " ") and "’" not in name and "'" not in name:
                words.add(key(name))
        for i, w in enumerate(EXTRA.get(code, "").split()):
            w = key(w)
            words.add(w)
            # le premier mot est l'habitant en français : on ajoute le féminin
            if i == 0:
                for end, fem in FR_FEM:
                    if w.endswith(end) and len(w) > 4:
                        words.add(w[: -len(end)] + fem)
                        break
        words = {w for w in words if len(w) >= 3 and w not in SKIP_WORDS}
        if words:
            out[flag(code)] = " ".join(sorted(words))
    return out
