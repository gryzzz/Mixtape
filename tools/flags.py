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
    "PL": "polonais polish",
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
    "NO": "norvegien norwegian",
    "DK": "danois danish",
    "FI": "finlandais finnish",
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
    """Minuscules, sans accents ; garde les lettres et les chiffres (indicatifs « 212 »)."""
    w = unicodedata.normalize("NFD", word.lower())
    return "".join(c for c in w if not unicodedata.combining(c) and (c.isalpha() or c in "0123456789"))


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


# ════════════════════════════════════════════════════════════════════════
# Villes, indicatifs téléphoniques et argot des pays (ajoutés après le grand
# lexique : un mot déjà rangé ailleurs garde son emoji).
# Notation : « anvers:fr antwerp:en antwerpen:nl » ; sans « :xx », le nom est
# le même dans les trois langues. Les traits d'union sont collés par le
# nettoyage des mots (« Saint-Étienne » → saintetienne, « Port-au-Prince » →
# portauprince). Les noms en deux mots (« Los Angeles ») ne peuvent pas marcher :
# les paroles sont lues mot par mot.
# ════════════════════════════════════════════════════════════════════════

CITIES = {
    # ── Belgique (villes, communes de Bruxelles, quartiers) ──
    "BE": "bruxelles:fr brussels:en brussel:nl anvers:fr antwerp:en antwerpen:nl liege:fr luik:nl "
          "charleroi gand:fr ghent:en gent:nl namur:fr leuven:nl louvain:fr bruges:fr bruges:en brugge:nl "
          "mechelen:nl malines:fr ostende:fr ostend:en oostende:nl hasselt genk kortrijk:nl courtrai:fr "
          "aalst:nl alost:fr tournai:fr doornik:nl verviers seraing mouscron:fr moeskroen:nl arlon:fr aarlen:nl "
          "dinant wavre:fr waver:nl nivelles:fr nijvel:nl ypres:fr ieper:nl bastogne eupen herstal binche "
          "louviere:fr vilvoorde zaventem dilbeek turnhout knokke roeselare sintniklaas:nl "
          "molenbeek schaerbeek:fr schaarbeek:nl anderlecht laeken:fr ixelles:fr elsene:nl etterbeek "
          "uccle:fr ukkel:nl evere koekelberg ganshoren berchem auderghem:fr oudergem:nl woluwe "
          "saintjosse:fr sintjoost:nl borgerhout deurne merksem",
    # ── France (villes, banlieues connues) ──
    "FR": "lyon toulouse lille bordeaux nantes strasbourg montpellier rennes reims toulon grenoble dijon "
          "nimes avignon perpignan metz rouen caen limoges amiens clermont clermontferrand poitiers "
          "roubaix tourcoing calais dunkerque:fr duinkerke:nl valenciennes bayonne ajaccio bastia "
          "saintetienne mulhouse besancon annecy cannes antibes "
          "sarcelles nanterre aubervilliers bobigny montreuil creteil vitry ivry evry grigny sevran aulnay "
          "aulnaysousbois bondy clichy clichysousbois argenteuil gennevilliers boulogne puteaux courbevoie "
          "asnieres massy orly trappes manteslajolie meaux melun corbeil bagnolet rosny pierrefitte "
          "epinay villetaneuse drancy courneuve lacourneuve chelles torcy champigny ulis garges villepinte "
          "venissieux villeurbanne vaulxenvelin minguettes mirail neuhof wazemmes",
    # ── Pays-Bas ──
    "NL": "amsterdam rotterdam denhaag:nl utrecht eindhoven groningen tilburg breda nijmegen arnhem almere "
          "zwolle leiden haarlem maastricht delft zaandam dordrecht enschede apeldoorn amersfoort alkmaar "
          "venlo schiedam zoetermeer scheveningen hilversum lelystad purmerend hoofddorp vlaardingen "
          "helmond roosendaal sittard heerlen bijlmer osdorp slotervaart kralingen feijenoord charlois",
    # ── Maroc ──
    "MA": "casablanca marrakech marrakesh tanger:fr tangier:en tangiers:en agadir oujda nador meknes "
          "tetouan tetuan kenitra mohammedia essaouira ouarzazate chefchaouen chaouen berkane hoceima "
          "alhoceima imzouren driouch khouribga settat larache taroudant tiznit errachidia ifrane "
          "benimellal fnideq martil asilah guelmim taourirt zagora merzouga tinghir temara eljadida",
    # ── Algérie ──
    "DZ": "alger:fr algiers:en algiers:nl oran wahran constantine annaba setif tlemcen bejaia blida batna "
          "biskra bechar mostaganem skikda chlef tiaret ghardaia tamanrasset boumerdes djelfa jijel "
          "relizane tiziouzou bouira msila ouargla tipaza khenchela",
    # ── Tunisie ──
    "TN": "tunis sfax sousse kairouan bizerte gabes monastir nabeul hammamet djerba jerba mahdia gafsa "
          "tozeur kasserine zarzis kelibia medenine tataouine",
    # ── Sénégal, Mali, Côte d'Ivoire, Guinée ──
    "SN": "dakar thies touba ziguinchor kaolack mbour rufisque pikine guediawaye casamance tambacounda",
    "ML": "bamako kayes sikasso segou mopti tombouctou:fr timbuktu:en gao kidal koutiala djenne",
    "CI": "abidjan yamoussoukro bouake daloa korhogo yopougon cocody abobo adjame treichville koumassi "
          "marcory grandbassam",
    "GN": "conakry kankan nzerekore kindia labe boke mamou kamsar siguiri faranah",
    # ── Congo-Kinshasa, Congo-Brazzaville, Cameroun ──
    "CD": "lubumbashi goma kisangani mbujimayi bukavu matadi kolwezi likasi kananga kikwit mbandaka",
    "CG": "brazza pointenoire dolisie ouesso potopoto",
    "CM": "douala yaounde bafoussam bamenda garoua maroua kribi limbe buea ngaoundere ebolowa bertoua "
          "dschang nkongsamba",
    # ── Autres pays d'Afrique ──
    "NG": "lagos abuja kano ibadan enugu kaduna warri onitsha owerri calabar",
    "GH": "accra kumasi takoradi",
    "MR": "nouakchott nouadhibou",
    "NE": "niamey",
    "BF": "ouagadougou ouaga bobodioulasso",
    "TG": "lome",
    "BJ": "cotonou portonovo",
    "GA": "libreville portgentil",
    "AO": "luanda",
    "RW": "kigali",
    "BI": "bujumbura",
    "ET": "addis addisabeba",
    "KE": "nairobi mombasa",
    "TZ": "zanzibar dodoma",
    "UG": "kampala",
    "ZA": "johannesburg joburg jozi durban pretoria soweto",
    "MG": "antananarivo tamatave toamasina",
    "SO": "mogadiscio:fr mogadishu:en",
    "GM": "banjul",
    "CV": "mindelo",
    "TD": "ndjamena",
    "CF": "bangui",
    "LY": "benghazi misrata",
    "SD": "khartoum",
    "EG": "caire:fr cairo:en cairo:nl alexandrie:fr louxor:fr luxor:en assouan:fr aswan:en hurghada",
    "KM": "moroni mutsamudu fomboni anjouan moheli ngazidja",
    # ── Antilles, Haïti, Caraïbes ──
    "HT": "portauprince caphaitien jacmel gonaives petionville",
    "JM": "negril trenchtown montego portmore",
    "GP": "pointeapitre basseterre",
    "MQ": "fortdefrance",
    "GF": "kourou",
    "RE": "saintpaul",
    "YT": "mamoudzou",
    "SR": "paramaribo",
    "CW": "willemstad",
    "AW": "oranjestad",
    "CU": "havane:fr havana:en havanna:nl",
    # ── Europe ──
    "GB": "londen:nl manchester liverpool leeds glasgow edinburgh:en edimbourg:fr bristol sheffield "
          "nottingham leicester croydon brixton peckham tottenham hackney lewisham southampton coventry "
          "cardiff belfast luton wolverhampton",
    "ES": "madrid barcelone:fr barcelona:en barcelona:nl seville:fr seville:en sevilla:nl malaga bilbao "
          "saragosse:fr zaragoza:en alicante tenerife majorque:fr mallorca:en mallorca:nl cadix:fr cadiz:en "
          "almeria murcie:fr murcia:en benidorm algeciras andalousie:fr andalusia:en andalusie:nl",
    "IT": "rome:fr rome:en rome:nl milan:fr milan:en milaan:nl milano naples:fr naples:en napels:nl napoli "
          "turin:fr turin:en turijn:nl torino venise:fr venice:en venetie:nl venezia firenze palerme:fr "
          "palermo:en palermo:nl sicile:fr sicily:en sicilie:nl sardaigne:fr sardinia:en sardinie:nl "
          "genova genoa:en bologne:fr bologna:en bologna:nl verone:fr verona:en verona:nl bari catane:fr "
          "catania:en pise:fr pisa:en calabre:fr calabria:en",
    "PT": "lisbonne:fr lisbon:en lissabon:nl lisboa porto braga coimbra funchal madere:fr madeira:en "
          "madeira:nl algarve",
    "TR": "istanbul ankara izmir antalya bursa adana konya gaziantep trabzon bodrum kayseri eskisehir "
          "stamboul:fr constantinople",
    "DE": "berlin munich:fr munich:en munchen:nl hambourg:fr hamburg:en hamburg:nl koln:nl keulen:nl "
          "francfort:fr frankfurt:en frankfurt:nl dusseldorf stuttgart dortmund leipzig dresde:fr "
          "dresden:en dresden:nl breme:fr bremen:en bremen:nl hanovre:fr hannover:en hannover:nl "
          "nuremberg:fr nuremberg:en neurenberg:nl bochum gelsenkirchen",
    "CH": "geneve:fr geneva:en geneve:nl zurich basel:en lausanne lugano",
    "AT": "vienna:en wenen:nl salzbourg:fr salzburg:en salzburg:nl innsbruck graz",
    "PL": "varsovie:fr warsaw:en warschau:nl cracovie:fr krakow:en krakau:nl gdansk wroclaw",
    "RU": "moscou:fr moscow:en moskou:nl moskva",
    "UA": "kiev kyiv kiew:nl odessa kharkiv",
    "GR": "athenes:fr athens:en athene:nl thessalonique:fr thessaloniki:en mykonos santorin:fr "
          "santorini:en heraklion",
    "RS": "belgrade:fr belgrade:en belgrado:nl",
    "HR": "zagreb dubrovnik",
    "BA": "sarajevo mostar",
    "AL": "tirana durres vlora",
    "XK": "pristina prishtina prizren",
    "MK": "skopje",
    "BG": "varna plovdiv",
    "RO": "bucarest:fr bucharest:en boekarest:nl cluj timisoara",
    "IE": "dublin galway",
    "SE": "stockholm goteborg gothenburg:en malmo",
    "DK": "copenhague:fr copenhagen:en kopenhagen:nl",
    "FI": "helsinki",
    "LU": "eschsuralzette",
    # ── Amériques ──
    "US": "atlanta chicago houston detroit memphis compton oakland philly philadelphia boston seattle "
          "dallas vegas lasvegas nola baltimore california:en californie:fr californie:nl texas floride:fr "
          "florida:en florida:nl ohio nashville milwaukee minneapolis denver louisiane:fr louisiana:en "
          "alabama mississippi kentucky hawaii cleveland pittsburgh indianapolis sacramento tampa "
          "jacksonville hollywood",
    "CA": "montreal toronto vancouver quebec ottawa calgary",
    "MX": "tijuana cancun guadalajara monterrey acapulco culiacan sinaloa",
    "CO": "bogota medellin barranquilla",
    "BR": "riodejaneiro brasilia recife manaus curitiba copacabana ipanema bahia",
    "AR": "buenosaires",
    "PR": "sanjuan",
    "DO": "puntacana santodomingo",
    "VE": "caracas",
    "PE": "cusco",
    # ── Moyen-Orient, Asie, Océanie ──
    "AE": "abudhabi sharjah",
    "QA": "doha",
    "SA": "riyad:fr riyadh:en djeddah:fr jeddah:en",
    "LB": "beyrouth:fr beirut:en beiroet:nl",
    "SY": "damas:fr damascus:en damascus:nl alep:fr aleppo:en aleppo:nl homs",
    "PS": "gaza ramallah jenin naplouse:fr nablus:en",
    "IQ": "bagdad:fr baghdad:en bagdad:nl mossoul:fr mosul:en bassora:fr basra:en",
    "IR": "teheran:fr tehran:en teheran:nl",
    "AF": "kaboul:fr kabul:en kaboel:nl",
    "PK": "karachi lahore islamabad",
    "IN": "mumbai bombay delhi bangalore calcutta kolkata",
    "CN": "pekin:fr beijing:en peking:nl shanghai",
    "HK": "hongkong",
    "JP": "osaka kyoto",
    "KR": "seoul busan",
    "TH": "bangkok phuket",
    "VN": "hanoi saigon",
    "PH": "manille:fr manila:en",
    "ID": "jakarta",
    "AU": "melbourne brisbane",
}

