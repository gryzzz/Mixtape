"""
Grand lexique des paroles → emojis (français, anglais, néerlandais, argot et rap compris).

Établi à partir des mots les plus fréquents des chansons pop, rap/drill/trap, R&B/afro
et nederpop/straattaal : thèmes qui reviennent le plus (amour, nuit, cœur, danse, argent,
fête, rue, police, drogue, armes…), avec leurs formes courantes (pluriel, féminin, verbes
conjugués, -ing / -ed, formes néerlandaises).

Règles :
- mots en minuscules ; les accents sont enlevés automatiquement ;
- pas de mot raciste, homophobe ou haineux ;
- pas de mot qui veut dire tout autre chose dans une des trois langues
  (ex. « car » = parce que, « door » = à travers, « die » = ce/cette en néerlandais).
Utilisé par tools/emojis.py. Les listes plus anciennes (GROUPS, RAP) passent avant.
"""

LEXICON = [
    # ── Amour, cœur, relations ─────────────────────────────────
    ("❤️", "amour amours aimes aimez aimons aiment aimais aimait aime adore adorer adores adoree "
           "loving loved loves lovely luv lovin mylove amore amor te quiero "
           "liefje lieverd schat schatje verliefd hou houdt houden "
           "bb bae boo babygirl babe chérie cheri cherie mi corazon habibi habibti hayati "
           "valentine romance romantique romantic passion"),
    ("💕", "couple couples ensemble together samen relation relationship relatie "
           "copine copain meuf meufs gadji gow wife wifey husband mari epouse femme vrouw vriendin vriend "
           "girlfriend boyfriend mijn bae bebou bebou"),
    ("💔", "rupture breakup brisee brises cassee casse cœurbrise heartbroken "
           "trahi trahie trahison betrayed betrayal verraad verraden ex exes "
           "quitte quittee quitter partie parti leave leaving left verlaten "
           "solitude lonely lonelier eenzaam manque manques miss missing mis gemist"),
    ("💍", "mariage marier marie bague bagues ring rings wedding married marry trouwen bruiloft fiance fiancee"),
    ("😍", "beaute belles beau beaux magnifique sublime canon bombe gorgeous beautiful pretty cute baddie "
 "mooi mooie knap knappe lekker lekkere wow fine shawty mami mamacita bonita linda"),
    ("💋", "bisous embrasse embrasser embrasses kisses kissing kissed kussen zoen zoenen bouche lèvres levres lippen"),
    ("🔥", "chaude chauds brulant brulante enflamme enflammer flammes feux incendie fuego caliente "
 "burns burned burnt hot heat heater fire fires fired blaze blazing brand flame "
 "heet heter vuur vlammen brandt branden fireee "),
    ("🥵", "transpire sueur sweat sweating zweet zweten chaleur"),
    ("😘", "mwah bisou xoxo"),
    ("🫶", "kiffe kiffer kiffes kiffé kif kiff respect respecte merci thanks thank grateful dankbaar bedankt"),

    # ── Émotions ───────────────────────────────────────────────
    ("😭", "pleurs pleure pleures pleurent pleurait sanglots chagrin peine tristesse tristes "
           "cried cries weep weeping tear sad sadness sorrow "
           "huil huilt huilde verdriet tranen traan"),
    ("😢", "deprime depression deprimee down blues depressed verdrietig somber"),
    ("😤", "colere enerve enervé vener venere fache furieux furious angry mad madder pissed "
           "boos kwaad woest woedend razend seum rage rager raging"),
    ("😡", "haine haineux hate hated hater haters hating haat haten"),
    ("😱", "peur peurs effraye flippe flipper scared afraid fear fears frightened bang angst eng"),
    ("😰", "stress stresse stresser anxiete anxious anxiety nerveus nerves panique panic"),
    ("😊", "heureux heureuse joie content contente bonheur happy happiness joy smile smiling sourire souris "
           "blij gelukkig vrolijk lach lachen glimlach"),
    ("😂", "mdrr mdrrr ptdr lmao lmfao haha hahaha hihi rire rires rigole rigoler laughing laughed "
           "lachen lacht lachte grappig drole drôle funny"),
    ("😴", "fatigue fatigué fatigue tired sleepy moe dodo dormir dors dort dormais slaap slapen sleeping"),
    ("🤯", "fou folle fous crazy insane mental gek gestoord dingue ouf barge malade sick"),
    ("😈", "mechant mechante mechants mauvais vilain bad wicked evil kwaad slecht naughty"),
    ("🥺", "please stp svp sil plait alsjeblieft pls desole sorry pardon excuse sorry excuses"),
    ("🤔", "pourquoi why waarom question questions vraag reflechis think thinking thought denk denken"),
    ("🙄", "bref whatever ok okay boring ennui saoule soulant"),
    ("😏", "flirt flirter charme charmer seduire smooth"),
    ("🫡", "loyal loyaute loyalty fidele fidelite trouw honneur honor eer"),

    # ── Corps ──────────────────────────────────────────────────
    ("👀", "oeil oeils yeux regarde regardes regarder regardait vois voir voit vu vue "
           "eyes eye watch watching watched see seeing saw seen "
           "ogen oog kijk kijken keek zie zien zag"),
    ("👂", "ecoute ecouter ecoutes entends entendre listen listening hear heard hoor horen luister luisteren"),
    ("👄", "bouche mouth mond langue tongue tong"),
    ("✋", "main mains hand hands handen doigt doigts finger fingers vinger vingers"),
    ("🦶", "pied pieds feet foot voet voeten"),
    ("💪", "muscle muscles bras forts forte fort strength stronger strongest sterker kracht krachtig power puissance"),
    ("🧠", "tete tetes cerveau esprit pensee pensees pense penser penses head heads brain thoughts "
           "hoofd brein gedachten"),
    ("🩸", "sang saigne saigner sanglant bleed bleeding bloody bloed bloeden"),
    ("💀", "morts mourir meurt meurs mourrai crever creve tue tuer tues killed kill killing killer kills "
           "dies died dying death deaths dood doden vermoord skull crane"),
    ("🦴", "os bone bones bot botten"),

    # ── Temps, nuit, ciel, nature ──────────────────────────────
    ("🌙", "nuits soir soiree tonight nights evening late latenight avond vannacht nachten vanavond"),
    ("🌅", "matin aube aurore morning sunrise dawn ochtend morgen ochtends"),
    ("🌇", "coucher sunset crepuscule zonsondergang"),
    ("☀️", "soleils sunny sunlight zonnig zonnetje lumiere lumieres light lights licht"),
    ("⭐", "etoiles starlight starry sterretje"),
    ("🌌", "galaxie galaxy univers universe heelal cosmos"),
    ("🌧️", "pleut pleuvoir pluvieux raining rainy regent regenen orages storms onweer"),
    ("⛈️", "tonnerre thunder donder tempete tempest"),
    ("🌈", "arcenciel rainbow regenboog couleurs colors colours kleuren"),
    ("❄️", "neiges froide froids glacial frozen freeze freezing cold colder ijs koude bevroren"),
    ("🌊", "ocean oceans vagues mers seas golf golven"),
    ("🌳", "arbre arbres foret forest bos tree trees boom bomen"),
    ("🌸", "printemps spring lente fleurs flowers bloemen"),
    ("🍂", "automne autumn fall herfst"),
    ("🌍", "planete planet globe aarde terre"),
    ("⏳", "temps time times tijd attendre attends attend wait waiting waited wachten wacht "
           "minute minutes heures hours uur uren seconde secondes seconds"),
    ("📅", "jour jours journee day days dag dagen semaine week weekend weekends lundi vendredi friday saturday zaterdag"),
    ("🔙", "passe souvenir souvenirs memories memory herinnering herinneringen nostalgie nostalgia avant before"),
    ("♾️", "toujours always forever infinity eternel eternelle eternite eeuwig altijd jamais never nooit"),

    # ── Musique, fête, danse ───────────────────────────────────
    ("🎵", "musiques chansons song songs track tracks son sons beat beats melodies tune liedje liedjes nummer nummers"),
    ("🎤", "micros chante chanter chantes chanteur chanteuse sing singing sang singer zing zingen zangeres zanger "
           "rapper rappeur rappeurs rappe rapper mc mcs bars lyrics paroles teksten"),
    ("🎧", "casque headphones koptelefoon ecouteurs airpods playlist"),
    ("🎶", "refrains hook hooks couplets verses vibes vibe vibing groove sound"),
    ("🎸", "guitare guitar gitaar rock"),
    ("🥁", "batterie drums drum trommel bass basse"),
    ("🎹", "piano"),
    ("🕺", "danses dansez dansons dansent dansait dancefloor dances danced dancer dance danst danste "
           "bouge bouger bougez move moving moves shake twerk twerking wine whine"),
    ("💃", "danseuse dancer salsa bachata zouk kizomba"),
    ("🎉", "fetes party partys parties feestje feesten celebration celebrer celebrate fiesta"),
    ("🪩", "club clubs boite discotheque disco nightclub dancing"),
    ("🎂", "anniversaire birthday verjaardag"),

    # ── Alcool, drogues, fumée ─────────────────────────────────
    ("🍾", "champ champagne moet bouteilles teilles bottles flessen"),
    ("🍷", "vin vins wine wijn rose rouge"),
    ("🍺", "biere bieres beer beers bier pinte birri"),
    ("🥃", "whisky whiskey cognac rhum rum vodka gin tequila hennessy henny jack shots shot liquor alcohol drank "
           "alcool bourre bourré saoul drunk tipsy dronken zat bezopen"),
    ("🌿", "weed beuh herbe zeb zebi joint joints oinj spliff blunt blunts kush loud gas pot cannabis marijuana "
 "jonko jonkoe wiet hasj hash skunk"),
    ("💨", "fume fumer fumes fumee smoke smoking smoked smoker roken rook rookt rokers vape pipe"),
    ("💊", "pills pill cachets cachet perc percs percocet xan xanax molly ecstasy ecsta md mdma lsd acide"),
    ("❄️", "coke cocaine c0ke yayo snow"),
    ("🥤", "lean drank sprite codeine purple"),
    ("🚬", "clope clopes cigarette cigarettes cigarette sigaret sigaretten tabak tabakka"),

    # ── Argent, luxe, marques ──────────────────────────────────
    ("💸", "argent money monnaie cash dollars dollar euros euro thunes moula moulaga biff bif oseille "
           "billets billet liasses liasse pesos racks rack bands band guap bread cheese paper bag bags "
           "doekoe doekoes poen geld knaken pegels stack stacks flouze fric pognon blé tunes paye salaire salary"),
    ("💰", "riche riches richesse fortune millionnaire milliardaire millions million billion billions milliards "
           "rich richer wealthy loaded rijk rijker miljoen miljonair bank banks banque banco"),
    ("🤑", "benef benefice profit profits gagner gagne gagnes earn earning verdienen verdien"),
    ("💳", "carte card cards creditcard pinpas visa amex"),
    ("💎", "diamants diamonds diams ice iced icy rocks bijoux jewels jewelry chain bling chaines"),
    ("⌚", "rolex audemars piguet patek richard mille montre montres watch watches horloge"),
    ("👜", "gucci prada louis vuitton lv dior balenciaga chanel hermes fendi versace givenchy celine burberry moncler"),
    ("👟", "nike jordan jordans airforce air max tn requin requins yeezy yeezys adidas puma sneakers baskets "
           "kicks patta pattas schoenen"),
    ("👕", "sape sapes sapé sapée fringues outfit fit fits drip dripped kleren kleding clothes swag"),
    ("🧥", "doudoune manteau jacket coat jas canada goose stoneisland stone"),
    ("🕶️", "lunettes shades sunglasses zonnebril"),
    ("🏎️", "lambo lamborghini ferrari porsche maserati bugatti mclaren bolides speed vitesse racing race"),
    ("🚘", "gova bm bmw mercedes merco benz amg audi rs range rover bentley rolls royce tesla whip whips "
           "waggie wagen auto autos voiture voitures caisse ride riding"),
    ("🏍️", "moto motos becane bécane bike bikes tmax scooter scoot quad cross wheelie"),
    ("🛥️", "yacht yachts bateau boat"),
    ("✈️", "jet jets privejet avion avions planes vliegtuig vol vols voyage voyager travel vacation vakantie"),
    ("🏨", "hotel hotels palace suite penthouse"),
    ("🏰", "chateau castle kasteel manoir mansion villa"),

    # ── Rue, quartier, gang ────────────────────────────────────
    ("🏙️", "ville villes city cities stad steden rue rues street streets straat straten quartier quartiers "
           "hood hoods tieks tiek cite cites teci banlieue block blocks bloc blocs zone wijk buurt"),
    ("🏚️", "bendo bando trap traphouse binks four hall halls cage escalier"),
    ("🤝", "frere freres frérot frerot frero frelo khey kho poto potos pote potes reuf reufs bro bros brother brothers "
 "bruh broski broer broertje mattie matties gabber homie homies dawg dog fam family amis ami amie "
 "friends friend vrienden vriend gang team crew squad clan mif equipe"),
    ("👥", "gens people mensen monde foule crowd"),
    ("🐀", "balance balances balancer rat rats snitch snitches snitching verklikker"),
    ("🐍", "serpents traitres traitre fake fakes faux snakes snake slang slangen"),
    ("🦍", "gorille gorilla gorillas singe"),
    ("🐺", "loups wolves wolven"),
    ("🦅", "aigle eagle arend"),
    ("🐐", "goat goated chevre geit"),
    ("👑", "rois kings queens reines couronnes boss patron patrons chef baas bigboss leader"),

    # ── Police, prison, justice ────────────────────────────────
    ("🚨", "police policier policiers keuf keufs flic flics condé condés schmitt bac bleus "
           "cops cop feds fed popo twelve opps sirene sirenes sirens gyrophare "
           "politie agent agenten wout smeris scotoe"),
    ("⛓️", "prison zonzon taule cellule mitard placard barreaux jail jailed prison locked lockup "
           "bajes cel gevangenis chains chaine chaines"),
    ("🔒", "menottes cuffs handcuffs handboeien enferme enfermé locked"),
    ("⚖️", "juge juges tribunal proces avocat avocats judge court lawyer rechter rechtbank advocaat justice"),
    ("🏃", "cours courir cour courent fuite fuir fuis run running ran runner rennen ren rent vlucht"),

    # ── Violence, armes ────────────────────────────────────────
    ("🔫", "gun guns glock glocks kalash kalashnikov ak calibre calibres pistolet flingue flingues arme armes "
           "tirer tire tirs balle balles shoot shooting shooter shot shots bullet bullets strap straps pole "
           "stick sticks chop mac draco 9mm uzi mitraillette rafale "
           "wapen wapens blaffer schieten kogel kogels"),
    ("🔪", "couteau couteaux lame lames knife knives shank skeng blade mes messen"),
    ("💣", "bombe bombes bomb bombs explose exploser explosion boom"),
    ("💥", "bang pow boum boom crash"),
    ("⚔️", "guerre guerres war wars bataille batailles combat combats battle battles oorlog strijd"),
    ("👊", "bagarre bagarres embrouille embrouilles clash clashs baston bastons frappe frapper coup coups "
           "fight fights fighting punch punches beef ruzie vechten klap klappen"),
    ("🎯", "cible cibles target targets viser vise aim doel doelen objectif objectifs"),
    ("🩹", "blesse blessé blessure blessures hurt hurting wound wounds pijn gewond"),

    # ── Travail, ambition, réussite ────────────────────────────
    ("⛏️", "charbon charbonne charbonner charbonnes grind grinding grinder hustle hustling hustler hustlers"),
    ("💼", "taff taffe taffer boulot travail travailler travaille bosser bosse business work working worked "
           "werk werken werkt job jobs zaken"),
    ("🏆", "gagne gagner gagnant victoire victoires champion champions win wins winning won winner "
           "winnen gewonnen kampioen trophee trophy"),
    ("📈", "monte monter monté reussir reussi reussite succes success successful rise rising grow growing "
           "level up upgrade top sommet top10 omhoog groei"),
    ("📉", "chute chuter tomber tombe tombé fall falling fell crash vallen gevallen"),
    ("🥇", "premier premiere numero first number one eerste nummer"),
    ("💯", "vrai vraie vrais real realest echt waar sah wallah wollah wolla legit facts"),
    ("🔝", "best meilleur meilleurs meilleure beste"),

    # ── Rap / studio / scène ───────────────────────────────────
    ("🎙️", "studio studios freestyle freestyles enregistre enregistrer record recording opname"),
    ("💿", "album albums disque disques platine platines certif certifié certifie mixtape ep vinyl"),
    ("📀", "or gold goud double platinum diamond diamant"),
    ("📺", "tele tv television televisie clip clips video videos"),
    ("📱", "telephone telephones phone phones iphone tel portable bigo okkie mobiel gsm insta instagram snap snapchat "
           "tiktok twitter facebook dm dms story stories followers abonnés"),
    ("📸", "photo photos pic pics picture pictures foto fotos selfie flash flashs camera cameras paparazzi"),
    ("🌟", "celebre fame famous celebrity star superstar beroemd bekend"),

    # ── Lieux, voyages ─────────────────────────────────────────
    ("🏠", "maison maisons home house houses huis thuis osso appart appartement apart chambre room kamer"),
    ("🛏️", "lit lits bed beds draps sheets"),
    ("🏖️", "plage plages beach beaches strand vacances holiday holidays"),
    ("🌴", "bled miami marbella palmiers palmier ibiza bali tropic tropical"),
    ("🏝️", "ile iles island islands eiland"),
    ("🏔️", "montagne montagnes mountain mountains berg bergen"),
    ("🗼", "paris"),
    ("⚓", "marseille"),
    ("🗽", "newyork nyc brooklyn bronx harlem"),
    ("🌉", "london londres"),

    # ── Religion, ciel, destin ─────────────────────────────────
    ("🙏", "dieu dieux allah god lord heer jesus jezus bismillah inchallah inshallah hamdoulah hamdoullah hamdulillah "
           "mashallah subhanallah amen amin priere prieres prie prier pray prayer prayers praying bid bidden gebed "
           "blessed blessing blessings beni benie gezegend"),
    ("😇", "anges paradis heaven hemel saint sainte holy heilig pure innocent"),
    ("😈", "diables enfer hell hel satan demons demon duivels"),
    ("⚰️", "cercueil tombe tombes grave graves funeral enterrement begrafenis rip"),
    ("🍀", "chance lucky luck geluk destin destiny lot karma"),

    # ── Nourriture ─────────────────────────────────────────────
    ("🍔", "manger mange miam food eat eating eten burger burgers mcdo mcdonalds kfc"),
    ("🍕", "pizza pizzas"),
    ("🍫", "chocolat chocolate chocolade"),
    ("🍒", "cerise cherry cherries kers"),
    ("🍑", "peche peach booty"),
    ("🍯", "miel honey honing sweet sucre sugar suiker"),
    ("🧃", "jus juice sap"),

    # ── Animaux ────────────────────────────────────────────────
    ("🐶", "chien chiens dog dogs doggy hond honden"),
    ("🐱", "chat chats kitty kitten poes"),
    ("🐦", "oiseau oiseaux bird birds vogel vogels"),
    ("🦋", "papillon papillons butterfly butterflies vlinder vlinders"),
    ("🦈", "requin shark sharks haai"),
    ("🐉", "dragon dragons draak"),
    ("🐎", "cheval chevaux horse horses paard paarden"),

    # ── Insultes et jurons (aucun mot raciste, homophobe ou haineux) ──
    ("🤬", "putain merde connard connards connasse batard batards enfoire enfoires fdp ntm "
           "bitch bitches fuck fucking fucked motherfucker damn shit hell bullshit asshole ass "
           "kut kanker tering klootzak lul eikel godverdomme verdomme shit kak "
           "hoe hoes salope pute"),
    ("🖕", "nique niquer niquez ntm fuckoff middle"),
    ("💩", "caca crap stront poep"),
    ("🤡", "clown clowns bouffon bouffons tocard tocards guignol guignols joke jokes clownen"),

    # ── Famille, école, sport, divers ─────────────────────────
    ("🔥", "fire flame heat sauce banger bangers hit hits tube tubes"),
    ("👋", "wesh salut salam salem hello hey hi yo hola hallo hoi doei bye ciao adios"),
    ("🤫", "chut shh secret secrets silence geheim stil"),
    ("🗣️", "parle parler parles parlent dit dire dis disent talk talking talked say saying said praat praten zeg zeggen"),
    ("🚶", "marche marcher marches walk walking walked loop lopen"),
    ("⬆️", "haut high higher highest hoog hoger"),
    ("👶", "bebe bebes enfant enfants petit petits gosse gosses gamin gamins kid kids child children "
           "kinderen kindje baby babies"),
    ("👩‍👦", "mere mama maman mamie mom mommy mother mothers moeder moeders mam mama ma"),
    ("👨", "pere papa daron dad daddy father vader pa"),
    ("👴", "vieux grandpere grandmere opa oma old older oud ouder"),
    ("🏫", "ecole ecoles college lycee fac school schools scoro"),
    ("⚽", "foot football ballon ballons soccer voetbal bal match psg barca real madrid"),
    ("🏀", "basket basketball nba ballin baller ballers"),
    ("🥊", "boxe boxeur boxer boxing boksen ring knockout ko"),
    ("🎰", "casino pari paris jackpot poker gokken"),
    ("🎁", "cadeau cadeaux present presents cadeautje"),
    ("💡", "idee idees idea ideas idee"),
    ("🗝️", "cles keys sleutels"),
    ("🚪", "porte portes deur deuren"),
    ("🪞", "miroir mirror spiegel reflet reflection"),
    ("🧊", "glacon glacons cube cubes"),
    ("💧", "eau water watertje goutte drops druppel"),
    ("🌫️", "brouillard fog mist fumée"),
]