# Argot et surnoms qui désignent clairement un pays ou une ville.
# Un emoji qui n'est pas un drapeau est permis (Paris 🗼 et Marseille ⚓ existaient déjà).
COUNTRY_SLANG = {
    "🇲🇦": "lmaghrib:fr lmghrib:fr elmaghrib:fr mghrib:fr mghribi:fr maghribi:fr marocco:fr morroco:en "
           "moroco:en morocan:en morrocan:en mocro:nl mocros:nl mocromafia:nl casaoui:fr",
    "🇩🇿": "dz:fr dzair:fr dzayer:fr dzeyer:fr djazair:fr eldjazair:fr aldjazair:fr dziri:fr dzairi:fr",
    "🇹🇳": "tounes:fr tounsi:fr tounsia:fr twensa:fr",
    "🇨🇩": "kinois:fr kinoise:fr lushi:fr",
    "🇨🇲": "mboa:fr camer:fr",
    "🇨🇮": "babi:fr",
    "🇸🇳": "galsen:fr",
    "🇳🇬": "naija:en 9ja:en lasgidi:en",
    "🇧🇪": "belgo:fr zinneke:fr ketje:fr brux:fr bruxellois:fr bruxelloise:fr brusselaar:nl brusselaars:nl "
           "anversois:fr liegeois:fr liegeoise:fr carolo:fr carolos:fr gantois:fr sinjoor:nl",
    "🇫🇷": "hexagone:fr lyonnais:fr lyonnaise:fr toulousain:fr toulousaine:fr lillois:fr lilloise:fr "
           "nantais:fr bordelais:fr nicois:fr nicoise:fr",
    "🗼": "paname:fr parisien:fr parisienne:fr",
    "⚓": "phoceen:fr phoceenne:fr massilia:fr marseillais:fr",
    "🇳🇱": "mokum:nl damsko:nl damsco:nl amsterdammer:nl rotterdammer:nl",
    "🇬🇵": "gwada:fr karukera:fr",
    "🇲🇶": "madinina:fr matinik:fr",
    "🇭🇹": "ayiti:fr",
    "🇵🇷": "boricua:en",
    "🇵🇹": "tuga:fr",
    "🇯🇲": "jamdown:en",
    "🇬🇧": "ldn:en londoner:en",
    "🇺🇸": "atl:en",
    "🇨🇦": "6ix:en mtl:fr",
    "🇦🇱": "shqiperi:fr shqip:fr kosova:fr",
    "🇪🇬": "masr:fr",
}