# Mots qui veulent dire autre chose dans une des trois langues, ou trop vagues : jamais d'emoji.
REMOVE = set("""
rouge te mi mijn partie parti left mis fine brand down ok okay bref whatever bot fall son sang
wine whine shot shots loud gas pot pipe c0ke purple bread cheese band tunes mille richard watch watches
louis celine air max fit fits canada goose stone stoneisland bm rs range rover rolls royce cross suite four
balance balances balancer faux bac bleus twelve fed cours cour rent pole stick sticks chop mac 9mm lame
mes up top10 one or double tel story stories apart london bid pure grave graves lot chat chats hoe hoes
middle petit petits ma pa real madrid paris present presents
""".split())

# Mots très courants : un emoji seulement s'il reste de la place sur la ligne.
WEAK_LEX = {
    "👀": "regarde regardes regarder regardait vois voir voit vu vue see seeing saw seen watch watching watched "
          "kijk kijken keek zie zien zag look looking looked",
    "🗣️": "parle parler parles parlent dit dire dis disent talk talking talked say saying said praat praten zeg zeggen",
    "🚶": "marche marcher marches walk walking walked loop lopen",
    "⏳": "temps time times tijd attendre attends attend wait waiting waited wachten wacht minute minutes "
          "heures hours uur uren seconde secondes seconds",
    "📅": "jour jours journee day days dag dagen semaine week weekend weekends",
    "🔙": "avant before vroeger",
    "♾️": "toujours always forever jamais never nooit altijd",
    "👥": "gens people mensen foule crowd",
    "🥇": "premier premiere first eerste",
    "🔝": "best meilleur meilleurs meilleure beste",
    "⬆️": "haut high higher highest hoog hoger",
    "👴": "vieux old older oud ouder",
    "👋": "wesh salut salam salem hello hey hi yo hola hallo hoi doei bye ciao adios",
    "💪": "fort forte forts",
    "🏠": "home",
}

_weak_words = {w for ws in WEAK_LEX.values() for w in ws.split()}
LEXICON = [(e, " ".join(w for w in ws.split() if w not in REMOVE and w not in _weak_words)) for e, ws in LEXICON]


# ════════════════════════════════════════════════════════════════════════
# Mots interdits : mots ethniques ou de « race », insultes racistes, homophobes
# ou haineuses. Ils ne donnent JAMAIS d'emoji, quelle que soit la liste d'où ils viennent.
# ════════════════════════════════════════════════════════════════════════
NEVER = set("""
rebeu rebeus rebeue rebeues beur beurs beurette beurettes renoi renois renoie renoies
babtou babtous toubab toubabs kahlouch kahlouche kahlouchs negro negros negre negres negresse
nigga niggas nigger niggers niggaz niga noich noiche chinetoque chinetoques bougnoule bougnoules
bicot bicots youpin youpins feuj feujs gaulois gauloise gwer gouer gwers obroni kaaskop kaaskoppen
roma arabe arabes bounty bamboula
pd pede pedes tarlouze tarlouzes tapette tapettes fiotte fiottes faggot faggots fag fags
flikker flikkers mietje ruggetuffer
""".split())
REMOVE |= NEVER

# ════════════════════════════════════════════════════════════════════════
# Corrections des anciennes listes (GROUPS, RAP, lexique) :
# DROP = mot retiré partout (il veut dire autre chose dans une des trois langues) ;
# FIXES = mot qui change d'emoji (le sens réel dans les paroles est autre).
# Ils passent AVANT tout le reste.
# ════════════════════════════════════════════════════════════════════════
DROP = {
    "singe": "peut servir d'insulte raciste", "monkey": "peut servir d'insulte raciste", "monkeys": "peut servir d'insulte raciste",
    "gorille": "peut servir d'insulte raciste", "gorilla": "peut servir d'insulte raciste", "gorillas": "peut servir d'insulte raciste",
    "noir": "peut désigner une personne", "black": "peut désigner une personne", "zwart": "peut désigner une personne",
    "leave": "« leave » = partir, pas une rupture", "leaving": "« leaving » = partir, pas une rupture",
    "balle": "ballon, franc ou munition", "mine": "« mine » (en) = à moi", "bombe": "arme ou compliment",
    "tombe": "tomber ou tombe", "tomber": "trop de sens", "falling": "« falling in love »", "vallen": "trop de sens",
    "grec": "plat ou nationalité",
    "golf": "golf = le sport en anglais, pas une vague (nl « golf »)",
    "tire": "anglais « tire » (pneu / fatigué)",
    "coup": "« tout à coup », « un coup de fil » : trop courant",
    "coups": "« coups de fil », « à coups de » : trop courant",
    "court": "« court » = petit / il court (fr)",
    "sons": "anglais « sons » (fils)",
    "vol": "« vol » = vol (voleur) en français",
    "vols": "« vols » = cambriolages en français",
    "bang": "néerlandais « bang » = avoir peur ; anglais « bang » = coup de feu",
    "lit": "« lit » (fr) ≠ « lit » (en, génial)",
    "peche": "« péché » / « pêche » / « pêche (fruit) »",
    "loop": "anglais « loop » (boucle)",
    "porte": "« je porte », « il porte » : verbe très courant",
    "portes": "« tu portes » : verbe très courant",
    "houden": "néerlandais « houden » = tenir (« houden van » = aimer)",
    "houdt": "néerlandais « houdt » = tient",
    "marie": "prénom Marie",
    "linda": "prénom Linda",
    "fired": "anglais « fired » = viré",
    "peine": "« à peine » : trop courant",
    "content": "anglais « content » (contenu)",
    "main": "anglais « main » (principal)",
    "crane": "anglais « crane » (grue)",
    "late": "anglais « late » = en retard",
    "morgen": "néerlandais « morgen » = demain (surtout)",
    "coucher": "« se coucher », « coucher avec »",
    "spring": "anglais / néerlandais « spring » = sauter",
    "lente": "« lente » = pas rapide (fr)",
    "passe": "« il se passe », « passe-moi » : verbe très courant",
    "champ": "« champ » (champion / champ de blé)",
    "jack": "prénom Jack",
    "race": "« race » (fr) : mot à éviter",
    "slang": "anglais « slang » = argot, pas un serpent",
    "number": "anglais « number » = numéro de téléphone le plus souvent",
    "range": "« range ta chambre » / anglais « range »",
    "sang": "anglais « sang » = a chanté",
    "moet": "néerlandais « moet » = doit (« ik moet »)",
    "zat": "néerlandais « zat » = était assis",
    "waar": "néerlandais « waar » = où (surtout)",
    "top": "trop vague",
    # ── Relecture complète (deuxième passage) ──
    "connard": "insulte qui vise une personne",
    "connards": "insulte qui vise une personne",
    "connasse": "insulte qui vise une personne",
    "batard": "insulte qui vise une personne",
    "batards": "insulte qui vise une personne",
    "enfoire": "insulte qui vise une personne",
    "enfoires": "insulte qui vise une personne",
    "fdp": "insulte qui vise une personne",
    "ntm": "insulte qui vise une personne",
    "bitch": "insulte qui vise une personne",
    "bitches": "insulte qui vise une personne",
    "motherfucker": "insulte qui vise une personne",
    "asshole": "insulte qui vise une personne",
    "klootzak": "insulte qui vise une personne",
    "lul": "insulte qui vise une personne",
    "eikel": "insulte qui vise une personne",
    "salope": "insulte qui vise une personne",
    "pute": "insulte qui vise une personne",
    "bouffon": "insulte qui vise une personne",
    "bouffons": "insulte qui vise une personne",
    "tocard": "insulte qui vise une personne",
    "tocards": "insulte qui vise une personne",
    "guignol": "insulte qui vise une personne",
    "guignols": "insulte qui vise une personne",
    "kut": "insulte à connotation sexuelle",
    "nique": "insulte à connotation sexuelle",
    "niquer": "insulte à connotation sexuelle",
    "niquez": "insulte à connotation sexuelle",
    "kanker": "maladie employée comme juron (nl)",
    "tering": "maladie employée comme juron (nl)",
    "ass": "sexuel ou suggestif",
    "booty": "sexuel ou suggestif",
    "peach": "sexuel ou suggestif",
    "doggy": "sexuel ou suggestif",
    "banane": "peut servir d'insulte raciste",
    "bananes": "peut servir d'insulte raciste",
    "banana": "peut servir d'insulte raciste",
    "bananas": "peut servir d'insulte raciste",
    "ete": "« été » = participe passé, « vous êtes » : bien plus fréquents que la saison",
    "lean": "« lean on me » (en)",
    "pack": "« pack my bags » (en)",
    "hit": "« hit my phone » (en), trop vague",
    "hits": "« hit my phone » (en), trop vague",
    "snap": "« ik snap het » (nl) = comprendre",
    "proces": "« process » (en) après retrait du s",
    "tirer": "« tirer un trait », « se tirer » : verbe très courant",
    "numero": "« ton numéro » (téléphone)",
    "mind": "« never mind » (en)",
    "placard": "placard, cage : trop vagues",
    "cage": "placard, cage : trop vagues",
    "lames": "lames : trop proche de l'automutilation",
    "zebi": "insulte ou délation, trop vague",
    "montre": "« montre-moi » : verbe très courant",
    "montres": "« montre-moi » : verbe très courant",
    "echt": "« echt niet » (nl) : trop courant",
    "trap": "« trap » = escalier (nl)",
    "escalier": "escalier : rangé en français",
    "rope": "corde : trop proche du suicide",
    "high": "« high heels », « so high » : flèche trompeuse", "higher": "flèche trompeuse", "highest": "flèche trompeuse",
    "arme": "néerlandais « arme » = pauvre ; rangé en français",
    "bled": "anglais « bled » = a saigné ; rangé en français",
    "bread": "argot (argent) ou pain : 🍞 en anglais",
    "trouwen": "« trouwens » (nl) = d'ailleurs, mot très courant",
}
FIXES = [
    ("😭", "pleure pleurer pleures pleurent pleurais pleuré cry crying cries cried tears larme larmes huilen huil huilt tranen traan", "pleurer n'est pas une rupture"),
    ("🤒", "malade malades sick ziek", "malade, pas choqué"),
    ("☁️", "ciel hemel", "le ciel, pas un ange"),
    ("🐶", "dog", "l'animal"),
    ("🕊️", "fly flying vliegen", "voler comme un oiseau"),
    ("🚲", "bike", "vélo"),
    ("🥶", "cold colder sheesh", "Argot : « cold » = impressionnant / sans pitié, « sheesh » s'écrit avec 🥶 (Wikipedia, List of Generation Z slang)"),
    ("💧", "drip dripped dripping drippin drippy", "Argot : drip = style vestimentaire, écrit avec 💧 (Wikipedia, List of Generation Z slang)"),
    ("💥", "boom", "Anglais « boom » (explosion) ; néerlandais « boom » = arbre, rare dans les paroles"),
    ("⚔️", "opps opp", "opp = adversaire / gang rival, pas la police (Wikipedia, List of Generation Z slang)"),
    ("💰", "moula oseille bag bags", "Argent : demande de l'utilisateur, 💰 = sac d'argent"),
    ("🍑", "ass", "« ass » = fesses"),
    ("❤️", "loves", "Anglais « loves » (aimer) bien plus courant que « lovés » (argent)"),
    ("🥀", "mourir meurs meurt mourrai crever creve dying died dies sterven", "mourir : fleur fanée, plus discret qu'une tête de mort"),
    ("💭", "souvenir souvenirs memories memory herinnering herinneringen nostalgie nostalgia", "un souvenir, pas la flèche « retour »"),
    ("😋", "lekker lekkere", "néerlandais « lekker » = bon, agréable"),
    ("👵", "grandmere oma", "grand-mère"),
]