# Indicatifs téléphoniques à 3 chiffres (vérifiés avec la bibliothèque phonenumbers de Google,
# _COUNTRY_CODE_TO_REGION_CODE). « 212 », « +212 », « (212) » et « 212, » donnent tous 212.
# Pas les codes à 1 ou 2 chiffres (1, 31, 32, 33, 44… : beaucoup trop courants comme nombres).
PHONE = {
    "211": "SS", "212": "MA", "213": "DZ", "216": "TN", "218": "LY", "220": "GM", "221": "SN", "222": "MR",
    "223": "ML", "224": "GN", "225": "CI", "226": "BF", "227": "NE", "228": "TG", "229": "BJ", "230": "MU",
    "231": "LR", "232": "SL", "233": "GH", "234": "NG", "235": "TD", "236": "CF", "237": "CM", "238": "CV",
    "239": "ST", "240": "GQ", "241": "GA", "242": "CG", "243": "CD", "244": "AO", "245": "GW", "248": "SC",
    "249": "SD", "250": "RW", "251": "ET", "252": "SO", "253": "DJ", "254": "KE", "255": "TZ", "256": "UG",
    "257": "BI", "258": "MZ", "260": "ZM", "261": "MG", "262": "RE", "263": "ZW", "264": "NA", "265": "MW",
    "266": "LS", "267": "BW", "268": "SZ", "269": "KM", "291": "ER", "297": "AW", "299": "GL",
    "351": "PT", "352": "LU", "353": "IE", "354": "IS", "355": "AL", "356": "MT", "358": "FI", "359": "BG",
    "370": "LT", "371": "LV", "372": "EE", "373": "MD", "374": "AM", "375": "BY", "376": "AD", "377": "MC",
    "381": "RS", "382": "ME", "383": "XK", "385": "HR", "386": "SI", "387": "BA", "389": "MK",
    "421": "SK", "423": "LI",
    "501": "BZ", "502": "GT", "503": "SV", "504": "HN", "505": "NI", "506": "CR", "507": "PA", "509": "HT",
    "590": "GP", "591": "BO", "592": "GY", "593": "EC", "594": "GF", "595": "PY", "596": "MQ", "597": "SR",
    "598": "UY", "599": "CW",
    "852": "HK", "855": "KH", "856": "LA", "880": "BD", "886": "TW",
    "960": "MV", "961": "LB", "962": "JO", "963": "SY", "964": "IQ", "965": "KW", "966": "SA", "967": "YE",
    "968": "OM", "970": "PS", "975": "BT", "977": "NP", "992": "TJ", "993": "TM", "994": "AZ", "995": "GE",
    "996": "KG", "998": "UZ",
}
# Numéros des départements d'outre-mer : en rap français, « 971 », « 972 »… veulent dire
# Guadeloupe, Martinique… bien plus souvent que les indicatifs des Émirats, d'Israël,
# de Bahreïn, du Qatar et de la Mongolie (971 à 976). Ils passent donc avant.
DOM = {"971": "GP", "972": "MQ", "973": "GF", "974": "RE", "976": "YT"}
# Indicatifs écartés exprès :
#   247 (Ascension) : « 24/7 » devient 247 ;  420 (Tchéquie) : 420 = la weed ;
#   357 (Chypre) et 380 (Ukraine) : calibres .357 Magnum et .380 ;  350 (Gibraltar), 500 (Malouines) :
#   nombres ronds ;  246, 290, 290, 298, 500, 508, 670-692 (petites îles) : jamais dans les paroles ;
#   800, 808, 870, 878, 881-888, 979 : numéros non géographiques (808 = la boîte à rythmes) ;
#   850 (Corée du Nord), 853 (Macao) : écartés par prudence.
#   Attention : 223 (Mali) est aussi le calibre .223 ; gardé, car « 223 » est très utilisé pour le Mali.