# ════════════════════════════════════════════════════════════════════════
# Nouveaux mots (argot FR / BE, argot US / UK, straattaal, mots courants).
# (emoji, mots, langue, source). Ajoutés après tout le reste : un mot déjà rangé
# garde son emoji (sauf FIXES). Sources principales :
#   EN : https://en.wikipedia.org/wiki/List_of_Generation_Z_slang
#   FR : https://www.demotivateur.fr/article/argot-nouveau-vocabulaire-expression-jeune-guide-dictionnaire-6236
#        et le Wiktionnaire (Catégorie:Termes argotiques en français)
#   BE : https://cohabs.com/blog/typical-brusseleir-expressions-you-need-to-know
#   NL : https://onzetaal.nl/uploads/onderwijs/Antwoorden_straattaal-quiz.pdf
#        https://www.mijnwoordenboek.nl/dialect/Rotterdamse%20straattaal
# ════════════════════════════════════════════════════════════════════════
_W = "https://en.wikipedia.org/wiki/List_of_Generation_Z_slang"
_F = "https://www.demotivateur.fr/article/argot-nouveau-vocabulaire-expression-jeune-guide-dictionnaire-6236"
_WK = "https://fr.wiktionary.org/wiki/Catégorie:Termes_argotiques_en_français"
_B = "https://cohabs.com/blog/typical-brusseleir-expressions-you-need-to-know"
_N = "https://onzetaal.nl/uploads/onderwijs/Antwoorden_straattaal-quiz.pdf"
_R = "https://www.mijnwoordenboek.nl/dialect/Rotterdamse%20straattaal"
_D = "Sens courant (dictionnaire)"

NEW = [
    # ── Argot anglais (US / UK / Gen Z) ──
    ("🧢", "cap capping capper cappin", "en", _W + " (cap = mentir ; « no cap » = sans mentir)"),
    ("💅", "slay slayed slaying slays diva", "en", _W + " (slay = assurer)"),
    ("🤨", "sus sussy suspicious", "en", _W + " (sus = suspect)"),
    ("🤨", "louche chelou zarbi", "fr", _WK + " (chelou = bizarre)"),
    ("🧂", "salty", "en", _W + " (salty = aigri, rancunier)"),
    ("😏", "rizz rizzler", "en", _W + " (rizz = charme)"),
    ("🥰", "pookie", "en", _W + " (pookie = surnom affectueux)"),
    ("😐", "mid", "en", _W + " (mid = moyen, bof)"),
    ("🤫", "lowkey", "en", _W + " (lowkey = discrètement)"),
    ("🤪", "tweaking tweakin", "en", _W + " (tweaking = agir bizarrement)"),
    ("☕", "tea", "en", _W + " (tea = potins) ; ☕"),
    ("👻", "ghosted ghosting", "en", _W + " (ghost = disparaître sans prévenir)"),
    ("💯", "deadass frfr ong valid", "en", _W + " (deadass / frfr / on god = sérieusement)"),
    ("🤝", "blud bruv mandem gng", "en", _W + " (blud, bruv = frère / pote)"),
    ("😍", "gyal peng", "en", "Argot UK : gyal = fille, peng = beau / belle"),
    ("👋", "wagwan", "en", "Argot UK / jamaïcain : « what's going on » = salut"),
    ("🔫", "blicky blick chopper choppa", "en", "Argot drill : blick, chopper = arme"),
    ("🥷", "skimask", "en", "Argot drill : cagoule (ski mask)"),
    ("🌿", "zaza", "en", "Argot US : zaza = weed de qualité"),
    ("🔥", "slaps bussin", "en", _W + " (slaps / bussin = excellent)"),
    ("🥴", "geeked", "en", _W + " (geeked = défoncé / surexcité)"),
    ("🤥", "liar liars lies lying", "en", _D + " : mensonge"),
    # ── Argot français / rap FR ──
    ("💸", "khaliss khalis biftons bifton", "fr", _WK + " (khaliss = argent)"),
    ("🥃", "tise tiser tisé", "fr", _F + " (la tise = l'alcool)"),
    ("🌿", "bedo bedos pilon pilons teuchi", "fr", _WK + " (bédo = joint, teuchi = shit)"),
    ("💊", "taz", "fr", _WK + " (taz = ecstasy)"),
    ("🔥", "dinguerie chanme peufra masterclass", "fr", _F + " (chanmé, de la peufra = trop bien)"),
    ("🤯", "dingue dingo", "fr", _D + " : fou"),
    ("😤", "yomb rageux rageuse", "fr", _F + " (yomb = énervé)"),
    ("🙄", "relou", "fr", _WK + " (relou = lourd, pénible)"),
    ("😂", "golri jpp xptdr mdrrr", "fr", _F + " (c'est golri = c'est drôle)"),
    ("😎", "oklm bg tranquillou", "fr", _F + " (OKLM = au calme)"),
    ("🤥", "mytho mythos mythomane crari mensonge mensonges menteur menteuse", "fr", _F + " (faire crari = faire semblant)"),
    ("💪", "deter", "fr", _F + " (déter = motivé)"),
    ("🐀", "poucave poucaves poukave indic", "fr", _WK + " (poucave = balance, mouchard)"),
    ("😏", "chiner", "fr", _F + " (chiner = draguer)"),
    ("😘", "pecho", "fr", _WK + " (pécho = embrasser, séduire)"),
    ("😴", "pioncer pionce", "fr", _WK + " (pioncer = dormir)"),
    ("🍔", "grailler graille", "fr", _F + " (grailler = manger)"),
    ("😍", "zouz", "fr", _F + " (une zouz = une fille)"),
    ("🌪️", "zbeul bordel", "fr", _WK + " (zbeul = désordre, chaos)"),
    ("🤫", "soumsoum", "fr", _F + " (en soumsoum = discrètement)"),
    ("🤷", "balec osef jsp", "fr", _F + " (balec = je m'en fous)"),
    ("💸", "bicrave bicraver bicraveur", "fr", _F + " (bicrave = vendre sous le manteau)"),
    ("🚨", "baqueux", "fr", _WK + " (baqueux = policier de la BAC)"),
    ("🤝", "sahbi srab", "fr", "Darija : sahbi = mon ami, srab = les potes"),
    ("🙏", "machallah starfoullah astaghfirullah hamdoulillah", "fr", "Arabe : formules religieuses courantes"),
    ("😈", "sheitan chitane chaytane", "fr", "Arabe : sheitan = le diable"),
    ("😇", "jannah janna", "fr", "Arabe : jannah = le paradis"),
    # ── Argot belge / bruxellois ──
    ("😂", "zwanze", "fr", _B.replace("typical-brusseleir-expressions-you-need-to-know", "") + " (zwanze = humour bruxellois)"),
    ("🌧️", "drache", "fr", _B + " (drache = grosse averse)"),
    ("🤝", "fieu", "fr", _B + " (fieu = mec, pote)"),
    ("😎", "tof", "nl", _B + " (tof = super)"),
    ("🤯", "amai", "fr/nl", _B + " (amaï = waouh)"),
    ("🏠", "kot", "fr", "Belgique : kot = chambre d'étudiant"),
    # ── Straattaal (néerlandais) ──
    ("💸", "mula floes mbongo doezoe barkie", "nl", _R + " (mula, floes, mbongo = geld)"),
    ("👊", "fittie fitties beefen", "nl", _N + " (fittie = ruzie, gevecht)"),
    ("🤝", "drerrie drerries swa kardash bradda niffo", "nl", _N + " / " + _R + " (drerrie, swa, kardash = vriend)"),
    ("❤️", "dushi", "nl", _N + " (dushi = schatje)"),
    ("🥴", "loesoe", "nl", _N + " (loesoe = kwijt, dronken)"),
    ("😂", "fatoe", "nl", _N + " (fatoe = grap)"),
    ("👋", "ewa fawaka faka wajo", "nl", _N + " (ewa, fawaka = hoi, hoe gaat het)"),
    ("🚨", "wouten juut", "nl", _R + " (wouten, juut = politie)"),
    ("🔫", "gannu", "nl", _R + " (gannu = pistool)"),
    ("🎉", "ollo", "nl", _R + " (ollo = feest)"),
    ("😍", "chimeid chicky", "nl", _R + " (chimeid, chicky = mooi meisje)"),
    ("👀", "skiemen", "nl", _R + " (skiemen = kijken)"),
    ("🚘", "wagie", "nl", "https://onzetaal.nl/tijdschrift/04-2023/artikel/de-taal-van-de-onderwereld (wagie = auto)"),
    ("💨", "blowen blowtje", "nl", _D + " : blowen = wiet roken"),
    # ── Mots courants qui manquaient (FR / EN / NL) ──
    ("🎄", "noel christmas xmas kerst kerstmis sapin", "fr/en/nl", _D + " : Noël"),
    ("🚲", "velo velos fiets bicycle", "fr/en/nl", _D + " : vélo"),
    ("🚆", "trein", "nl", _D + " : train (« train » écarté : « en train de »)"),
    ("🚇", "metro", "fr/en/nl", _D + " : métro"),
    ("🚕", "taxi uber", "fr/en/nl", _D + " : taxi"),
    ("🚌", "bus", "fr/en/nl", _D + " : bus"),
    ("☕", "cafe coffee koffie", "fr/en/nl", _D + " : café"),
    ("🍬", "bonbon bonbons candy snoep", "fr/en/nl", _D + " : bonbon"),
    ("🎂", "gateau cake taart", "fr/en/nl", _D + " : gâteau"),
    ("🍗", "poulet chicken", "fr/en", _D + " : poulet"),
    ("🌮", "tacos", "fr/en", _D + " : tacos"),
    ("🥙", "kebab durum", "fr/en/nl", _D + " : kebab"),
    ("🍟", "frites fries friet", "fr/en/nl", _D + " : frites"),
    ("🍣", "sushi sushis", "fr/en/nl", _D + " : sushi"),
    ("😒", "jaloux jalouse jalousie jealous jealousy jaloers jaloezie envieux", "fr/en/nl", _D + " : jalousie"),
    ("😳", "honte shame schaamte timide shy verlegen", "fr/en/nl", _D + " : honte, gêne"),
    ("🤗", "calin calins hug hugs knuffel knuffelen", "fr/en/nl", _D + " : câlin"),
    ("🤞", "promesse promesses promise promised belofte espoir hope", "fr/en/nl", _D + " : promesse, espoir"),
    ("💯", "verite truth waarheid", "fr/en/nl", _D + " : vérité"),
    ("💤", "dromen dreaming reves", "fr/en/nl", _D + " : rêver"),
    ("👑", "trone throne troon", "fr/en/nl", _D + " : trône"),
    ("🐅", "tigre tiger tijger tigers", "fr/en/nl", _D + " : tigre"),
    ("🐒", "monkey monkeys", "en", _D + " : singe"),
    ("👠", "talons heels louboutin", "fr/en", _D + " : talons"),
    ("🐊", "lacoste crocodile krokodil", "fr/en/nl", "Lacoste = le crocodile"),
    ("💨", "chicha shisha hookah waterpijp", "fr/en/nl", _D + " : chicha"),
    ("🕌", "mosquee mosque moskee", "fr/en/nl", _D + " : mosquée"),
    ("🌙", "ramadan", "fr/en/nl", _D + " : ramadan"),
    ("📖", "coran quran koran bible bijbel", "fr/en/nl", _D + " : livre saint"),
    ("⛪", "eglise church kerk", "fr/en/nl", _D + " : église"),
    ("🕋", "mecque mecca mekka hajj omra umrah", "fr/en/nl", _D + " : La Mecque"),
    ("📱", "facetime whatsapp", "fr/en/nl", _D + " : téléphone"),
    ("📺", "youtube netflix", "fr/en/nl", _D + " : vidéo"),
    ("🎮", "playstation ps5 ps4 fortnite gta manette", "fr/en/nl", _D + " : jeu vidéo"),
    ("🥊", "mma ufc", "fr/en/nl", _D + " : combat"),
    ("💪", "gym muscu", "fr/en/nl", _D + " : salle de sport"),
    ("🎧", "dj", "fr/en/nl", _D + " : DJ"),
]