# Villes et mots écartés exprès (jamais de drapeau) : mot courant dans une des trois langues,
# ou ville qui existe dans deux pays.
EXCLUDED = {
    # mot courant
    "nice",        # anglais « nice »
    "namen",       # Namur en néerlandais = « noms »
    "pantin",      # « pantin » (marionnette)
    "mons",        # Mons : trop proche de « mon(s) », et Bergen (nl) = « montagnes »
    "bergen",      # néerlandais « bergen » (montagnes) ; aussi en Norvège
    "spa",         # spa (bien-être)
    "bath", "reading", "split", "bar", "cork", "rhodes",
    "ede",         # Ede (NL) : trop court, prénom
    "lens", "tours", "gap", "bonn", "male", "ans", "ath", "huy", "lier", "geel", "boom", "halle",
    "laken",       # Laeken en néerlandais = « draps »
    "haren",       # Haren (Bruxelles) = « cheveux » en néerlandais
    "forest", "vorst",   # Forest / Vorst : « forêt » (en), « prince / gel » (nl)
    "jette",       # « je jette »
    "marche",      # Marche-en-Famenne : « marche »
    "chatelet",    # Châtelet (Belgique) et Châtelet (Paris)
    "matonge",     # quartier de Bruxelles et de Kinshasa
    "stains", "noisy", "colombes", "mantes", "villeneuve", "angers", "nancy", "orleans",
    "sale",        # Salé (Maroc) : « sale »
    "rabat",       # « rabat » (verbe rabattre)
    "fes", "fez",  # « fes » (fesses), fez (chapeau)
    "casa",        # « casa » = maison (espagnol, italien, portugais)
    "safi",        # « safi » = « c'est bon / ça suffit » en darija
    "taza", "jadida", "tanja", "rif",
    "laayoune", "dakhla", "melilla", "ceuta",   # territoires disputés
    "kin",         # « kin » (famille en anglais, menton en néerlandais)
    "kamer",       # « kamer » = chambre en néerlandais
    "tamale", "tema", "praia", "faro", "palma", "rio", "fortaleza", "cayenne", "lima",
    "atlas",       # « lions de l'Atlas » : atlas = carte / livre
    "maghrib",     # aussi la prière du coucher du soleil
    "dam",         # « dam » (barrage) ; Amsterdam = « A'dam »
    "010", "020",  # indicatifs de Rotterdam et d'Amsterdam : nombres
    "1080", "1000", "93", "92", "94", "13",     # codes postaux et départements : nombres
    "queens", "phoenix", "austin", "orlando", "virginia", "carolina", "georgia", "jersey",
    "florence", "sofia", "sydney", "perth", "rosario", "salvador", "victoria", "leon", "medea",
    "ariana", "jeremie", "kati", "jos", "eko", "yop", "cali",
    "crete",       # « crête »
    "genes",       # Gênes : « gènes »
    "bale", "berne",   # « balle » / « en berne »
    "essen",       # « essen » = manger (allemand), frênes (néerlandais)
    "cologne",     # eau de Cologne
    "roma",        # aussi le nom d'un peuple (mot ethnique)
    "hoboken",     # Hoboken : Anvers et New Jersey
    # ville dans deux pays
    "vienne",      # Autriche et France (Isère)
    "saintdenis",  # Seine-Saint-Denis et La Réunion
    "saintgilles", "saintpierre", "saintlouis", "valence", "valencia", "granada", "cordoba",
    "cartagena", "santiago", "toledo", "tripoli", "alexandria", "kingston", "birmingham",
    "newcastle", "brest", "benin", "waterloo",
}


def _split(words):
    """« anvers:fr antwerp:en ville » → [(mot, langue)]"""
    out = []
    for item in words.split():
        w, _, lang = item.partition(":")
        out.append((key(w), lang or "fr/en/nl"))
    return out


def places():
    """[(mot, emoji, type, langue, source)] : villes, argot des pays, indicatifs."""
    out = []
    for code, words in CITIES.items():
        for w, lang in _split(words):
            out.append((w, flag(code), "ville", lang, "Nom de ville (CLDR/Wikipédia)"))
    for emoji, words in COUNTRY_SLANG.items():
        for w, lang in _split(words):
            out.append((w, emoji, "argot-pays", lang, "Surnom courant du pays/de la ville dans le rap"))
    try:
        from phonenumbers.data import _COUNTRY_CODE_TO_REGION_CODE as real
    except ImportError:
        real = None
    for num, code in PHONE.items():
        if real is not None:
            assert real.get(int(num), ("",))[0] == code, f"indicatif {num} ≠ {code}"
        out.append((num, flag(code), "indicatif", "fr/en/nl", "Indicatif téléphonique (phonenumbers / UIT)"))
    for num, code in DOM.items():
        out.append((num, flag(code), "indicatif", "fr", "Numéro de département d'outre-mer (rap FR)"))
    bad = [w for w, *_ in out if w in EXCLUDED]
    assert not bad, f"mots écartés présents : {bad}"
    # un même mot dans plusieurs langues : une seule ligne
    merged = {}
    for w, e, kind, lang, src in out:
        if (w, e) in merged:
            old = merged[(w, e)]
            langs = sorted(set(old[3].split("/")) | set(lang.split("/")), key=["fr", "en", "nl"].index)
            merged[(w, e)] = (w, e, kind, "/".join(langs), src)
        else:
            merged[(w, e)] = (w, e, kind, lang, src)
    return list(merged.values())
