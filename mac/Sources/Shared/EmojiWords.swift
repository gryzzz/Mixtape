// Fichier généré par tools/emojis.py : ne pas modifier à la main.
import Foundation

/// Un emoji et l'indice du mot de la ligne qui le fait jaillir.
struct EmojiPick: Equatable, Hashable {
    let index: Int
    let emoji: String
}

/// Façon dont un emoji bouge quand il jaillit.
enum EmojiMotion: String { case pop, beat, flicker, fall, drive, rain, sway, shake }

/// Mots des paroles qui font jaillir un emoji (FR / EN / NL, rap et argot compris).
enum EmojiWords {
    /// Le mouvement de cet emoji : le cœur bat, la flamme vacille, la pluie tombe…
    static func motion(_ emoji: String) -> EmojiMotion { motions[emoji] ?? .pop }

    private static let motions: [String: EmojiMotion] = ["⏰": .shake, "☀️": .flicker, "☔": .fall, "⚔️": .shake, "⚡": .flicker, "⛄": .fall, "⛵": .drive, "✈️": .drive, "✨": .flicker, "❄️": .fall, "❤️": .beat, "⭐": .flicker, "🌈": .sway, "🌊": .sway, "🌙": .sway, "🌟": .flicker, "🌠": .flicker, "🌧️": .fall, "🌪️": .shake, "🌴": .sway, "🌷": .sway, "🌸": .fall, "🌹": .sway, "🌺": .sway, "🌻": .sway, "🍂": .fall, "🍃": .sway, "🍾": .rain, "🎁": .rain, "🎆": .flicker, "🎈": .rain, "🎉": .rain, "🎊": .rain, "🎵": .sway, "🎶": .sway, "🎷": .sway, "🎸": .sway, "🎹": .sway, "🎺": .sway, "🏃": .drive, "🏍️": .drive, "🏎️": .drive, "🏖️": .sway, "🐎": .drive, "👊": .shake, "👋": .sway, "👻": .shake, "💀": .shake, "💃": .sway, "💋": .beat, "💍": .beat, "💎": .rain, "💐": .sway, "💓": .beat, "💔": .fall, "💕": .beat, "💘": .beat, "💡": .flicker, "💤": .sway, "💥": .flicker, "💦": .fall, "💧": .fall, "💪": .shake, "💫": .flicker, "💰": .rain, "💵": .rain, "💸": .rain, "📞": .shake, "📱": .shake, "🔔": .shake, "🔥": .flicker, "🕊️": .sway, "🕯️": .flicker, "🕺": .sway, "🖤": .beat, "😈": .shake, "😍": .beat, "😘": .beat, "😡": .shake, "😢": .fall, "😤": .shake, "😨": .shake, "😭": .fall, "😱": .shake, "😴": .sway, "🚀": .drive, "🚁": .drive, "🚆": .drive, "🚇": .drive, "🚌": .drive, "🚕": .drive, "🚗": .drive, "🚘": .drive, "🚙": .drive, "🚚": .drive, "🚢": .drive, "🚤": .drive, "🚨": .shake, "🚲": .drive, "🛴": .drive, "🛹": .drive, "🤑": .rain, "🤬": .shake, "🥀": .sway, "🥁": .shake, "🥰": .beat, "🥶": .shake, "🦋": .sway, "🧨": .flicker, "🩸": .fall, "🪂": .fall]

    /// Petits mots qui trahissent la langue d'une ligne.
    private static let markers: [String: Set<String>] = [
        "en": ["all", "and", "are", "be", "been", "can", "cant", "dont", "for", "from", "get", "gonna", "got", "have", "he", "her", "his", "how", "i", "if", "im", "it", "its", "just", "know", "my", "not", "of", "our", "she", "that", "the", "they", "this", "to", "wanna", "was", "what", "when", "with", "you", "your", "youre"],
        "fr": ["ai", "as", "au", "avec", "ces", "cest", "cette", "comme", "dans", "des", "du", "elle", "elles", "est", "et", "fait", "il", "ils", "jai", "la", "le", "les", "leur", "mais", "mes", "moi", "mon", "notre", "nous", "ou", "pas", "pour", "quand", "que", "qui", "sa", "sans", "ses", "suis", "sur", "tes", "toi", "ton", "tu", "une", "votre", "vous"],
        "nl": ["als", "ben", "bij", "dan", "dat", "de", "deze", "een", "er", "geen", "heb", "hebben", "heeft", "het", "hij", "hoe", "ik", "jij", "jou", "jouw", "kan", "maar", "met", "mij", "mijn", "moet", "naar", "niet", "nog", "om", "ook", "op", "te", "uit", "van", "voor", "wat", "we", "wij", "wil", "zij", "zijn", "zo"],
    ]

    /// Mots propres à une langue : utilisés seulement si la ligne est reconnue dans cette langue.
    /// (un emoji puis ses mots par ligne : un dictionnaire de cette taille ralentirait trop le compilateur)
    static let byLanguage: [String: [String: String]] = [
        "en": parse("""
            ⌚ rollie
            ⏰ clocks oclock
            ⏳ hourglass patience time wait waited waitin waiting
            ☀️ summertime sunrays
            ☁️ cloud clouds cloudy
            ☃️ snowman
            ☄️ comet meteor
            ☔ umbrella umbrellas
            ☕ espresso latte
            ☠️ poison poisonous toxic venomous
            ♟️ checkmate chess
            ♾️ endless eternal eternity forever infinite
            ⚓ anchor
            ⚔️ battlefield sword swords
            ⚙️ engine engines gears
            ⚠️ danger dangerous warning
            ⚡ electricity shock shocking thunder voltage
            ⚰️ casket coffin funerals
            ⚾ baseball
            ⛈️ storm storms stormy thunderstorm
            ⛓️ chain chained cuffed handcuffs jailhouse shackles
            ⛪ choir churches
            ⛰️ climb climbed climbin climbing hill hills mountain mountains mountaintop
            ⛲ fountain
            ⛵ sail sailed sailing sailor sails
            ⛷️ ski skiing
            ⛽ gasoline
            ✂️ scissors
            ✈️ airplane airplanes airport flight flights passport pilot
            ✉️ envelope letter letters
            ✌️ peace
            ✍️ write writer writin writing written wrote
            ✏️ pen pencil pens
            ✨ glitter glow glowin glowing glows magic magical shimmer shimmering sparkle sparkles sparkling twinkle
            ❄️ cold colder coldest icy snowflake snowflakes snowing snowy
            ❤️ beloved hearts lovers
            ⭐ superstar superstars
            🃏 poker
            🌀 hypnotize hypnotized spin spinnin spinning vertigo
            🌅 mornings
            🌇 dusk sundown sunsets
            🌈 rainbows
            🌉 bridge bridges
            🌊 shore shores surf surfing tidal tide tides underwater
            🌋 lava volcano volcanoes
            🌌 cosmic galaxies skies sky skyline
            🌍 worldwide
            🌎 america
            🌕 fullmoon
            🌙 moonlight moonlit nighttime overnight
            🌟 shine shined shines shinin shining shone
            🌠 constellation constellations shootingstar
            🌧️ pouring rained rainin rains
            🌪️ chaos hurricane hurricanes tornado whirlwind
            🌫️ foggy haze hazy misty
            🌮 taco
            🌱 grew grow growin growing grows seeds
            🌲 evergreen
            🌳 jungle woods
            🌴 palm palms paradise
            🌵 cactus
            🌷 garden gardens tulip tulips
            🌸 bloom blooming blossom flower springtime
            🌻 sunflower sunflowers
            🌼 daisies daisy
            🌿 ganja stoned weeds
            🍀 clover luckiest
            🍂 falling
            🍃 leaf
            🍄 mushroom mushrooms shrooms
            🍇 grape grapes
            🍊 oranges tangerine
            🍋 lemon lemonade lemons lime limes
            🍍 pineapple
            🍎 apple apples
            🍑 peaches peachy
            🍓 strawberries strawberry
            🍔 cheeseburger eatin hamburger hunger hungry
            🍜 noodles ramen soup
            🍝 pasta spaghetti
            🍞 bread dough toast
            🍦 icecream
            🍩 donut donuts
            🍪 cookie cookies
            🍬 candies sugar sugary sweets
            🍭 lollipop
            🍰 cake cakes
            🍳 breakfast chef cook cooked cookin cooking kitchen
            🍷 merlot wine
            🍸 cocktail cocktails martini
            🍹 margarita mojito
            🍻 brews
            🍼 lullabies
            🍽️ dinner feast restaurant supper
            🍾 bubbly
            🍿 popcorn
            🎀 ribbon
            🎁 gift gifts surprise surprises
            🎂 candles
            🎃 halloween pumpkin
            🎄 mistletoe
            🎅 santa
            🎆 firework fireworks
            🎈 balloon balloons
            🎉 confetti partyin partying
            🎊 anniversary newyear
            🎓 college graduate graduated graduation
            🎙️ podcast
            🎞️ flashback flashbacks
            🎟️ ticket tickets
            🎡 carnival carousel
            🎢 rollercoaster
            🎣 fishing hooked
            🎤 karaoke microphone rappin rapping sang singin sings sung
            🎥 video videos
            🎨 artist canvas paint painted painting paintings
            🎩 magician
            🎬 cinema film films hollywood movie movies
            🎭 drama mask masks theater
            🎮 gamer games nintendo xbox
            🎯 aiming
            🎰 gamble gambler gambling vegas
            🎲 dice
            🎳 bowling
            🎵 harmony lyrics musical tune
            🎶 humming lullaby
            🎷 sax saxophone
            🎸 guitars
            🎹 pianos
            🎺 trumpet trumpets
            🎻 violin violins
            🏀 dunk hoops
            🏁 finishline
            🏃 chase chased chasin chasing escape escaping runaway runnin runs sprint
            🏄 surfer
            🏆 champ triumph trophies victory winnin
            🏈 quarterback touchdown
            🏊 swam swim swimmin swimming
            🏍️ motorbike motorcycle motorcycles
            🏎️ faster fastest race racer speeding
            🏖️ seaside vacation
            🏙️ downtown town
            🏚️ abandoned
            🏜️ desert deserts
            🏞️ canyon lake river rivers valley waterfall waterfalls
            🏠 homes
            🏢 building buildings skyscraper skyscrapers
            🏥 hospital
            🏦 bank banks
            🏨 motel
            🏫 classroom
            🏮 lantern lanterns
            🏰 castles mansions palace
            🏳️ surrender surrendered
            🏴‍☠️ pirate pirates
            🏹 archer
            🐁 mice mouse
            🐂 bull bulls
            🐄 cattle cow cows
            🐆 cheetah leopard panther
            🐊 alligator gator
            🐋 whale whales
            🐍 cobra snakey venom viper
            🐎 gallop horsepower
            🐐 goats
            🐑 lamb lambs sheep
            🐘 elephant elephants
            🐙 octopus
            🐚 seashell seashells shells
            🐛 caterpillar
            🐜 ants
            🐝 bee bees buzzin buzzing hive
            🐟 fish fishes
            🐢 turtle
            🐦 bluebird songbird songbirds
            🐦‍⬛ raven ravens
            🐧 penguin
            🐬 dolphin dolphins
            🐰 bunnies bunny rabbit
            🐱 cat cats kittens
            🐴 ponies pony
            🐶 dawg dawgs puppies puppy
            🐸 frog frogs
            🐺 howl howling
            🐻 bear bears
            🐼 panda
            🐾 paw paws
            👀 stare stares starin staring watchin watching
            👁️ eyeball
            👂 ears listenin whisperer
            👃 nose smell sniff
            👅 taste tongue
            👊 fist fistbump fists punching
            👋 bye farewell goodbye goodbyes hello hey hi howdy wave waving
            👏 applause clap clapped clappin clapping claps
            👑 crowns kingdom majesty royal royalty
            👓 glasses
            👔 necktie tux tuxedo
            👕 shirt shirts tshirt
            👖 denim jeans
            👗 dress dresses gown
            👜 handbag purse
            👝 wallet
            👟 nikes shoe shoes sneaker
            👠 stilettos
            👢 boot boots
            👣 footprints footstep footsteps steps
            👤 shadow shadows stranger strangers
            👥 crowd crowded crowds people
            👦 boy boys
            👧 girl girls
            👨 fathers
            👨‍🚀 astronaut astronauts
            👩‍⚕️ nurse nurses
            👩‍👦 mami momma mum
            👪 families parents
            👭 sis sistah sister sisters
            👮 cop cops officer police sheriff
            👯 twin twinnem twins
            👰 bride
            👴 grandfather grandpa
            👵 grandma grandmother granny nana
            👶 baby infant newborn
            👸 princess princesses
            👹 beast beasts monster monsters
            👺 goblin
            👻 ghostin ghosts haunt haunted haunting haunts spooky
            👽 alien aliens extraterrestrial martian
            👾 arcade
            👿 hell
            💀 skeleton skeletons skulls
            💃 dance danced dancefloor dancer dancers dances dancin dancing twirl
            💄 makeup mascara
            💅 manicure nails
            💇 hair hairstyle
            💈 barber haircut
            💉 inject needle needles
            💊 codeine drug drugs medicine meds
            💋 lipstick
            💌 valentine valentines
            💍 engaged engagement marriage proposal
            💎 emerald gem gems jewel jewellery pearl pearls ruby sapphire
            💐 bouquet
            💑 boyfriend couple couples girlfriend sweethearts
            💓 heartbeat heartbeats pulse
            💔 brokenhearted heartache heartbreaker heartbreaks
            💕 crush crushes crushing romance romantic
            💘 arrow arrows cupid
            💡 lightbulb
            💣 dynamite grenade
            💤 daydream daydreaming dreamed dreamer dreamers dreamin dreams dreamt
            💥 crashed crashin crashing explode exploded exploding explosion
            💦 soaked splash splashin splashing
            💧 droplet drown drowned drownin drowning raindrop raindrops
            💨 blowing breeze smokey smokin wind winds windy
            💪 flex flexin flexing powerful tough
            💬 dm dms message messages text texted textin texting texts
            💭 imagination imagine memories memory
            💯 hunnid perfect perfection
            💰 billionaire money paid wealth
            💵 hundreds
            💸 bankroll bankrolls spend spendin spending spent
            💻 computer internet laptop online
            💼 briefcase
            💿 cd
            📅 calendar
            📈 grind grindin grinding hustle hustler hustlin hustling
            📖 book books chapter novel stories story
            📚 library
            📝 diary poem poems poetry
            📞 call called calling calls hotline ringing ringtone voicemail
            📡 satellite signal
            📰 headlines newspaper
            📱 cellphone
            📸 photograph photographs polaroid
            📻 radio radios stereo
            📿 necklace necklaces
            🔊 bass loud louder loudest speaker speakers subwoofer volume
            🔋 battery recharge
            🔌 plugs
            🔑 keys unlock unlocked
            🔒 lock locked padlock prisoner
            🔔 bell bells
            🔥 burnin ignite ignited inferno lit
            🔦 flashlight
            🔧 wrench
            🔨 hammer hammers
            🔪 blades stab stabbed
            🔫 pistol revolver strapped trigger
            🔮 fortune prophecy psychic
            🕊️ dove doves flew flies flown flyin freedom
            🕯️ candle candlelight
            🕳️ abyss hole
            🕵️ detective spies spy
            🕷️ spider spiders
            🕸️ cobweb web webs
            🕺 disco groove groovin grooving groovy moonwalk
            🖐️ handprint
            🖼️ masterpiece portrait
            🗑️ garbage trash
            🗝️ skeletonkey
            🗡️ backstab backstabbed backstabber dagger daggers
            🗣️ loudmouth shout shoutin shouting talk talkin talking talks yell yellin yelling
            🗺️ adventure map maps treasure
            🗽 manhattan
            🗿 stoneface
            😁 grin grinnin grinning
            😂 giggle giggles giggling hilarious laughin laughs laughter rofl
            😇 angelic angels halo heavenly heavens
            😈 devilish devils sinner sinners
            😉 wink winkin winking winks
            😊 cheerful happier happily joyful smiled smiles smilin
            😋 delicious tasty yummy
            😌 calm peaceful relief relieved serene
            😍 beauty cutie handsome lovely prettiest sexy stunning
            😎 cooler coolest drip drippin dripping swagger
            😏 flirting flirty seduce smirk smirking tease teasing
            😒 bored boring
            😔 disappointed loneliness lonely lonesome regret regrets regretting
            😕 confused confusing confusion
            😘 kiss kissed kisses kissin kissing smooch
            😜 goofy silly wacky
            😟 worried worries worry worryin worrying
            😡 anger angry furious fury mad madder rage raging
            😢 sad sadness sorrow sorrows tearful unhappy
            😤 frustrated petty
            😨 afraid fear fearful fears frightened scare scared scary
            😬 awkward
            😭 cryin sob sobbing teardrop teardrops teary wept
            😮‍💨 exhale exhausted sigh sighing sighs
            😰 nervous stressed stressin stressing
            😱 horror nightmares panic panicking scream screamed screamin screaming screams terrified terror
            😳 ashamed blush blushing embarrassed
            😴 asleep nap napping sleep sleepin sleeps slept snore snoring
            😵 dizziness dizzy
            😷 cough coughing
            🙃 upsidedown
            🙄 annoyed annoying
            🙌 hallelujah praise praising
            🙏 bless gods prayed prayin
            🚀 blastoff outerspace rockets spaceship
            🚁 chopper helicopter helicopters
            🚆 railroad railway train trains
            🚇 subway
            🚕 cab
            🚗 car cars drive driver drives drivin driving drove freeway highway road roads
            🚘 coupe maybach whip
            🚙 jeep
            🚚 truck trucks
            🚢 cruise ship ships
            🚤 boat boats
            🚦 redlight stoplight traffic
            🚧 construction
            🚨 alarm alarms ambulance emergency
            🚩 redflag redflags
            🚪 backdoor door doors doorway
            🚬 ashtray cigar cigars nicotine
            🚲 bikes
            🚶 stroll walk walked walkin walking walks wander wandered wandering
            🚿 shower showers
            🛁 bath bathtub
            🛋️ couch sofa
            🛍️ mall shopping
            🛏️ bedroom blanket pillow pillows
            🛡️ armor armour protect protected shield
            🛣️ highways
            🛸 ufo
            🛹 skate skateboard skating
            🛼 rollerskates
            🤐 secret secretly secrets
            🤒 fever feverish ill sickness
            🤓 geek genius nerd nerdy
            🤔 thinkin thoughts wonder wondered wondering
            🤕 headache hurt hurtin hurting hurts injured ouch wounded
            🤖 android cyborg robot robots
            🤗 embrace hugged hugging
            🤘 rock rocker rocknroll rockstar
            🤙 callin
            🤝 bestie besties buddy handshake
            🤞 hopefully wish wishes wishin wishing
            🤠 cowboy cowboys cowgirl rodeo
            🤡 circus joker
            🤢 disgusted disgusting gross nauseous
            🤤 drool drooling
            🤥 pinocchio
            🤧 sneeze sneezing
            🤩 amazed amazing starstruck wow
            🤪 crazier craziness crazy insane wild
            🤫 hush quiet quietly silent whisper whispered whispering whispers
            🤬 curse cursing cussin cussing swearing
            🤭 oops whoops
            🤮 puke vomit
            🤯 mindblowing unbelievable
            🤳 selfie selfies
            🤴 prince princes
            🤵 groom
            🤿 dive dived diving
            🥀 thorn thorns wither withered
            🥁 drummer drumming
            🥂 celebrate celebrated celebratin celebrating celebration toasting
            🥃 booze bourbon
            🥇 gold golden winner winners
            🥊 fight fighter fightin fighting fights fought
            🥚 egg eggs
            🥛 milk
            🥞 pancakes
            🥤 cola drank drink drinkin drinking drinks sip sippin sipping soda thirsty
            🥧 pie
            🥩 steak steaks
            🥭 mango mangoes
            🥰 adore adored cuddle cuddles cuddlin cuddling darling honeybun snuggle sweetheart sweetie
            🥱 tired yawn yawning
            🥳 bday birthday birthdays
            🥴 buzzed drunk drunken hungover intoxicated tipsy wasted woozy
            🥵 heat heated sweatin sweaty
            🥶 freeze freezes freezin freezing froze
            🥷 ninja ninjas
            🥺 beg begged beggin begging pleading
            🦁 lioness lions roar roaring
            🦂 scorpion
            🦄 unicorn unicorns
            🦅 eagles falcon hawk
            🦇 bat bats
            🦉 owl owls
            🦊 fox foxes foxy
            🦌 deer
            🦖 dinosaur dinosaurs
            🦚 peacock
            🦟 mosquito
            🦢 swan swans
            🦩 flamingo
            🦵 knee knees legs
            🦶 barefoot toes
            🦷 teeth tooth
            🦸 batman hero heroes superhero superheroes superman superwoman
            🦹 supervillain villain villains
            🧀 cheddar cheese
            🧁 cupcake
            🧇 waffles
            🧈 butter buttery
            🧊 ice icebox
            🧒 child childhood
            🧗 climber
            🧘 meditate meditation yoga
            🧙 witch witches wizard wizards
            🧚 fairy fairytale fairytales pixie
            🧛 dracula vampire vampires
            🧜‍♀️ mermaid mermaids siren sirens
            🧞 genie
            🧟 zombie zombies
            🧠 brains minds
            🧢 hat hats
            🧥 coats hoodie jackets leather
            🧨 firecracker
            🧩 puzzle puzzles
            🧪 chemical chemicals chemistry potion
            🧭 compass
            🧯 extinguish
            🧱 brick bricks
            🧲 attraction magnet magnetic magnets
            🧳 baggage luggage packing suitcase suitcases
            🧴 cologne perfume
            🧵 thread
            🧸 teddy toy toys
            🧹 broom
            🧼 soap
            🧿 karma
            🩸 bled bleedin
            🩹 bandage heal healed healin healing scar scars
            🩺 doctor doctors
            🪁 kite kites
            🪂 parachute
            🪄 abracadabra spell spells
            🪐 jupiter planet planets saturn
            🪑 chair chairs
            🪖 army troops
            🪘 bongo
            🪙 coin coins pennies penny silver
            🪜 ladder ladders
            🪞 mirrors
            🪟 window windows
            🪢 knot rope
            🪦 buried cemetery grave graves graveyard tomb tombstone
            🪨 boulder stone stones
            🪩 ballroom clubbing discoball
            🪶 feather feathers
            🪽 wing winged wings
            🫀 heartbeating
            🫁 breath breathe breathin breathing breathless breaths
            🫠 melt melted meltin melting melts
            🫡 salute soldier soldiers
            🫣 hidden hide hiding peek peeking
            🫧 bubble bubbles
            🫶 gratitude
            """),
        "fr": parse("""
            ⏰ horloges reveil reveille reveiller reveilles
            ⏳ attend attendais attendait attendrai attendre attends attendu patience sablier
            ☀️ bronzer ensoleille rayon rayons
            ☁️ cieux nuage nuages
            ☂️ parapluie parapluies
            ☕ cafes
            ♟️ echecs
            ♾️ infini infinie
            ⚓ ancre
            ⚔️ combattre epee epees
            ⚡ eclairs electricite foudre
            ⚰️ cercueils funerailles
            ⚽ dribbler
            ⛈️ orage orages tempetes
            ⛓️ enchaine enchainee
            ⛪ eglises
            ⛵ bateau bateaux voiles voilier
            ⛽ essence
            ✈️ aeroport voyages voyageur voyageuse
            ✉️ courrier lettre lettres message messages
            ✍️ ecrire ecris ecrit ecrivais ecrivait ecrivent
            ✏️ crayon
            ✨ brillait brille brillent briller brillera brilles etincelle etincelles paillettes scintille scintillent scintiller
            ❄️ flocon flocons hivers neiger
            ❤️ adorais aimee aimera aimerai aimerais cheris doudou kiffait kiffe kiffer kiffes tendresse
            ❤️‍🔥 desir desirs passion passionne passionnee
            ⭐ etoilee
            🃏 joker jokers
            🌅 matins
            🌇 soir soirs
            🌉 pont ponts
            🌊 maree marees vague
            🌋 lave volcan volcans
            🌌 galaxies
            🌍 mondes planetes
            🌙 lunes
            🌠 filante
            🌧️ averse averses pleuvait pleuvra pluies
            🌪️ chaos cyclone ouragan ouragans tornade tornades tourbillon
            🌫️ brume brumes
            🌬️ respirait respire respirer respires
            🌱 graine graines grandi grandir grandis naissance naitre pousser
            🌲 sapin sapins
            🌳 forets
            🌴 cocotier cocotiers tropiques
            🌵 cactus
            🌶️ epice piment piments
            🌷 jardin jardins tulipe tulipes
            🌸 cerisier fleur parfum parfums
            🌻 tournesol tournesols
            🌿 herbes
            🍀 chances chanceuse chanceux trefle
            🍂 feuilles
            🍄 champignon champignons
            🍇 raisin raisins
            🍉 pasteque
            🍊 mandarine oranges
            🍋 citron citrons
            🍌 banane bananes
            🍍 ananas
            🍎 pomme pommes
            🍑 abricot
            🍒 cerises
            🍓 fraise fraises
            🍔 faim mangeait mangent manges
            🍚 riz
            🍝 pates spaghetti
            🍞 pain pains
            🍪 biscuit biscuits
            🍫 chocolats
            🍬 sucre sucree
            🍭 sucette sucettes
            🍰 dessert desserts patisserie
            🍳 cuisiner
            🍵 the
            🍷 vignoble
            🍸 cocktail cocktails martini
            🍹 mojito mojitos
            🍼 biberon
            🍽️ assiette diner restaurant restaurants resto
            🎀 ruban rubans
            🎁 surprise surprises
            🎂 gateaux
            🎃 citrouille halloween
            🎆 artifice artifices
            🎈 ballons
            🎉 ambiance feter soiree soirees teuf
            🎊 confettis
            🎐 carillon
            🎒 cartable
            🎓 diplome diplomes etudiant etudiante
            🎙️ couplets
            🎡 manege maneges
            🎣 hamecon pecher pecheur
            🎤 chantais chantait chantent chantons karaoke rappeuse
            🎨 dessin dessine dessiner peindre peintre peinture
            🎩 chapeau chapeaux
            🎪 cirque
            🎬 cinema film films tournage
            🎭 masque masques theatre
            🎰 casinos parier
            🎲 des
            🎶 refrain rythme rythmes
            🎷 saxo saxophone
            🎸 guitares
            🎹 pianiste pianos
            🎺 trompette trompettes
            🎻 violon violons
            🏀 panier
            🏃 courais courait courrai couru fugue fuit fuyait
            🏄 surf surfer surfeur
            🏆 championne gagnait gagnants gagne gagnent gagnes trophees
            🏊 nage nageait nager nages noie noies noye noyee noyer piscine piscines plonge plonger
            🏎️ accelere accelerer bolide
            🏔️ sommet sommets
            🏕️ camping tente
            🏖️ sable
            🏙️ beton ruelle trottoir trottoirs
            🏜️ desert deserts dune dunes oasis
            🏟️ stade stades
            🏢 batiment immeuble immeubles
            🏥 hopital
            🏦 banque banques braquage braquer
            🏰 chateaux forteresse
            🏴‍☠️ pirate pirates
            🏹 archer
            🐆 leopard panthere pantheres
            🐊 crocodiles
            🐋 baleine baleines
            🐍 venin vipere viperes
            🐎 galop galoper
            🐑 agneau brebis mouton moutons
            🐘 elephant elephants
            🐙 pieuvre
            🐚 coquillage coquillages
            🐝 abeille abeilles
            🐟 poisson poissons
            🐢 tortue
            🐦 hirondelle hirondelles
            🐬 dauphin dauphins
            🐭 souriceau
            🐯 tigre tigres tigresse
            🐰 lapin lapins
            🐱 chat chaton chats felin
            🐶 chienchien chiot
            🐸 grenouille
            🐺 louve
            🐻 ours ourson
            👀 regard regardais regardait regarde regardent regarder regardes regards œil
            👁️ pupilles
            👂 ecoutais ecoutait ecoutent entend oreille oreilles
            👃 narines nez
            👅 langue langues
            👊 bagarrer poing poings
            👋 adieu adieux bonjour bonsoir bye coucou revoir salut
            👏 applaudir applaudissements bravo
            👑 royal royale royaume trones
            👔 cravate
            👕 maillot maillots
            👖 jean jeans pantalon
            👗 robe robes
            👜 sac sacs
            👟 chaussure chaussures
            👠 escarpins talon
            👢 bottes
            👣 traces
            👥 foule
            👦 enfance enfant enfants gamin gamins garcon garcons gosse gosses
            👧 fillette gamine gamines
            👨 homme hommes peres
            👩 dame dames femme femmes
            👩‍👦 mamans meres
            👩‍🚀 astronaute cosmonaute
            👪 familles parents
            👭 copines frangine frangines soeur soeurs sœur sœurs
            👰 mariee
            👴 papi papy pepe vieillard vieillir vieillis
            👵 mamie meme
            👶 bebe nourrisson
            👸 princesse princesses
            👹 monstre monstres
            👻 fantomes hante hantee hanter
            👽 alien aliens extraterrestre extraterrestres
            💀 crane cranes meurent squelette
            💃 dansais dansait danse dansent danser dansera danserai danses danseuses dansez dansons tango
            💄 maquillage maquille maquillee maquiller
            💅 ongle ongles
            💇 cheveux coiffeur coiffure
            💉 piqure seringue vaccin
            💊 medicament medicaments pilule pilules remede
            💋 baiser baisers bouches levre
            💍 alliance epouse epouser mariages
            💎 bijou joyau joyaux
            💐 bouquet bouquets
            💔 brisees briser
            💕 amoureuse amoureuses amoureux coeurs cœurs idylle romance romantique sentiments
            💘 cupidon seduire seduis seduit seduite
            💡 ampoule lampe lampes
            💣 bombe dynamite grenade grenades
            💤 revais revait revent rever reverai reveur reveuse revons ronfle ronfler
            💥 explose explosent exploser explosion explosions
            💦 eclabousse eclabousser mouille mouillee trempe trempee
            💧 eaux gouttes
            💨 fumees souffle souffler vapeur vent vents
            💪 costaud courage courageux forces guerrier guerriere guerriers
            💫 etourdi vertige vertiges
            💰 butin tresor tresors
            💳 credit
            💸 depense depenser oseille paie payer
            💻 ordi ordinateur
            💼 patron patrons taf
            📅 calendrier semaine semaines
            📈 progresser
            📉 chutes
            📖 livre livres page pages roman
            📞 appel appelais appele appeler appelle appelles appels
            📰 journaux
            📱 sms texto textos
            📸 cliche cliches
            📺 ecran ecrans
            📻 radio radios
            📿 chapelet
            🔊 basses enceintes
            🔑 clef clefs cles serrure
            🔒 cadenas cellule prison prisonnier prisonniere prisons taulard
            🔔 cloche cloches
            🔥 braise braises brulait brulee brulent brulera brules incendies
            🔪 lame poignard
            🔫 pistolets
            🔮 avenir destin futur voyante
            🕊️ colombe colombes envole envolee envoler liberte libres volait vole volent voler voles
            🕌 mosquees
            🕯️ bougie bougies chandelle
            🕳️ abime gouffre neant trou
            🕷️ araignee araignees
            🕸️ toile toiles
            🕺 danseur danseurs zouk
            🖊️ stylo stylos
            🗑️ poubelle poubelles
            🗣️ parlais parlait parle parlent parler parles rumeur rumeurs
            😂 blague blagues marrant riais riait rient rigolait rigoles rit
            😇 angelique aureole
            😈 diabolique
            😊 content contents heureuses joies joyeuse joyeux souriais souriait souriant souriante sourient sourira sourires sourit
            😍 beautes joli jolies magnifiques mignon ravissante
            😎 stylee styles tranquille
            😏 charmeur drague draguer dragueur dragueuse seducteur
            😘 bise bises embrassait embrasse embrassee embrasser embrasses
            😡 colere coleres enerve enervee enerver enerves fache fachee facher fureur furieuse furieux
            😢 chagrin chagrins malheur malheureuse malheureux malheurs melancolie melancolique triste tristes tristesse
            😤 haines rages
            😭 chialait chiale chialer chiales pleurera pleurerai pleurez sanglot
            😰 angoisse angoisses stressee
            😱 cauchemars cri criais criait crie crient crier cries cris effrayee frissons hurlait hurle hurlent hurler hurles panique terreur
            😳 gene genee rougir rougis rougit timides
            😴 dormait dorment dormi dormir dormira endormi endormie endormir insomnie insomnies sieste sommeil
            🙏 merci pardon pardonne pardonner priait prient pries seigneur
            🚀 decollage decolle decoller fusees
            🚁 helico helicoptere
            🚆 gare gares train trains wagon wagons
            🚇 metros
            🚔 policier policiers
            🚕 taxis
            🚗 bagnole bagnoles conduire conduis conduisais conduit roulait roule roulent rouler roules voitures
            🚢 navire navires titanic
            🚨 alarme alerte gyrophares
            🚩 drapeau drapeaux
            🚪 placard serrures
            🚬 fumait fume fument fumer fumes fumeur
            🚲 bicyclette
            🚿 douche
            🛋️ canape
            🛏️ oreiller oreillers
            🛗 ascenseur ascenseurs
            🛟 naufrage noyade
            🛡️ armure bouclier
            🛣️ autoroute autoroutes route routes
            🛴 trottinette trottinettes
            🛸 ovni ovnis soucoupe
            🤑 cupide radin
            🤒 fievre maladie maladies
            🤔 pensais pensait pensee pensees penser penses reflechir reflechit
            🤕 blesse blessee blessent blesser blesses blessure blessures
            🤖 robot robots
            🤝 amies amitie frerots
            🤞 promets promettre promis
            🤠 cowboy cowboys western
            🤥 mens ment mentait mentent menteurs menti mentir
            🤪 delirait delire delirer delires
            🤫 discret discrete silences silencieux
            🤮 vomi vomir vomis
            🤯 folie folies folles
            🤲 mains
            🤴 prince princes
            🥀 epine epines fane fanee fanees faner seule seules seuls solitaire solitude
            🥁 batteur percussions tambour tambours
            🥂 trinque trinquer trinquons
            🥃 alcools verre verres
            🥇 medaille medailles
            🥐 croissant croissants
            🥖 baguette
            🥚 œuf œufs
            🥛 lait
            🥞 crepe crepes
            🥤 boire boisson boit bu buvait buvez buvons soif
            🥩 steak viande
            🥭 mangue mangues
            🥰 caline caresse caresser caresses douceur douceurs tendre tendres
            🥱 ennui ennuie ennuyer fatigue fatiguee fatigues
            🥳 anniversaire anniversaires hourra youpi
            🥴 bourre bourree bourres ivre ivres ivresse saoul saoule
            🥵 chaleurs sueurs transpirer
            🥶 frigorifie gele gelee geler glacee glacial
            🥷 cagoule cagoules
            🦁 lionne lions
            🦂 scorpion
            🦄 licorne licornes
            🦅 aigles rapace
            🦈 requin requins
            🦉 chouette hibou
            🦊 renard renards
            🦖 dinosaure dinosaures
            🦵 genou genoux jambe jambes
            🦷 dent dents
            🦸 heroine heros superheros
            🦹 mechant mechante mechants vilain
            🧀 fromage
            🧂 sel
            🧊 banquise iceberg
            🧘 apaise calme serenite zen
            🧙 sorcier sorciere sorcieres sorciers sortilege
            🧚 fee fees
            🧛 vampire vampires
            🧜 sirenes
            🧞 genie
            🧟 zombie zombies
            🧠 cerveaux memoire memoires
            🧢 casquette casquettes
            🧥 blouson manteaux veste vestes
            🧩 puzzle
            🧭 boussole
            🧱 brique briques mur murs
            🧲 aimant aimants attirance attire attirer attires attraction
            🧳 bagage bagages valise valises
            🧵 couture
            🧸 doudous nounours peluche peluches
            🧹 balai
            🧼 savon
            🩰 ballerine ballerines ballet
            🩸 saignait saignes sang
            🩹 cicatrice cicatrices cicatriser pansement pansements
            🩺 docteur medecin medecins
            🪄 magicien magie magique
            🪐 orbite saturne
            🪖 armee soldat soldats
            🪙 monnaie
            🪜 ascension echelle grimpe grimper
            🪞 miroirs reflets
            🪟 fenetre fenetres vitre vitres
            🪤 piege piegee pieger pieges
            🪨 caillou cailloux pierre pierres rocher rochers
            🪶 plume plumes
            🪷 lotus
            🪻 lavande lilas
            🪽 aile ailes
            🫂 enlace enlacee enlacer enlaces etreinte
            🫡 respect respects
            """),
        "nl": parse("""
            ⌚ horloge horloges pols
            ⏰ klok klokje tikken tikt tiktok uurtje uurtjes wekker wekkers
            ⏳ gewacht minuten minuut minuutje moment momenten momentje seconden tijden wachtte
            ☀️ scheen schijnt straal straalde straalt stralen stralend stralende zomeravond zomerdag zomernacht zomers zomerse zomerzon zonlicht zonnen zonneschijn zonnestraal zonnestralen zonnige
            ☁️ bewolkt hemels hemelse lucht luchten wolk wolken wolkje wolkjes
            ☔ paraplu regenjas
            ☕ bakkie cappuccino espresso
            ♟️ pion pionnen schaak schaakmat schaken
            ♾️ eeuwige eeuwigheid eindeloos eindeloze oneindig oneindige onsterfelijk voorgoed
            ⚓ anker haven havens
            ⚔️ gestreden oorlogen ridder ridders strijden strijder strijders strijdt zwaard zwaarden
            ⚖️ balans eerlijk eerlijkheid gerechtigheid wetten
            ⚙️ machine machines
            ⚡ bliksem bliksems bliksemt donder dondert elektriciteit elektrisch elektrische flits flitsen flitst spanning vonk vonken vonkje
            ⚰️ begraven graf kist
            ⚽ doelpunt goal scoort scoren stadion voetballen voetballer voetballers
            ⛄ sneeuwman sneeuwpop
            ⛈️ donderslag donderwolk noodweer onweer onweert
            ⛏️ gehosseld hossel hosselen hosselt ploeteren zwoegen
            ⛓️ cellen handboei handboeien ketting kettingen kettinkje tralies
            ⛪ altaar kapel kerken kerkklokken
            ⛵ boot bootje bootjes boten schepen schip zeil zeilboot zeilen zeilt
            ✈️ gereisd landing luchthaven paspoort piloot reis reisde reisje reist reizen reiziger vliegtuigen vliegveld
            ✉️ brief briefje briefjes brieven envelop liefdesbrief postbode postzegel
            ✋ gestopt handje handjes stop stoppen stopt stopte
            ✍️ geschreven handtekening schreef schreven schrijf schrijft schrijven schrijver
            ✏️ pen pennen potlood
            ✨ fonkel fonkelen fonkelend fonkelt glans glanst glanzen glanzend glim glimmen glimmend glimt glinster glinsteren glinstert glitter glitters schitter schitterde schitteren schitterend schitterende schittert twinkel twinkeling twinkelt
            ❄️ kou kouder sneeuwde sneeuwen sneeuwt sneeuwvlok sneeuwvlokken winters
            ❤️ bemin bemind beminnen geliefd geliefde geliefden harten hartje hartjes houvan houwvan lief liefdes liefjes liefst liefste lieve liever lieverds minnaar minnares schatjes schattebout valentijn verliefde verliefdheid
            ⭐ sterrenhemel sterrenlicht sterrenregen sterretjes
            🃏 joker kaarten kaartspel poker pokeren
            🌀 draaikolk spiraal
            🌅 dageraad ochtenden ochtendlicht ochtendzon zonsopgang zonsopkomst
            🌇 avondrood avondzon schemer schemering
            🌈 regenbogen
            🌉 brug bruggen
            🌊 branding eb golf golfje oceaan oceanen vloed zeeen zeelucht zeewater
            🌋 lava vulkaan vulkanen
            🌌 kosmos melkweg sterrenstelsel
            🌍 wereldbol werelden wereldje wereldreis wereldwijd
            🌙 avonden avondje maanlicht maantje maneschijn middernacht nachtelijk nachtje nachtleven
            🌠 gewenst komeet sterrenstof wens wensen wenst wenste
            🌧️ druppels geregend regenachtig regenbui regenbuien regendag regende regendruppels
            🌪️ chaos orkaan storm stormachtig stormde stormen stormt tornado wervelstorm wervelwind
            🌫️ mistig mistige nevel
            🌱 gegroeid groei groeide groeien groeit plant planten plantje plantjes wortels zaadje zaadjes
            🌲 bos bossen dennenboom
            🌳 boom park parken
            🌴 palm palmbomen palmboom palmen tropisch tropische
            🌵 cactus cactussen
            🌶️ peper pepers pittig pittige
            🌷 tuin tuinen tuintje tulp tulpen
            🌸 bloesem bloesems lente lentes lentezon voorjaar
            🌹 bloemen bloemetje bloemetjes roos roosje roosjes rozen rozengeur
            🌺 bloei bloeide bloeien bloeit
            🌻 zonnebloem zonnebloemen
            🌾 akker graan veld velden weiland weilanden
            🌿 blowen blowt coffeeshop geblowd jointje jointjes jonkos jonnie wietje
            🍀 gelukje geluksvogel klaver klavertje mazzel
            🍂 blaadjes bladeren herfstblad herfstbladeren
            🍃 blaadje
            🍄 paddenstoel paddenstoelen paddo paddos
            🍇 druif druiven
            🍉 meloen watermeloen
            🍊 mandarijn sinaasappel sinaasappels
            🍋 citroen citroenen zure zuur
            🍌 banaan bananen
            🍍 ananas
            🍎 appel appels
            🍑 perzik perziken
            🍒 kersen
            🍓 aardbei aardbeien
            🍔 eet hamburger hamburgers honger hongerig restaurant smullen
            🍗 kip kippen
            🍝 pasta spaghetti
            🍞 boterham boterhammen brood broodje broodjes
            🍟 frieten frietjes frituur patat patatje
            🍦 ijsje ijsjes
            🍩 donut donuts
            🍪 koek koekje koekjes
            🍫 bonbon bonbons chocola praline pralines
            🍬 snoepje snoepjes suiker zoet zoete zoeter
            🍭 lolly lollys
            🍯 honingzoet
            🍳 gekookt keuken koken kook kookt kookte
            🍵 thee theetje
            🍷 wijnen wijntje wijntjes
            🍹 cocktail cocktails mojito rietje
            🍺 bieren biertje biertjes pils pilsje pilsjes pint pintje pintjes
            🍽️ borden diner dineren lunch lunchen ontbijt ontbijtje tafel
            🍾 flesje flesjes kurk kurken
            🍿 popcorn
            🎁 cadeaus cadeautjes verras verrassen verrassing verrassingen verrast
            🎂 jarig jarige taarten taartje verjaardagen
            🎃 halloween pompoen
            🎄 kerstavond kerstboom kerstdag kerstfeest
            🎅 kerstman sinterklaas
            🎆 oudejaarsnacht oudjaar vuurpijl vuurpijlen
            🎈 ballon ballonnen ballonnetje
            🎉 carnaval feestbeest feestdag feestjes fissa fissas gevierd hoera knalfeest vieren viert
            🎓 diploma student studenten studeren
            🎙️ opnames opnemen
            🎛️ dj djs draaitafel
            🎟️ concert concerten festival festivals kaartje kaartjes optreden optredens ticket tickets
            🎡 kermis pretpark reuzenrad
            🎢 achtbaan
            🎣 hengel
            🎤 gezongen microfoon rappen rappers rapt zangers zingend zingt zong zongen
            🎧 beat beats geluisterd luister luisterde luisteren luistert oortjes
            🎨 kunst kunstenaar kunstwerk schilder schilderen schilderij schilderijen schildert verf
            🎩 hoed hoeden
            🎪 circus
            🎬 acteur actrice bioscoop film filmpje filmpjes films hollywood scene scenes
            🎭 masker maskers theater toneel
            🎮 gamen gamer gespeeld speel speelde speelden speelt spelen spelletje spelletjes
            🎯 doelwit mikken
            🎰 gegokt gok gokker gokt loterij
            🎲 dobbelen dobbelsteen dobbelstenen gokje
            🎵 akkoord akkoorden deuntje deuntjes klank klanken liederen melodieen muzikaal noten ritme ritmes wijsje
            🎶 couplet coupletten playlist refrein refreinen songtekst
            🎷 sax saxofoon
            🎸 gitaren gitarist snaren
            🎹 pianist toetsen
            🎺 trompet trompetten
            🎻 violen viool
            🎾 tennis
            🏀 basketbal
            🏃 gerend gevlucht haasten ontsnap ontsnappen ontsnapt rende renden rent vluchten vluchtte weglopen wegrennen
            🏄 surf surfen surfer surfplank surft
            🏆 beker kampioenen overwinning trofee winnaar winnaars wint wonnen zege
            🏊 gezwommen zwem zwembad zwembaden zwembadje zwemmen zwemt zwom
            🏋️ gewichten gym sportschool trainen traint
            🏍️ brommer brommers motor motoren scooters
            🏎️ gasgeven race racen racet racewagen snelheid snelle sneller
            🏔️ bergtop bergtoppen
            🏕️ camping kamp kamperen kampvuur tent tenten
            🏖️ stranden strandje vakantie vakanties zandstrand zonvakantie
            🏘️ dorp dorpen dorpje
            🏙️ buurten buurtje flats skyline stadje stoep stoeprand straatje wijken wolkenkrabber
            🏚️ portiek ruine trappenhuis
            🏜️ woestijn woestijnen
            🏝️ eilanden eilandje
            🏞️ beek meertje natuur rivier rivieren
            🏠 dak daken huisje huisjes huizen ossos thuiskomen woning woonkamer
            🏨 hotelkamer
            🏫 huiswerk juf klas leraar les lessen schoolplein schooltijd
            🏰 kastelen paleis paleizen
            🏳️ opgegeven opgeven overgave overgeven
            🏴‍☠️ piraat piraten schatkist
            🏹 boog pijl pijlen
            🐀 ratten verlink verlinken verlinker verlinkt
            🐅 tijgerin tijgers
            🐆 luipaard luipaarden panter panters
            🐉 draken
            🐊 krokodillen
            🐌 slak slakken slakkengang
            🐍 gif giftig giftige slang verraad verraadt verraden verrader verraders
            🐎 galop paardje paardjes
            🐐 geiten
            🐑 lam lammetje schaap schaapje schaapjes schapen
            🐓 haan hanen
            🐔 kippetje kippetjes
            🐘 olifant olifanten
            🐚 schelp schelpen schelpje schelpjes
            🐛 rups
            🐜 mier mieren
            🐝 bijen bijtje bijtjes honingbij zoem zoemen zoemt
            🐞 lieveheersbeestje
            🐟 gevist vis visje visjes vissen
            🐢 schildpad schildpadden
            🐣 kuiken kuikens kuikentje
            🐦 merel nachtegaal vogeltje vogeltjes
            🐧 pinguin pinguins
            🐬 dolfijn dolfijnen
            🐭 muis muisje muizen
            🐮 koe koeien koetje
            🐰 hazen konijn konijnen konijntje konijntjes
            🐱 kat katje katjes katten kittens miauw poesje
            🐳 walvis walvissen
            🐴 pony ponys veulen
            🐶 blaf blaffen blaft hondje hondjes puppy puppys
            🐷 varken varkens varkentje
            🐸 kikker kikkers
            🐺 roedel
            🐻 beer beertje beren teddybeer
            👀 blikken blikte gekeken keken kijkt oogje oogjes staar staarde staren
            👂 gehoord hoorde hoorden hoort oor oren
            👃 geur geuren neus parfum ruik ruiken ruikt
            👄 monden
            👅 tong
            👆 vinger vingers vingertje
            👊 gevecht gevechten gevochten vecht vechter vechters vochten vuist vuisten
            👋 afscheid daag doeg fakka houdoe vaarwel zwaai zwaaide zwaaien zwaait
            👏 applaudisseren applaus klapte
            👑 keizer koningen koninginnen kronen kroon prins prinsen tronen
            👕 hoodie shirt shirtje shirts trui truitje
            👖 broek broeken spijkerbroek
            👗 jurk jurken jurkje jurkjes rok rokje
            👜 handtas tas tasje tassen
            👟 gympen nikes schoen schoentjes
            👠 hakje hakken pumps
            👣 sporen voetafdruk voetspoor voetstappen
            👦 boy boys jongen jongens jongetje
            👧 chick chickie chickies chicks meid meiden meisie meisje meisjes
            👨‍⚕️ arts dokter dokters
            👨‍🍳 kok
            👨‍👦 papa paps vader vaders vake
            👨‍🚀 astronaut astronauten
            👩‍👦 mamma mams moeke
            👪 familia gezin ouders
            👭 zus zusje zusjes zussen
            👰 bruid bruidje bruidsjurk
            👴 bejaard grootvader opas
            👵 grootmoeder oma omas
            👶 baby babys dochter dochters dochtertje kind kindjes kleintje kleintjes zonen zoon zoontje
            👸 prinses prinsesje prinsessen
            👹 monster monsters
            👻 geest geesten spoken spookhuis spookje spookt
            👼 cherubijn cupido
            👽 alien aliens buitenaards buitenaardse marsmannetje
            💀 dode schedel skelet
            💃 danseres danseressen heupen
            💄 mascara opgemaakt
            💅 nagellak nagels
            💇 kapper kapsel krullen vlechten
            💊 drugs medicijn medicijnen pil pillen pilletje xtc
            💋 lippenstift
            💍 getrouwd huwelijk ringen trouw trouwring trouwt verloofd verloving
            💎 diamanten edelsteen juweel juwelen parel parels
            💐 boeket boeketje
            💔 bedriegen bedriegt bedrog bedrogen gebroken hartenbreekster hartenbreker hartzeer liefdesverdriet verbroken vreemdgaan vreemdgegaan
            💕 koppel koppeltje romantiek romantisch romantische stelletje tweetjes
            💡 ideeen lamp lampen lampje lampjes lantaarn lantaarns lichtjes neonlicht
            💣 bom bommen
            💤 dagdromen dagdroom dromend dromer dromers droomde droomden droomje droomland droomt gedroomd
            💥 botsen botsing botst explosie klappen knal knalde knallen knalt ontplof ontploffen ontploffing ontploft
            💧 drup druppeltje nat natte
            💨 bries briesje gerookt rookte rookwolk waai waaide waaien waait wind winden windje
            💩 drol
            💪 macht machtig spierballen spieren sterke sterkste sterkte trots trotse volhouden
            💫 draai draaide draaien draait duizel duizelt
            💬 bericht berichten berichtje berichtjes gepraat gesprek gesprekken klets kletsen praatte
            💯 echte ewa
            💰 buit fortuin miljardair miljoenen miljonairs rijkdom rijke stacks winst
            💳 pinnen
            💸 betaal betaald betaalt betalen biljet biljetten briefgeld cent centen doezoes dure flappen snelgeld uitgeven
            💻 computer computers laptop laptops
            💼 baan baas bazen gewerkt kantoor werkdag werkte
            💿 cd platen
            📅 dagje dinsdag donderdag jaar jaren kalender maand maandag maanden vrijdag weken woensdag zondag
            📈 stijg stijgen stijgt succesvol
            📉 daal daalt dalen
            📖 bladzijde bladzijden bladzijdes boek boeken boekje dagboek gedicht gedichten gelezen hoofdstuk hoofdstukken lees leest lezen verhaal verhaaltje verhalen
            📞 belde belden bellen belt gebeld opbellen opgebeld voicemail
            📰 krant kranten nieuws
            📱 appen appje appjes appt geappt mobieltje telefoons telefoontje
            📸 fotootje selfies
            📻 radio radios
            📿 gebedsketting kralen
            🔊 boxen harder lawaai luid luide luider luidspreker speaker speakers volume
            🔋 batterij opgeladen opladen
            🔌 stekker
            🔑 sleutels sleuteltje
            🔒 gevangen opgesloten sloten
            🔔 belletje kerkklok klokken
            🔙 herinner herinneren herinnert terug verleden
            🔝 topper toppers
            🔥 brand brandde brandend fik fikkie gebrand hete opgebrand verbrand verbranden verbrandt vlam vlammend vlammetje vuren vuurtje
            🔦 donker donkere donkerte duister duistere duisternis zaklamp
            🔨 hamer
            🔪 mes mesje steek steken
            🔫 geschoten geweer pistolen pistool schiet schot
            🕊️ duif duifje duiven gevlogen vlieg vliegend vliegt vlogen vloog vredig vrije vrijer vrijheid
            🕯️ kaars kaarsen kaarsje kaarsjes kaarslicht
            🕵️ detective spion
            🕶️ bril zonnebrillen
            🕷️ spin spinnen spinnetje
            🕸️ spinnenweb web
            🕺 dans dansend dansers dansje dansjes dansten dansvloer gedanst
            🗑️ prullenbak vuilnis vuilnisbak
            🗣️ geroepen gesproken riep riepen roep roepen roept sprak spreek spreekt spreken stem stemmen vertel verteld vertelde vertellen vertelt woord woorden woordje woordjes
            🗺️ kaart landkaart wegwijzer
            😂 gelach gelachen giechel giechelen giechelt grap grapje grapjes grappen grappige humor lach lachend lachten
            😇 beschermengel engelen engeltje engeltjes onschuldig onschuldige paradijs
            😈 demonen duivelse ondeugend ondeugende slechterik stout stoute zonde zonden zondig
            😊 blije blijer bloos bloost blozen gelukkige glimlachen glimlacht glimlachte tevreden vreugde vrolijke vrolijkheid
            😍 beeldschone beeldschoon bewonder bewondert mooier mooist mooiste prachtig prachtige schoonheid verlang verlangen verlangens verlangt verleid verleidelijk verleiden verleiding verleidt
            😎 chill chille chillen chillt gechilld relaxed stijl stijlvol stoer stoerder stoere vette
            😏 flirten flirtte geflirt player versier versierd versieren versiert
            😘 gekust gezoend kus kusje kusjes zoen zoenen zoent zoentje zoentjes
            😡 boos boze bozer kwaad razend woede woedend
            😢 bedroefd droevig droevige heimwee treuren treurig treurt triest verdriet verdrietig verdrietige
            😤 agressief frustratie gefrustreerd gehaat haten hater haters opgefokt pissig ruzie ruzien ruzies
            😭 gehuild gejankt huilbui huilden jank janken jankt snik snikken snikt snikte traantje traantjes
            😰 gestresst gestrest onzeker pieker piekeren piekert stressen zenuwachtig zenuwen
            😱 angsten angstig bang bange gegil geschreeuw geschrokken gil gilde gillen gillend gilt nachtmerrie nachtmerries paniek schreeuw schreeuwde schreeuwen schreeuwend schreeuwt schrik schrikken schrok
            😳 beschaamd betrapt schaam schaamt schamen
            😴 bedtijd dutje geslapen ingeslapen slaapt slaapwel slapen slaperig sliep sliepen vermoeid welterusten
            🙏 alsjeblieft alstublieft bedankt bid bidt dank dankbaar danken dankje dankjewel gebeden geloof gelooft geloven goden zegen
            🚀 heelal lancering raket raketten ruimteschip
            🚁 helikopter
            🚆 perron spoor station stations treinen wagon
            🚇 metros
            🚋 tram trams
            🚌 bussen halte
            🚑 ambulance ziekenhuis ziekenwagen
            🚒 brandweer
            🚕 taxis
            🚗 autootje autos bijrijder gereden reed rijd rijden rijdt snelweg wagen wagens waggie waggies
            🚦 stoplicht stoplichten verkeerslicht
            🚧 obstakel obstakels
            🚨 alarm flikken juten scotoes zwaailicht
            🚩 vlag vlaggen
            🚪 achterdeur drempel voordeur
            🚬 peuk peuken peukje peukjes shaggie
            🚲 fietsen fietsje fietspad fietst fietste gefietst
            🚶 gelopen liep liepen loop loopt stap stappen wandel wandelen wandeling wandelt
            🚿 douche douchen doucht
            🛁 badkuip
            🛋️ sofa zetel
            🛏️ bedden bedje dekbed deken dekens hoofdkussen lakens matras slaapkamer
            🛑 grens grenzen verboden
            🛒 shop shoppen winkel winkelen winkels
            🛡️ bescherm beschermd beschermen beschermer beschermt schild
            🛣️ asfalt kruispunt
            🛥️ jacht speedboot
            🛴 step steppen
            🤑 hebberig hebzucht verdiend verdient
            🤒 griep koorts koortsig verkouden zieke zieken ziekte ziektes
            🤔 dacht dachten denkt gedachte gedachten getwijfeld nadenk nadenken nagedacht twijfel twijfelen twijfels twijfelt vragen
            🤕 hoofdpijn kater
            🤖 robot robots
            🤗 armen knuffels knuffelt omarm omarmen omarmt omhels omhelst omhelzing
            🤝 brada bradas broeder broeders broers gabbers gozer maat maatje maatjes makker makkers matti mattys vriend vriendin vriendinnen vriendinnetje vriendje vriendjes vriendschap
            🤡 grappenmaker
            🤥 gelogen leugen leugenaar leugenaars leugens liegen liegt logen loog
            🤪 gek gekke gekkenhuis gekker gekkie gekkies geschift knettergek maf maffe malle
            🤫 fluister fluisterde fluisteren fluistert gefluister geheimen geheimpje stille stilletjes stilte zwijg zwijgen zwijgt
            🤬 gescheld gevloek schelden scheldt vloek vloeken vloekt
            🤯 krankzinnig ongelofelijk ongelooflijk verbijsterd waanzin waanzinnig waanzinnige
            🤵 bruidegom smoking
            🤷 misschien
            🤸 gesprongen spring springen springt sprong sprongen
            🤿 duik duiken duikt
            🥀 alleen eenzaam eenzaamheid eenzame verlaten verwelkt verwelkte
            🥁 drummer trommelen trommels
            🥂 glaasje glas glazen proosten toost toosten
            🥃 borrel borrelen borrels jenever shotje shotjes wodka
            🥇 goud gouden medaille medailles
            🥊 boks bokser bokst
            🥙 doner falafel shoarma
            🥚 ei eieren eitje
            🥛 melk
            🥞 pannenkoek pannenkoeken
            🥤 cola dorst dorstig drank drankje drankjes drink drinken drinkt dronk gedronken limonade
            🥥 kokos kokosnoot
            🥩 biefstuk vlees
            🥭 mango mangos
            🥰 dierbaar dierbare knuffelig lieveling lievelingetje schatteboutje schattig schattige
            🥴 aangeschoten bezopen dronken duizelig teut tipsy wazig zatte
            🥵 bezweet bloedheet hitte hittegolf snikheet zweterig
            🥶 bevries bevriest bevriezen bevroren ijskoud ijskoude kippenvel ril rillen rillingen rilt vries vriest vriezen
            🥷 bivakmuts dief dieven gestolen inbraak overval steelt stelen
            🥺 genade smeek smeekt smeken spijt vergeef vergeeft vergeven vergeving
            🦁 brul brullen brult leeuwen leeuwenhart leeuwin
            🦄 eenhoorn eenhoorns
            🦅 adelaar adelaars arenden
            🦆 eend eenden eendje eendjes
            🦈 haaien
            🦉 uil uilen
            🦊 vos vossen
            🦋 kriebels vlindertje vlindertjes
            🦒 giraf giraffen
            🦓 zebra zebras
            🦚 pauw
            🦜 papegaai
            🦟 mug muggen
            🦢 zwaan zwanen
            🦩 flamingo flamingos
            🦷 tand tanden tandje
            🦸 held helden heldin superheld superman
            🧀 kaas
            🧂 zout zoute
            🧇 wafel wafels
            🧊 ijs ijsberg ijsblokje ijsblokjes ijsklontje ijsklontjes
            🧔 baard snor
            🧗 beklim beklimmen klim klimmen klimt klom
            🧘 adem ademen ademhaling ademt kalm kalmte rust rustig rustige
            🧙 getoverd heks heksen tovenaar toveren tovert
            🧚 elfje fee feeen sprookje sprookjes sprookjesboek
            🧛 vampier vampiers
            🧜 zeemeermin zeemeerminnen
            🧟 zombie zombies
            🧠 hersenen slim slimme slimmer verstand
            🧢 pet petje petten
            🧣 sjaal
            🧤 handschoen handschoenen
            🧥 jasje jassen moncler
            🧨 rotje rotjes vuurwerk
            🧩 puzzel puzzels puzzelstuk puzzelstukje puzzelstukjes
            🧭 kompas richting verdwaal verdwaald verdwaalt verdwalen
            🧱 baksteen muren muur
            🧲 aantrekken aantrekkingskracht magneet magneten
            🧳 bagage koffer koffers rugzak
            🧵 draad draadje draden
            🧸 knuffelbeer poppetje speelgoed teddy
            🧼 wassen zeep
            🧿 afgunst jaloers jaloerse jaloezie
            🩸 bloedde bloedend bloedlijn bloedrood bloedt gebloed
            🩹 genees geneest genezen litteken littekens pijnen pijntje pleister pleisters wond wonden
            🪄 betoverd betoverde betoverend betovering betovert magie magisch magische toverstaf wonder wonderen
            🪐 planeet planeten saturnus universum
            🪑 kruk stoel stoelen
            🪜 ladder ladders
            🪞 spiegelbeeld spiegels spiegeltje
            🪟 gordijn gordijnen raam raampje ramen venster vensters
            🪨 rots rotsen steen steentje stenen
            🪩 discobal discotheek
            🪶 veer veertje veren
            🪽 vleugel vleugels vleugeltjes zweef zweefde zweeft zweven zwevend
            🫀 bonkt bonst bonzen hartslag polsslag
            🫧 bubbel bubbels
            """)
    ]

    private static func parse(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: " ").map(String.init)
            guard let emoji = parts.first else { continue }
            for word in parts.dropFirst() { out[word] = emoji }
        }
        return out
    }

    /// « fr », « en » ou « nl », nil si la ligne ne permet pas de trancher.
    static func language(_ words: [String]) -> String? {
        let scores = markers.map { (lang: $0.key, n: words.filter($0.value.contains).count) }.sorted { $0.n > $1.n }
        guard scores.count > 1, scores[0].n > scores[1].n else { return nil }
        return scores[0].lang
    }

    static let map: [String: String] = [
        "211": "🇸🇸",
        "212": "🇲🇦",
        "213": "🇩🇿",
        "216": "🇹🇳",
        "218": "🇱🇾",
        "220": "🇬🇲",
        "221": "🇸🇳",
        "222": "🇲🇷",
        "223": "🇲🇱",
        "224": "🇬🇳",
        "225": "🇨🇮",
        "226": "🇧🇫",
        "227": "🇳🇪",
        "228": "🇹🇬",
        "229": "🇧🇯",
        "230": "🇲🇺",
        "231": "🇱🇷",
        "232": "🇸🇱",
        "233": "🇬🇭",
        "234": "🇳🇬",
        "235": "🇹🇩",
        "236": "🇨🇫",
        "237": "🇨🇲",
        "238": "🇨🇻",
        "239": "🇸🇹",
        "240": "🇬🇶",
        "241": "🇬🇦",
        "242": "🇨🇬",
        "243": "🇨🇩",
        "244": "🇦🇴",
        "245": "🇬🇼",
        "248": "🇸🇨",
        "249": "🇸🇩",
        "250": "🇷🇼",
        "251": "🇪🇹",
        "252": "🇸🇴",
        "253": "🇩🇯",
        "254": "🇰🇪",
        "255": "🇹🇿",
        "256": "🇺🇬",
        "257": "🇧🇮",
        "258": "🇲🇿",
        "260": "🇿🇲",
        "261": "🇲🇬",
        "262": "🇷🇪",
        "263": "🇿🇼",
        "264": "🇳🇦",
        "265": "🇲🇼",
        "266": "🇱🇸",
        "267": "🇧🇼",
        "268": "🇸🇿",
        "269": "🇰🇲",
        "291": "🇪🇷",
        "297": "🇦🇼",
        "299": "🇬🇱",
        "351": "🇵🇹",
        "352": "🇱🇺",
        "353": "🇮🇪",
        "354": "🇮🇸",
        "355": "🇦🇱",
        "356": "🇲🇹",
        "358": "🇫🇮",
        "359": "🇧🇬",
        "370": "🇱🇹",
        "371": "🇱🇻",
        "372": "🇪🇪",
        "373": "🇲🇩",
        "374": "🇦🇲",
        "375": "🇧🇾",
        "376": "🇦🇩",
        "377": "🇲🇨",
        "381": "🇷🇸",
        "382": "🇲🇪",
        "383": "🇽🇰",
        "385": "🇭🇷",
        "386": "🇸🇮",
        "387": "🇧🇦",
        "389": "🇲🇰",
        "421": "🇸🇰",
        "423": "🇱🇮",
        "501": "🇧🇿",
        "502": "🇬🇹",
        "503": "🇸🇻",
        "504": "🇭🇳",
        "505": "🇳🇮",
        "506": "🇨🇷",
        "507": "🇵🇦",
        "509": "🇭🇹",
        "590": "🇬🇵",
        "591": "🇧🇴",
        "592": "🇬🇾",
        "593": "🇪🇨",
        "594": "🇬🇫",
        "595": "🇵🇾",
        "596": "🇲🇶",
        "597": "🇸🇷",
        "598": "🇺🇾",
        "599": "🇨🇼",
        "6ix": "🇨🇦",
        "852": "🇭🇰",
        "855": "🇰🇭",
        "856": "🇱🇦",
        "880": "🇧🇩",
        "886": "🇹🇼",
        "960": "🇲🇻",
        "961": "🇱🇧",
        "962": "🇯🇴",
        "963": "🇸🇾",
        "964": "🇮🇶",
        "965": "🇰🇼",
        "966": "🇸🇦",
        "967": "🇾🇪",
        "968": "🇴🇲",
        "970": "🇵🇸",
        "971": "🇬🇵",
        "972": "🇲🇶",
        "973": "🇬🇫",
        "974": "🇷🇪",
        "975": "🇧🇹",
        "976": "🇾🇹",
        "977": "🇳🇵",
        "992": "🇹🇯",
        "993": "🇹🇲",
        "994": "🇦🇿",
        "995": "🇬🇪",
        "996": "🇰🇬",
        "998": "🇺🇿",
        "9ja": "🇳🇬",
        "aalst": "🇧🇪",
        "aarde": "🌍",
        "aarlen": "🇧🇪",
        "abidjan": "🇨🇮",
        "abobo": "🇨🇮",
        "abonnes": "📱",
        "abudhabi": "🇦🇪",
        "abuja": "🇳🇬",
        "acapulco": "🇲🇽",
        "accra": "🇬🇭",
        "acide": "💊",
        "adana": "🇹🇷",
        "addis": "🇪🇹",
        "addisabeba": "🇪🇹",
        "adidas": "👟",
        "adjame": "🇨🇮",
        "adore": "❤️",
        "adoree": "❤️",
        "adorer": "❤️",
        "adores": "❤️",
        "advocaat": "⚖️",
        "afghaan": "🇦🇫",
        "afghan": "🇦🇫",
        "afghane": "🇦🇫",
        "afghanistan": "🇦🇫",
        "afraid": "😱",
        "agadir": "🇲🇦",
        "agent": "🚨",
        "agenten": "🚨",
        "aigle": "🦅",
        "aim": "🎯",
        "aimais": "❤️",
        "aimait": "❤️",
        "aime": "❤️",
        "aiment": "❤️",
        "aimer": "❤️",
        "aimes": "❤️",
        "aimez": "❤️",
        "aimons": "❤️",
        "airforce": "👟",
        "airpods": "🎧",
        "ajaccio": "🇫🇷",
        "ak": "🔫",
        "alabama": "🇺🇸",
        "aland": "🇦🇽",
        "albanais": "🇦🇱",
        "albanaise": "🇦🇱",
        "albanees": "🇦🇱",
        "albania": "🇦🇱",
        "albanian": "🇦🇱",
        "albanie": "🇦🇱",
        "album": "💿",
        "albums": "💿",
        "alcohol": "🥃",
        "alcool": "🥃",
        "aldjazair": "🇩🇿",
        "alep": "🇸🇾",
        "aleppo": "🇸🇾",
        "alexandrie": "🇪🇬",
        "algarve": "🇵🇹",
        "algeciras": "🇪🇸",
        "alger": "🇩🇿",
        "algeria": "🇩🇿",
        "algerian": "🇩🇿",
        "algerie": "🇩🇿",
        "algerien": "🇩🇿",
        "algerienne": "🇩🇿",
        "algerije": "🇩🇿",
        "algerijn": "🇩🇿",
        "algerijnse": "🇩🇿",
        "algiers": "🇩🇿",
        "alhoceima": "🇲🇦",
        "alicante": "🇪🇸",
        "alkmaar": "🇳🇱",
        "allah": "🙏",
        "allemagne": "🇩🇪",
        "allemand": "🇩🇪",
        "allemande": "🇩🇪",
        "almere": "🇳🇱",
        "almeria": "🇪🇸",
        "alone": "🥀",
        "alost": "🇧🇪",
        "alsjeblieft": "🥺",
        "amai": "🤯",
        "amen": "🙏",
        "america": "🇺🇸",
        "americain": "🇺🇸",
        "americaine": "🇺🇸",
        "american": "🇺🇸",
        "amerika": "🇺🇸",
        "amerikaan": "🇺🇸",
        "amerikaanssamoa": "🇦🇸",
        "amerique": "🇺🇸",
        "amersfoort": "🇳🇱",
        "amex": "💳",
        "amg": "🚘",
        "ami": "🤝",
        "amie": "🤝",
        "amiens": "🇫🇷",
        "amin": "🙏",
        "amis": "🤝",
        "amor": "❤️",
        "amore": "❤️",
        "amour": "❤️",
        "amours": "❤️",
        "amsterdam": "🇳🇱",
        "amsterdammer": "🇳🇱",
        "andalousie": "🇪🇸",
        "andalusia": "🇪🇸",
        "andalusie": "🇪🇸",
        "anderlecht": "🇧🇪",
        "andorra": "🇦🇩",
        "andorre": "🇦🇩",
        "ange": "😇",
        "angel": "😇",
        "anges": "😇",
        "anglais": "🇬🇧",
        "anglaise": "🇬🇧",
        "angleterre": "🇬🇧",
        "angola": "🇦🇴",
        "angry": "😤",
        "angst": "😱",
        "anguilla": "🇦🇮",
        "anjouan": "🇰🇲",
        "ankara": "🇹🇷",
        "annaba": "🇩🇿",
        "annecy": "🇫🇷",
        "anniversaire": "🎂",
        "antalya": "🇹🇷",
        "antananarivo": "🇲🇬",
        "antarctica": "🇦🇶",
        "antarctique": "🇦🇶",
        "antibes": "🇫🇷",
        "antiguaetbarbuda": "🇦🇬",
        "antwerp": "🇧🇪",
        "antwerpen": "🇧🇪",
        "anvers": "🇧🇪",
        "anversois": "🇧🇪",
        "anxiete": "😰",
        "anxiety": "😰",
        "anxious": "😰",
        "apeldoorn": "🇳🇱",
        "appart": "🏠",
        "appartement": "🏠",
        "arbre": "🌳",
        "arbres": "🌳",
        "arcenciel": "🌈",
        "arend": "🦅",
        "argent": "💸",
        "argenteuil": "🇫🇷",
        "argentijn": "🇦🇷",
        "argentin": "🇦🇷",
        "argentina": "🇦🇷",
        "argentine": "🇦🇷",
        "argentinian": "🇦🇷",
        "argentinie": "🇦🇷",
        "arlon": "🇧🇪",
        "arme": "🔫",
        "armenia": "🇦🇲",
        "armenie": "🇦🇲",
        "armes": "🔫",
        "arnhem": "🇳🇱",
        "aruba": "🇦🇼",
        "asilah": "🇲🇦",
        "asnieres": "🇫🇷",
        "ass": "🍑",
        "asshole": "🤬",
        "assouan": "🇪🇬",
        "astaghfirullah": "🙏",
        "aswan": "🇪🇬",
        "athene": "🇬🇷",
        "athenes": "🇬🇷",
        "athens": "🇬🇷",
        "atl": "🇺🇸",
        "atlanta": "🇺🇸",
        "aube": "🌅",
        "aubervilliers": "🇫🇷",
        "audemars": "⌚",
        "auderghem": "🇧🇪",
        "audi": "🚘",
        "aulnay": "🇫🇷",
        "aulnaysousbois": "🇫🇷",
        "aurore": "🌅",
        "australia": "🇦🇺",
        "australian": "🇦🇺",
        "australie": "🇦🇺",
        "australien": "🇦🇺",
        "australienne": "🇦🇺",
        "australier": "🇦🇺",
        "austria": "🇦🇹",
        "austrian": "🇦🇹",
        "auto": "🚗",
        "automne": "🍂",
        "autos": "🚘",
        "autriche": "🇦🇹",
        "autrichien": "🇦🇹",
        "autrichienne": "🇦🇹",
        "autumn": "🍂",
        "avignon": "🇫🇷",
        "avion": "✈️",
        "avions": "✈️",
        "avocat": "⚖️",
        "avocats": "⚖️",
        "avond": "🌙",
        "ayiti": "🇭🇹",
        "azerbaidjan": "🇦🇿",
        "azerbaijan": "🇦🇿",
        "azerbeidzjan": "🇦🇿",
        "baas": "👑",
        "babe": "❤️",
        "babi": "🇨🇮",
        "babies": "👶",
        "baby": "❤️",
        "babygirl": "❤️",
        "bachata": "💃",
        "bad": "😈",
        "baddie": "😍",
        "bae": "😍",
        "bafoussam": "🇨🇲",
        "bag": "💰",
        "bagarre": "👊",
        "bagarres": "👊",
        "bagdad": "🇮🇶",
        "baghdad": "🇮🇶",
        "bagnolet": "🇫🇷",
        "bags": "💰",
        "bague": "💍",
        "bagues": "💍",
        "bahamas": "🇧🇸",
        "bahia": "🇧🇷",
        "bahrain": "🇧🇭",
        "bahrein": "🇧🇭",
        "bajes": "⛓️",
        "bal": "⚽",
        "balec": "🤷",
        "balenciaga": "👜",
        "bali": "🌴",
        "baller": "🏀",
        "ballers": "🏀",
        "balles": "🔫",
        "ballin": "🏀",
        "ballon": "⚽",
        "ballons": "⚽",
        "baltimore": "🇺🇸",
        "bamako": "🇲🇱",
        "bamenda": "🇨🇲",
        "banco": "💰",
        "bando": "🏚️",
        "bands": "💸",
        "bangalore": "🇮🇳",
        "banger": "🔥",
        "bangers": "🔥",
        "bangkok": "🇹🇭",
        "bangladesh": "🇧🇩",
        "bangui": "🇨🇫",
        "banjul": "🇬🇲",
        "bank": "💰",
        "banks": "💰",
        "banlieue": "🏙️",
        "banque": "💰",
        "baqueux": "🚨",
        "barbade": "🇧🇧",
        "barbados": "🇧🇧",
        "barca": "⚽",
        "barcelona": "🇪🇸",
        "barcelone": "🇪🇸",
        "barge": "🤯",
        "bari": "🇮🇹",
        "barkie": "💸",
        "barranquilla": "🇨🇴",
        "barreaux": "⛓️",
        "bars": "🎤",
        "basel": "🇨🇭",
        "basket": "🏀",
        "basketball": "🏀",
        "baskets": "👟",
        "basra": "🇮🇶",
        "bass": "🥁",
        "basse": "🥁",
        "basseterre": "🇬🇵",
        "bassora": "🇮🇶",
        "bastia": "🇫🇷",
        "bastogne": "🇧🇪",
        "baston": "👊",
        "bastons": "👊",
        "bataille": "⚔️",
        "batailles": "⚔️",
        "batard": "🤬",
        "batards": "🤬",
        "bateau": "🛥️",
        "batna": "🇩🇿",
        "batterie": "🥁",
        "battle": "⚔️",
        "battles": "⚔️",
        "bayonne": "🇫🇷",
        "bb": "❤️",
        "beach": "🏖️",
        "beaches": "🏖️",
        "beat": "🎵",
        "beats": "🎵",
        "beau": "😍",
        "beaute": "😍",
        "beautiful": "😍",
        "beaux": "😍",
        "bebe": "❤️",
        "bebes": "👶",
        "bebou": "💕",
        "becane": "🏍️",
        "bechar": "🇩🇿",
        "bed": "🛏️",
        "bedankt": "🫶",
        "bedo": "🌿",
        "bedos": "🌿",
        "beds": "🛏️",
        "beef": "👊",
        "beefen": "👊",
        "beer": "🍺",
        "beers": "🍺",
        "begrafenis": "⚰️",
        "beijing": "🇨🇳",
        "beiroet": "🇱🇧",
        "beirut": "🇱🇧",
        "bejaia": "🇩🇿",
        "bekend": "🌟",
        "belarus": "🇧🇾",
        "belfast": "🇬🇧",
        "belg": "🇧🇪",
        "belge": "🇧🇪",
        "belgen": "🇧🇪",
        "belgian": "🇧🇪",
        "belgie": "🇧🇪",
        "belgique": "🇧🇪",
        "belgium": "🇧🇪",
        "belgo": "🇧🇪",
        "belgrade": "🇷🇸",
        "belgrado": "🇷🇸",
        "belize": "🇧🇿",
        "belle": "😍",
        "belles": "😍",
        "belofte": "🤞",
        "bendo": "🏚️",
        "benef": "💸",
        "benefice": "🤑",
        "benghazi": "🇱🇾",
        "beni": "🙏",
        "benidorm": "🇪🇸",
        "benie": "🙏",
        "benimellal": "🇲🇦",
        "benin": "🇧🇯",
        "beninois": "🇧🇯",
        "beninoise": "🇧🇯",
        "bentley": "🚘",
        "benz": "🚘",
        "berchem": "🇧🇪",
        "berg": "🏔️",
        "bergen": "🏔️",
        "berkane": "🇲🇦",
        "berlin": "🇩🇪",
        "bermuda": "🇧🇲",
        "bermudes": "🇧🇲",
        "beroemd": "🌟",
        "bertoua": "🇨🇲",
        "besancon": "🇫🇷",
        "betrayal": "💔",
        "betrayed": "💔",
        "beuh": "🌿",
        "bevroren": "❄️",
        "beyrouth": "🇱🇧",
        "bezopen": "🥃",
        "bg": "😎",
        "bhoutan": "🇧🇹",
        "bhutan": "🇧🇹",
        "bible": "📖",
        "bicrave": "💸",
        "bicraver": "💸",
        "bicraveur": "💸",
        "bicycle": "🚲",
        "bidden": "🙏",
        "bielorussie": "🇧🇾",
        "bier": "🍺",
        "biere": "🍺",
        "bieres": "🍺",
        "bif": "💸",
        "biff": "💸",
        "bifton": "💸",
        "biftons": "💸",
        "bigboss": "👑",
        "bigo": "📱",
        "bijbel": "📖",
        "bijlmer": "🇳🇱",
        "bijoux": "💎",
        "bike": "🚲",
        "bikes": "🏍️",
        "bilbao": "🇪🇸",
        "billet": "💸",
        "billets": "💸",
        "billion": "💰",
        "billions": "💰",
        "binche": "🇧🇪",
        "binks": "🏚️",
        "bird": "🐦",
        "birds": "🐦",
        "birri": "🍺",
        "birthday": "🎂",
        "biskra": "🇩🇿",
        "bismillah": "🙏",
        "bisou": "💋",
        "bisous": "💋",
        "bitch": "🤬",
        "bitches": "🤬",
        "bizerte": "🇹🇳",
        "blade": "🔪",
        "blaffer": "🔫",
        "blaze": "🔥",
        "blazing": "🔥",
        "ble": "💸",
        "bled": "🌴",
        "bleed": "🩸",
        "bleeding": "🩸",
        "blesse": "🩹",
        "blessed": "🙏",
        "blessing": "🙏",
        "blessings": "🙏",
        "blessure": "🩹",
        "blessures": "🩹",
        "blick": "🔫",
        "blicky": "🔫",
        "blida": "🇩🇿",
        "blij": "😊",
        "bling": "💎",
        "bloc": "🏙️",
        "block": "🏙️",
        "blocks": "🏙️",
        "blocs": "🏙️",
        "bloed": "🩸",
        "bloeden": "🩸",
        "bloem": "🌹",
        "bloemen": "🌸",
        "blood": "🩸",
        "bloody": "🩸",
        "blowen": "💨",
        "blowtje": "💨",
        "blud": "🤝",
        "blues": "😢",
        "blunt": "🌿",
        "blunts": "🌿",
        "bmw": "🚘",
        "boat": "🛥️",
        "bobigny": "🇫🇷",
        "bobodioulasso": "🇧🇫",
        "bochum": "🇩🇪",
        "bodrum": "🇹🇷",
        "boekarest": "🇷🇴",
        "bogota": "🇨🇴",
        "boite": "🪩",
        "boke": "🇬🇳",
        "boksen": "🥊",
        "bolide": "🚗",
        "bolides": "🏎️",
        "bolivia": "🇧🇴",
        "bolivie": "🇧🇴",
        "bologna": "🇮🇹",
        "bologne": "🇮🇹",
        "bomb": "💣",
        "bombay": "🇮🇳",
        "bombes": "💣",
        "bombs": "💣",
        "bomen": "🌳",
        "bonbon": "🍬",
        "bonbons": "🍬",
        "bondy": "🇫🇷",
        "bone": "🦴",
        "bones": "🦴",
        "bonheur": "😊",
        "bonita": "😍",
        "boo": "❤️",
        "boom": "💥",
        "boos": "😤",
        "booty": "🍑",
        "bordeaux": "🇫🇷",
        "bordel": "🌪️",
        "bordelais": "🇫🇷",
        "borgerhout": "🇧🇪",
        "boricua": "🇵🇷",
        "boring": "🙄",
        "bos": "🌳",
        "bosnian": "🇧🇦",
        "bosniaque": "🇧🇦",
        "bosnie": "🇧🇦",
        "bosnieherzegovine": "🇧🇦",
        "boss": "👑",
        "bosse": "💼",
        "bosser": "💼",
        "boston": "🇺🇸",
        "botswana": "🇧🇼",
        "botten": "🦴",
        "bottle": "🍾",
        "bottles": "🍾",
        "bouake": "🇨🇮",
        "bouche": "💋",
        "bouffon": "🤡",
        "bouffons": "🤡",
        "bouge": "🕺",
        "bouger": "🕺",
        "bougez": "🕺",
        "bouira": "🇩🇿",
        "boulogne": "🇫🇷",
        "boulot": "💼",
        "boum": "💥",
        "boumerdes": "🇩🇿",
        "bourre": "🥃",
        "bouteille": "🍾",
        "bouteilles": "🍾",
        "bouveteiland": "🇧🇻",
        "boxe": "🥊",
        "boxer": "🥊",
        "boxeur": "🥊",
        "boxing": "🥊",
        "boyfriend": "💕",
        "bradda": "🤝",
        "braga": "🇵🇹",
        "brain": "🧠",
        "branden": "🔥",
        "brandt": "🔥",
        "bras": "💪",
        "brasilia": "🇧🇷",
        "brazil": "🇧🇷",
        "braziliaan": "🇧🇷",
        "brazilian": "🇧🇷",
        "brazilie": "🇧🇷",
        "brazza": "🇨🇬",
        "brazzaville": "🇨🇬",
        "bread": "💰",
        "breakup": "💔",
        "breda": "🇳🇱",
        "brein": "🧠",
        "breme": "🇩🇪",
        "bremen": "🇩🇪",
        "bresil": "🇧🇷",
        "bresilien": "🇧🇷",
        "bresilienne": "🇧🇷",
        "brisbane": "🇦🇺",
        "brise": "💔",
        "brisee": "💔",
        "brises": "💔",
        "bristol": "🇬🇧",
        "british": "🇬🇧",
        "brits": "🇬🇧",
        "brixton": "🇬🇧",
        "bro": "🤝",
        "broer": "🤝",
        "broertje": "🤝",
        "broken": "💔",
        "bronx": "🗽",
        "brooklyn": "🗽",
        "bros": "🤝",
        "broski": "🤝",
        "brother": "🤝",
        "brothers": "🤝",
        "brouillard": "🌫️",
        "bruges": "🇧🇪",
        "brugge": "🇧🇪",
        "bruh": "🤝",
        "bruiloft": "💍",
        "brulant": "🔥",
        "brulante": "🔥",
        "brule": "🔥",
        "bruler": "🔥",
        "brunei": "🇧🇳",
        "brussel": "🇧🇪",
        "brusselaar": "🇧🇪",
        "brusselaars": "🇧🇪",
        "brussels": "🇧🇪",
        "bruv": "🤝",
        "brux": "🇧🇪",
        "bruxelles": "🇧🇪",
        "bruxellois": "🇧🇪",
        "bruxelloise": "🇧🇪",
        "bucarest": "🇷🇴",
        "bucharest": "🇷🇴",
        "buea": "🇨🇲",
        "buenosaires": "🇦🇷",
        "bugatti": "🏎️",
        "bujumbura": "🇧🇮",
        "bukavu": "🇨🇩",
        "bulgaria": "🇧🇬",
        "bulgarie": "🇧🇬",
        "bulgarije": "🇧🇬",
        "bullet": "🔫",
        "bullets": "🔫",
        "bullshit": "🤬",
        "burberry": "👜",
        "burger": "🍔",
        "burgers": "🍔",
        "burkinabe": "🇧🇫",
        "burn": "🔥",
        "burned": "🔥",
        "burning": "🔥",
        "burns": "🔥",
        "burnt": "🔥",
        "bursa": "🇹🇷",
        "burundi": "🇧🇮",
        "bus": "🚌",
        "busan": "🇰🇷",
        "business": "💼",
        "bussin": "🔥",
        "butterflies": "🦋",
        "butterfly": "🦋",
        "buurt": "🏙️",
        "bxl": "🇧🇪",
        "caca": "💩",
        "cachet": "💊",
        "cachets": "💊",
        "cadeau": "🎁",
        "cadeautje": "🎁",
        "cadeaux": "🎁",
        "cadix": "🇪🇸",
        "cadiz": "🇪🇸",
        "caen": "🇫🇷",
        "cafe": "☕",
        "cage": "🏚️",
        "caire": "🇪🇬",
        "cairo": "🇪🇬",
        "caisse": "🚘",
        "cake": "🎂",
        "calabar": "🇳🇬",
        "calabre": "🇮🇹",
        "calabria": "🇮🇹",
        "calais": "🇫🇷",
        "calcutta": "🇮🇳",
        "calgary": "🇨🇦",
        "calibre": "🔫",
        "calibres": "🔫",
        "caliente": "🔥",
        "california": "🇺🇸",
        "californie": "🇺🇸",
        "calin": "🤗",
        "calins": "🤗",
        "cambodge": "🇰🇭",
        "cambodia": "🇰🇭",
        "cambodja": "🇰🇭",
        "camer": "🇨🇲",
        "camera": "📸",
        "cameras": "📸",
        "cameroon": "🇨🇲",
        "cameroonian": "🇨🇲",
        "cameroun": "🇨🇲",
        "camerounais": "🇨🇲",
        "camerounaise": "🇨🇲",
        "canada": "🇨🇦",
        "canadees": "🇨🇦",
        "canadian": "🇨🇦",
        "canadien": "🇨🇦",
        "canadienne": "🇨🇦",
        "cancun": "🇲🇽",
        "candy": "🍬",
        "cannabis": "🌿",
        "cannes": "🇫🇷",
        "canon": "😍",
        "cap": "🧢",
        "caphaitien": "🇭🇹",
        "capper": "🧢",
        "cappin": "🧢",
        "capping": "🧢",
        "capvert": "🇨🇻",
        "caracas": "🇻🇪",
        "card": "💳",
        "cardiff": "🇬🇧",
        "cards": "💳",
        "carolo": "🇧🇪",
        "carolos": "🇧🇪",
        "carte": "💳",
        "casablanca": "🇲🇦",
        "casamance": "🇸🇳",
        "casaoui": "🇲🇦",
        "cash": "💸",
        "casino": "🎰",
        "casque": "🎧",
        "casse": "💔",
        "cassee": "💔",
        "castle": "🏰",
        "catane": "🇮🇹",
        "catania": "🇮🇹",
        "cauchemar": "😱",
        "cel": "⛓️",
        "celebrate": "🎉",
        "celebration": "🎉",
        "celebre": "🌟",
        "celebrer": "🎉",
        "celebrity": "🌟",
        "cellule": "⛓️",
        "cercueil": "⚰️",
        "cerise": "🍒",
        "certif": "💿",
        "certifie": "💿",
        "cerveau": "🧠",
        "chagrin": "😭",
        "chain": "💎",
        "chaine": "⛓️",
        "chaines": "⛓️",
        "chains": "⛓️",
        "chaleur": "🥵",
        "chambre": "🏠",
        "champagne": "🍾",
        "champigny": "🇫🇷",
        "champion": "🏆",
        "champions": "🏆",
        "chance": "🍀",
        "chanel": "👜",
        "chanme": "🔥",
        "chanson": "🎵",
        "chansons": "🎵",
        "chante": "🎤",
        "chanter": "🎤",
        "chantes": "🎤",
        "chanteur": "🎤",
        "chanteuse": "🎤",
        "chaouen": "🇲🇦",
        "charbon": "⛏️",
        "charbonne": "⛏️",
        "charbonner": "⛏️",
        "charbonnes": "⛏️",
        "charleroi": "🇧🇪",
        "charlois": "🇳🇱",
        "charme": "😏",
        "charmer": "😏",
        "chateau": "🏰",
        "chaud": "🔥",
        "chaude": "🔥",
        "chauds": "🔥",
        "chaytane": "😈",
        "cheers": "🥂",
        "chef": "👑",
        "chefchaouen": "🇲🇦",
        "chelles": "🇫🇷",
        "chelou": "🤨",
        "cheri": "❤️",
        "cherie": "❤️",
        "cherries": "🍒",
        "cherry": "🍒",
        "cheval": "🐎",
        "chevaux": "🐎",
        "chevre": "🐐",
        "chicago": "🇺🇸",
        "chicha": "💨",
        "chicken": "🍗",
        "chicky": "😍",
        "chien": "🐶",
        "chiens": "🐶",
        "child": "👶",
        "children": "👶",
        "chile": "🇨🇱",
        "chilean": "🇨🇱",
        "chili": "🇨🇱",
        "chilien": "🇨🇱",
        "chilienne": "🇨🇱",
        "chimeid": "😍",
        "china": "🇨🇳",
        "chine": "🇨🇳",
        "chinees": "🇨🇳",
        "chiner": "😏",
        "chinese": "🇨🇳",
        "chinois": "🇨🇳",
        "chinoise": "🇨🇳",
        "chitane": "😈",
        "chlef": "🇩🇿",
        "chocolade": "🍫",
        "chocolat": "🍫",
        "chocolate": "🍫",
        "choppa": "🔫",
        "chopper": "🔫",
        "christmas": "🎄",
        "christmaseiland": "🇨🇽",
        "chrono": "⏰",
        "church": "⛪",
        "chut": "🤫",
        "chute": "📉",
        "chuter": "📉",
        "chypre": "🇨🇾",
        "cible": "🎯",
        "cibles": "🎯",
        "ciel": "☁️",
        "cigarette": "🚬",
        "cigarettes": "🚬",
        "cite": "🏙️",
        "cites": "🏙️",
        "cities": "🏙️",
        "city": "🏙️",
        "clan": "🤝",
        "clash": "👊",
        "clashs": "👊",
        "cle": "🔑",
        "clermont": "🇫🇷",
        "clermontferrand": "🇫🇷",
        "cles": "🗝️",
        "cleveland": "🇺🇸",
        "clichy": "🇫🇷",
        "clichysousbois": "🇫🇷",
        "clip": "📺",
        "clips": "📺",
        "clock": "⏰",
        "clope": "🚬",
        "clopes": "🚬",
        "clothes": "👕",
        "clown": "🤡",
        "clownen": "🤡",
        "clowns": "🤡",
        "club": "🪩",
        "clubs": "🪩",
        "cluj": "🇷🇴",
        "coat": "🧥",
        "cocaine": "❄️",
        "cocody": "🇨🇮",
        "cocoseilanden": "🇨🇨",
        "codeine": "🥤",
        "coeur": "❤️",
        "coffee": "☕",
        "cognac": "🥃",
        "coimbra": "🇵🇹",
        "coke": "❄️",
        "cold": "🥶",
        "colder": "🥶",
        "colere": "😤",
        "college": "🏫",
        "colombia": "🇨🇴",
        "colombiaan": "🇨🇴",
        "colombian": "🇨🇴",
        "colombie": "🇨🇴",
        "colombien": "🇨🇴",
        "colombienne": "🇨🇴",
        "colors": "🌈",
        "colours": "🌈",
        "combat": "⚔️",
        "combats": "⚔️",
        "comoren": "🇰🇲",
        "comores": "🇰🇲",
        "comorien": "🇰🇲",
        "comorienne": "🇰🇲",
        "comoros": "🇰🇲",
        "compton": "🇺🇸",
        "conakry": "🇬🇳",
        "conde": "🚨",
        "condes": "🚨",
        "congo": "🇨🇩",
        "congobrazzaville": "🇨🇬",
        "congokinshasa": "🇨🇩",
        "congolais": "🇨🇩",
        "congolaise": "🇨🇩",
        "congolese": "🇨🇩",
        "connard": "🤬",
        "connards": "🤬",
        "connasse": "🤬",
        "constantine": "🇩🇿",
        "constantinople": "🇹🇷",
        "contente": "😊",
        "cookeilanden": "🇨🇰",
        "cool": "😎",
        "cop": "🚨",
        "copacabana": "🇧🇷",
        "copain": "💕",
        "copenhagen": "🇩🇰",
        "copenhague": "🇩🇰",
        "copine": "💕",
        "cops": "🚨",
        "coran": "📖",
        "corazon": "❤️",
        "corbeil": "🇫🇷",
        "coree": "🇰🇷",
        "coreen": "🇰🇷",
        "coreenne": "🇰🇷",
        "cosmos": "🌌",
        "cotonou": "🇧🇯",
        "couleurs": "🌈",
        "couple": "💕",
        "couples": "💕",
        "couplet": "🎙️",
        "couplets": "🎶",
        "courbevoie": "🇫🇷",
        "courent": "🏃",
        "courir": "🏃",
        "courneuve": "🇫🇷",
        "couronne": "👑",
        "couronnes": "👑",
        "courtrai": "🇧🇪",
        "couteau": "🔪",
        "couteaux": "🔪",
        "coventry": "🇬🇧",
        "cracovie": "🇵🇱",
        "crap": "💩",
        "crari": "🤥",
        "crash": "💥",
        "crazy": "🤯",
        "creditcard": "💳",
        "crepuscule": "🌇",
        "creteil": "🇫🇷",
        "creve": "💀",
        "crever": "💀",
        "crew": "🤝",
        "cried": "😭",
        "cries": "😭",
        "croate": "🇭🇷",
        "croatia": "🇭🇷",
        "croatian": "🇭🇷",
        "croatie": "🇭🇷",
        "crocodile": "🐊",
        "crown": "👑",
        "croydon": "🇬🇧",
        "cry": "😭",
        "crying": "😭",
        "cuba": "🇨🇺",
        "cubaan": "🇨🇺",
        "cubain": "🇨🇺",
        "cubaine": "🇨🇺",
        "cuban": "🇨🇺",
        "cube": "🧊",
        "cubes": "🧊",
        "cuffs": "🔒",
        "culiacan": "🇲🇽",
        "curacao": "🇨🇼",
        "curitiba": "🇧🇷",
        "cusco": "🇵🇪",
        "cute": "😍",
        "cyprus": "🇨🇾",
        "czechia": "🇨🇿",
        "cœur": "❤️",
        "cœurbrise": "💔",
        "dad": "👨",
        "daddy": "👨",
        "dakar": "🇸🇳",
        "dallas": "🇺🇸",
        "daloa": "🇨🇮",
        "damas": "🇸🇾",
        "damascus": "🇸🇾",
        "damn": "🤬",
        "damsco": "🇳🇱",
        "damsko": "🇳🇱",
        "dance": "🕺",
        "danced": "🕺",
        "dancefloor": "🕺",
        "dancer": "🕺",
        "dances": "🕺",
        "dancing": "🕺",
        "danemark": "🇩🇰",
        "danish": "🇩🇰",
        "dankbaar": "🫶",
        "danois": "🇩🇰",
        "danoise": "🇩🇰",
        "dansait": "🕺",
        "danse": "🕺",
        "dansen": "🕺",
        "dansent": "🕺",
        "danser": "🕺",
        "danses": "🕺",
        "danseuse": "💃",
        "dansez": "🕺",
        "dansons": "🕺",
        "danst": "🕺",
        "danste": "🕺",
        "dark": "🖤",
        "darling": "❤️",
        "daron": "👨",
        "daronne": "👩‍👦",
        "dawg": "🤝",
        "dawn": "🌅",
        "dead": "💀",
        "deadass": "💯",
        "death": "💀",
        "deaths": "💀",
        "delft": "🇳🇱",
        "delhi": "🇮🇳",
        "demon": "😈",
        "demons": "😈",
        "denemarken": "🇩🇰",
        "denhaag": "🇳🇱",
        "denk": "🤔",
        "denken": "🤔",
        "denmark": "🇩🇰",
        "denver": "🇺🇸",
        "depressed": "😢",
        "depression": "😢",
        "deprime": "😢",
        "deprimee": "😢",
        "desole": "🥺",
        "destin": "🍀",
        "destiny": "🍀",
        "deter": "💪",
        "detroit": "🇺🇸",
        "deur": "🚪",
        "deuren": "🚪",
        "deurne": "🇧🇪",
        "devil": "😈",
        "diable": "😈",
        "diables": "😈",
        "diamant": "💎",
        "diamants": "💎",
        "diamond": "💎",
        "diamonds": "💎",
        "diams": "💎",
        "died": "💀",
        "dies": "💀",
        "dieu": "🙏",
        "dieux": "🙏",
        "dijon": "🇫🇷",
        "dilbeek": "🇧🇪",
        "dinant": "🇧🇪",
        "dingo": "🤯",
        "dingue": "🤯",
        "dinguerie": "🔥",
        "dior": "👜",
        "disco": "🪩",
        "discotheque": "🪩",
        "disque": "💿",
        "disques": "💿",
        "diva": "💅",
        "dj": "🎧",
        "djazair": "🇩🇿",
        "djeddah": "🇸🇦",
        "djelfa": "🇩🇿",
        "djenne": "🇲🇱",
        "djerba": "🇹🇳",
        "djibouti": "🇩🇯",
        "dm": "📱",
        "dms": "📱",
        "doden": "💀",
        "dodo": "😴",
        "dodoma": "🇹🇿",
        "doekoe": "💸",
        "doekoes": "💸",
        "doel": "🎯",
        "doelen": "🎯",
        "doezoe": "💸",
        "dog": "🐶",
        "doggy": "🐶",
        "dogs": "🐶",
        "doha": "🇶🇦",
        "doigt": "✋",
        "doigts": "✋",
        "dolisie": "🇨🇬",
        "dollar": "💸",
        "dollars": "💸",
        "dominica": "🇩🇲",
        "dominicain": "🇩🇴",
        "dominicaine": "🇩🇴",
        "dominican": "🇩🇴",
        "donder": "⛈️",
        "dood": "💀",
        "doornik": "🇧🇪",
        "dordrecht": "🇳🇱",
        "dormais": "😴",
        "dormir": "💤",
        "dors": "😴",
        "dort": "😴",
        "dortmund": "🇩🇪",
        "douala": "🇨🇲",
        "doudoune": "🧥",
        "draak": "🐉",
        "drache": "🌧️",
        "draco": "🔫",
        "dragon": "🐉",
        "dragons": "🐉",
        "drancy": "🇫🇷",
        "drank": "🥃",
        "draps": "🛏️",
        "dream": "💤",
        "dreaming": "💤",
        "drerrie": "🤝",
        "drerries": "🤝",
        "dresde": "🇩🇪",
        "dresden": "🇩🇪",
        "driouch": "🇲🇦",
        "drip": "💧",
        "dripped": "💧",
        "drippin": "💧",
        "dripping": "💧",
        "drippy": "💧",
        "drole": "😂",
        "dromen": "💤",
        "dronken": "🥃",
        "droom": "💤",
        "drops": "💧",
        "drum": "🥁",
        "drums": "🥁",
        "drunk": "🥃",
        "druppel": "💧",
        "dschang": "🇨🇲",
        "dubai": "🇦🇪",
        "dublin": "🇮🇪",
        "dubrovnik": "🇭🇷",
        "duinkerke": "🇫🇷",
        "duitser": "🇩🇪",
        "duitsland": "🇩🇪",
        "duivel": "😈",
        "duivels": "😈",
        "dunkerque": "🇫🇷",
        "durban": "🇿🇦",
        "durres": "🇦🇱",
        "durum": "🥙",
        "dushi": "❤️",
        "dusseldorf": "🇩🇪",
        "dutch": "🇳🇱",
        "dying": "💀",
        "dz": "🇩🇿",
        "dzair": "🇩🇿",
        "dzairi": "🇩🇿",
        "dzayer": "🇩🇿",
        "dzeyer": "🇩🇿",
        "dziri": "🇩🇿",
        "eagle": "🦅",
        "earn": "🤑",
        "earning": "🤑",
        "earth": "🌍",
        "eat": "🍔",
        "eating": "🍔",
        "eau": "💧",
        "ebolowa": "🇨🇲",
        "echt": "💯",
        "eclair": "⚡",
        "ecole": "🏫",
        "ecoles": "🏫",
        "ecoute": "👂",
        "ecouter": "👂",
        "ecoutes": "👂",
        "ecouteurs": "🎧",
        "ecsta": "💊",
        "ecstasy": "💊",
        "ecuador": "🇪🇨",
        "edimbourg": "🇬🇧",
        "edinburgh": "🇬🇧",
        "eenzaam": "💔",
        "eer": "🫡",
        "eeuwig": "♾️",
        "effraye": "😱",
        "eglise": "⛪",
        "egypt": "🇪🇬",
        "egypte": "🇪🇬",
        "egyptenaar": "🇪🇬",
        "egyptian": "🇪🇬",
        "egyptien": "🇪🇬",
        "egyptienne": "🇪🇬",
        "eikel": "🤬",
        "eiland": "🏝️",
        "eindhoven": "🇳🇱",
        "eldjazair": "🇩🇿",
        "electric": "⚡",
        "electrique": "⚡",
        "eljadida": "🇲🇦",
        "elmaghrib": "🇲🇦",
        "elsene": "🇧🇪",
        "embrasse": "💋",
        "embrasser": "💋",
        "embrasses": "💋",
        "embrouille": "👊",
        "embrouilles": "👊",
        "emirates": "🇦🇪",
        "emirati": "🇦🇪",
        "emirats": "🇦🇪",
        "energie": "⚡",
        "energy": "⚡",
        "enerve": "😤",
        "enfant": "👶",
        "enfants": "👶",
        "enfer": "😈",
        "enferme": "🔒",
        "enflamme": "🔥",
        "enflammer": "🔥",
        "enfoire": "🤬",
        "enfoires": "🤬",
        "eng": "😱",
        "engel": "😇",
        "engeland": "🇬🇧",
        "england": "🇬🇧",
        "english": "🇬🇧",
        "ennui": "🙄",
        "enregistre": "🎙️",
        "enregistrer": "🎙️",
        "enschede": "🇳🇱",
        "ensemble": "💕",
        "entendre": "👂",
        "entends": "👂",
        "enterrement": "⚰️",
        "enugu": "🇳🇬",
        "envieux": "😒",
        "ep": "💿",
        "epinay": "🇫🇷",
        "epouse": "💕",
        "equateur": "🇪🇨",
        "equatoriaalguinea": "🇬🇶",
        "equipe": "🤝",
        "eritrea": "🇪🇷",
        "errachidia": "🇲🇦",
        "erythree": "🇪🇷",
        "escalier": "🏚️",
        "eschsuralzette": "🇱🇺",
        "eskisehir": "🇹🇷",
        "espace": "🚀",
        "espagne": "🇪🇸",
        "espagnol": "🇪🇸",
        "espagnole": "🇪🇸",
        "espoir": "🤞",
        "esprit": "🧠",
        "essaouira": "🇲🇦",
        "estland": "🇪🇪",
        "estonia": "🇪🇪",
        "estonie": "🇪🇪",
        "eswatini": "🇸🇿",
        "etatsunis": "🇺🇸",
        "ete": "☀️",
        "eten": "🍔",
        "eternel": "♾️",
        "eternelle": "♾️",
        "eternite": "♾️",
        "ethiopia": "🇪🇹",
        "ethiopian": "🇪🇹",
        "ethiopie": "🇪🇹",
        "ethiopien": "🇪🇹",
        "ethiopienne": "🇪🇹",
        "etoile": "⭐",
        "etoiles": "⭐",
        "etterbeek": "🇧🇪",
        "eupen": "🇧🇪",
        "euro": "💸",
        "euros": "💸",
        "evening": "🌙",
        "evere": "🇧🇪",
        "evil": "😈",
        "evry": "🇫🇷",
        "ewa": "👋",
        "ex": "💔",
        "excuse": "🥺",
        "excuses": "🥺",
        "exes": "💔",
        "explose": "💣",
        "exploser": "💣",
        "explosion": "💣",
        "eye": "👀",
        "eyes": "👀",
        "fac": "🏫",
        "facebook": "📱",
        "facetime": "📱",
        "fache": "😤",
        "facts": "💯",
        "faeroer": "🇫🇴",
        "faka": "👋",
        "fake": "🐍",
        "fakes": "🐍",
        "falklandeilanden": "🇫🇰",
        "fam": "🤝",
        "fame": "🌟",
        "familie": "👪",
        "famille": "👪",
        "family": "👪",
        "famous": "🌟",
        "fantome": "👻",
        "faranah": "🇬🇳",
        "fast": "🏎️",
        "father": "👨",
        "fatigue": "😴",
        "fatoe": "😂",
        "fawaka": "👋",
        "fdp": "🤬",
        "fear": "😱",
        "fears": "😱",
        "feds": "🚨",
        "feest": "🎉",
        "feesten": "🎉",
        "feestje": "🎉",
        "feet": "🦶",
        "feijenoord": "🇳🇱",
        "fell": "📉",
        "femme": "💕",
        "fendi": "👜",
        "ferrari": "🏎️",
        "fete": "🎉",
        "fetes": "🎉",
        "feu": "🔥",
        "feux": "🔥",
        "fiance": "💍",
        "fiancee": "💍",
        "fidele": "🫡",
        "fidelite": "🫡",
        "fidji": "🇫🇯",
        "fiesta": "🎉",
        "fiets": "🚲",
        "fieu": "🤝",
        "fight": "👊",
        "fighting": "👊",
        "fights": "👊",
        "fiji": "🇫🇯",
        "filipijnen": "🇵🇭",
        "filipino": "🇵🇭",
        "finger": "✋",
        "fingers": "✋",
        "finland": "🇫🇮",
        "finlandais": "🇫🇮",
        "finlandaise": "🇫🇮",
        "finlande": "🇫🇮",
        "finnish": "🇫🇮",
        "fire": "🔥",
        "fireee": "🔥",
        "firenze": "🇮🇹",
        "fires": "🔥",
        "fittie": "👊",
        "fitties": "👊",
        "flame": "🔥",
        "flames": "🔥",
        "flamme": "🔥",
        "flammes": "🔥",
        "flash": "📸",
        "flashs": "📸",
        "fles": "🍾",
        "flessen": "🍾",
        "fleur": "🌹",
        "fleurs": "🌸",
        "flic": "🚨",
        "flics": "🚨",
        "flingue": "🔫",
        "flingues": "🔫",
        "flippe": "😱",
        "flipper": "😱",
        "flirt": "😏",
        "flirter": "😏",
        "floes": "💸",
        "florida": "🇺🇸",
        "floride": "🇺🇸",
        "flouze": "💸",
        "flow": "🎤",
        "flower": "🌹",
        "flowers": "🌸",
        "fly": "🕊️",
        "flying": "🕊️",
        "fnideq": "🇲🇦",
        "fog": "🌫️",
        "folle": "🤯",
        "followers": "📱",
        "fomboni": "🇰🇲",
        "food": "🍔",
        "foot": "⚽",
        "football": "⚽",
        "force": "💪",
        "forest": "🌳",
        "foret": "🌳",
        "fortdefrance": "🇲🇶",
        "fortnite": "🎮",
        "fortune": "💰",
        "foto": "📸",
        "fotos": "📸",
        "fou": "🤯",
        "fous": "🤯",
        "francais": "🇫🇷",
        "francaise": "🇫🇷",
        "france": "🇫🇷",
        "francfort": "🇩🇪",
        "frangin": "🤝",
        "frankfurt": "🇩🇪",
        "frankrijk": "🇫🇷",
        "fransen": "🇫🇷",
        "fransguyana": "🇬🇫",
        "fransman": "🇫🇷",
        "franspolynesie": "🇵🇫",
        "frappe": "👊",
        "frapper": "👊",
        "free": "🕊️",
        "freestyle": "🎙️",
        "freestyles": "🎙️",
        "freeze": "❄️",
        "freezing": "❄️",
        "frelo": "🤝",
        "french": "🇫🇷",
        "frere": "🤝",
        "freres": "🤝",
        "frero": "🤝",
        "frerot": "🤝",
        "frfr": "💯",
        "fric": "💸",
        "friday": "📅",
        "friend": "🤝",
        "friends": "🤝",
        "fries": "🍟",
        "friet": "🍟",
        "frightened": "😱",
        "fringues": "👕",
        "frites": "🍟",
        "froid": "❄️",
        "froide": "❄️",
        "froids": "❄️",
        "frozen": "🥶",
        "fuck": "🤬",
        "fucked": "🤬",
        "fucking": "🤬",
        "fuckoff": "🖕",
        "fuego": "🔥",
        "fuir": "🏃",
        "fuis": "🏃",
        "fuite": "🏃",
        "fume": "💨",
        "fumee": "💨",
        "fumer": "💨",
        "fumes": "💨",
        "funchal": "🇵🇹",
        "funeral": "⚰️",
        "funny": "😂",
        "furieux": "😤",
        "furious": "😤",
        "fusee": "🚀",
        "gabber": "🤝",
        "gabes": "🇹🇳",
        "gabon": "🇬🇦",
        "gabonais": "🇬🇦",
        "gabonaise": "🇬🇦",
        "gadji": "💕",
        "gafsa": "🇹🇳",
        "gagnant": "🏆",
        "gagne": "🤑",
        "gagner": "🏆",
        "gagnes": "🤑",
        "galaxie": "🌌",
        "galaxy": "🌌",
        "galere": "😩",
        "galsen": "🇸🇳",
        "galway": "🇮🇪",
        "gambia": "🇬🇲",
        "gambie": "🇬🇲",
        "game": "🎮",
        "gamin": "👶",
        "gamins": "👶",
        "gamos": "🏎️",
        "gand": "🇧🇪",
        "gang": "🤝",
        "gannu": "🔫",
        "ganshoren": "🇧🇪",
        "gantois": "🇧🇪",
        "gao": "🇲🇱",
        "garges": "🇫🇷",
        "garoua": "🇨🇲",
        "gateau": "🎂",
        "gaza": "🇵🇸",
        "gaziantep": "🇹🇷",
        "gdansk": "🇵🇱",
        "gebed": "🙏",
        "gedachten": "🧠",
        "geeked": "🥴",
        "geheim": "🤫",
        "geit": "🐐",
        "gek": "🤯",
        "geld": "💸",
        "gelsenkirchen": "🇩🇪",
        "geluk": "🍀",
        "gelukkig": "😊",
        "gemist": "💔",
        "geneva": "🇨🇭",
        "geneve": "🇨🇭",
        "genk": "🇧🇪",
        "gennevilliers": "🇫🇷",
        "genoa": "🇮🇹",
        "genova": "🇮🇹",
        "gent": "🇧🇪",
        "georgie": "🇬🇪",
        "german": "🇩🇪",
        "germany": "🇩🇪",
        "gestoord": "🤯",
        "gevallen": "📉",
        "gevangenis": "⛓️",
        "gewond": "🩹",
        "gewonnen": "🏆",
        "gezegend": "🙏",
        "ghana": "🇬🇭",
        "ghanaian": "🇬🇭",
        "ghaneen": "🇬🇭",
        "ghaneenne": "🇬🇭",
        "ghardaia": "🇩🇿",
        "ghent": "🇧🇪",
        "ghost": "👻",
        "ghosted": "👻",
        "ghosting": "👻",
        "gibraltar": "🇬🇮",
        "gin": "🥃",
        "girlfriend": "💕",
        "gitaar": "🎸",
        "givenchy": "👜",
        "glace": "🥶",
        "glacial": "❄️",
        "glacon": "🧊",
        "glacons": "🧊",
        "glasgow": "🇬🇧",
        "glimlach": "😊",
        "globe": "🌍",
        "glock": "🔫",
        "glocks": "🔫",
        "gng": "🤝",
        "goal": "🎯",
        "goat": "🐐",
        "goated": "🐐",
        "god": "🙏",
        "godverdomme": "🤬",
        "gokken": "🎰",
        "gold": "📀",
        "golri": "😂",
        "golven": "🌊",
        "goma": "🇨🇩",
        "gonaives": "🇭🇹",
        "gorgeous": "😍",
        "gosse": "👶",
        "gosses": "👶",
        "goteborg": "🇸🇪",
        "gothenburg": "🇸🇪",
        "goud": "📀",
        "goutte": "💧",
        "gova": "🚘",
        "gow": "💕",
        "graille": "🍔",
        "grailler": "🍔",
        "grandbassam": "🇨🇮",
        "grandmere": "👴",
        "grandpere": "👴",
        "grappig": "😂",
        "grateful": "🫶",
        "graz": "🇦🇹",
        "grece": "🇬🇷",
        "greece": "🇬🇷",
        "greek": "🇬🇷",
        "greenland": "🇬🇱",
        "grenada": "🇬🇩",
        "grenoble": "🇫🇷",
        "griek": "🇬🇷",
        "griekenland": "🇬🇷",
        "grigny": "🇫🇷",
        "grind": "⛏️",
        "grinder": "⛏️",
        "grinding": "⛏️",
        "groei": "📈",
        "groenland": "🇬🇱",
        "groningen": "🇳🇱",
        "groove": "🎶",
        "grow": "📈",
        "growing": "📈",
        "gsm": "📱",
        "gta": "🎮",
        "guadalajara": "🇲🇽",
        "guadeloupe": "🇬🇵",
        "guadeloupeen": "🇬🇵",
        "guadeloupeenne": "🇬🇵",
        "guam": "🇬🇺",
        "guap": "💸",
        "guatemala": "🇬🇹",
        "gucci": "👜",
        "guediawaye": "🇸🇳",
        "guelmim": "🇲🇦",
        "guernesey": "🇬🇬",
        "guerre": "⚔️",
        "guerres": "⚔️",
        "guignol": "🤡",
        "guignols": "🤡",
        "guinea": "🇬🇳",
        "guineabissau": "🇬🇼",
        "guinean": "🇬🇳",
        "guinee": "🇬🇳",
        "guineebissau": "🇬🇼",
        "guineen": "🇬🇳",
        "guineenne": "🇬🇳",
        "guitar": "🎸",
        "guitare": "🎸",
        "gun": "🔫",
        "guns": "🔫",
        "guyana": "🇬🇾",
        "guyanais": "🇬🇫",
        "guyanaise": "🇬🇫",
        "gwada": "🇬🇵",
        "gyal": "😍",
        "gym": "💪",
        "gyrophare": "🚨",
        "haai": "🦈",
        "haarlem": "🇳🇱",
        "haat": "😤",
        "habibi": "❤️",
        "habibti": "❤️",
        "hackney": "🇬🇧",
        "haha": "😂",
        "hahaha": "😂",
        "haine": "😤",
        "haineux": "😡",
        "haiti": "🇭🇹",
        "haitian": "🇭🇹",
        "haitien": "🇭🇹",
        "haitienne": "🇭🇹",
        "hajj": "🕋",
        "hall": "🏚️",
        "halls": "🏚️",
        "hambourg": "🇩🇪",
        "hamburg": "🇩🇪",
        "hamdoulah": "🙏",
        "hamdoulillah": "🙏",
        "hamdoullah": "🙏",
        "hamdulillah": "🙏",
        "hammamet": "🇹🇳",
        "hand": "✋",
        "handboeien": "🔒",
        "handcuffs": "🔒",
        "handen": "✋",
        "hands": "✋",
        "hannover": "🇩🇪",
        "hanoi": "🇻🇳",
        "hanovre": "🇩🇪",
        "happiness": "😊",
        "happy": "😊",
        "harlem": "🗽",
        "hart": "❤️",
        "hash": "🌿",
        "hasj": "🌿",
        "hasselt": "🇧🇪",
        "hate": "😤",
        "hated": "😡",
        "haten": "😡",
        "hater": "😡",
        "haters": "😡",
        "hating": "😡",
        "havana": "🇨🇺",
        "havane": "🇨🇺",
        "havanna": "🇨🇺",
        "hawaii": "🇺🇸",
        "hayati": "❤️",
        "head": "🧠",
        "headphones": "🎧",
        "heads": "🧠",
        "hear": "👂",
        "heard": "👂",
        "heart": "❤️",
        "heartbreak": "💔",
        "heartbroken": "💔",
        "heat": "🔥",
        "heater": "🔥",
        "heaven": "😇",
        "heelal": "🌌",
        "heels": "👠",
        "heer": "🙏",
        "heerlen": "🇳🇱",
        "heet": "🔥",
        "heilig": "😇",
        "hel": "😈",
        "hell": "😈",
        "helmond": "🇳🇱",
        "helsinki": "🇫🇮",
        "hemel": "☁️",
        "hennessy": "🥃",
        "henny": "🥃",
        "heraklion": "🇬🇷",
        "herbe": "🌿",
        "herfst": "🍂",
        "herinnering": "🔙",
        "herinneringen": "🔙",
        "hermes": "👜",
        "herstal": "🇧🇪",
        "hess": "😩",
        "heter": "🔥",
        "heureuse": "😊",
        "heureux": "😊",
        "hexagone": "🇫🇷",
        "hihi": "😂",
        "hilversum": "🇳🇱",
        "hit": "🔥",
        "hits": "🔥",
        "hiver": "❄️",
        "hoceima": "🇲🇦",
        "holiday": "🏖️",
        "holidays": "🏖️",
        "holland": "🇳🇱",
        "hollandais": "🇳🇱",
        "hollande": "🇳🇱",
        "hollywood": "🇺🇸",
        "holy": "😇",
        "home": "🏠",
        "homie": "🤝",
        "homies": "🤝",
        "homs": "🇸🇾",
        "hond": "🐶",
        "honden": "🐶",
        "honduras": "🇭🇳",
        "honey": "🍯",
        "hongarije": "🇭🇺",
        "hongkong": "🇭🇰",
        "hongrie": "🇭🇺",
        "honing": "🍯",
        "honneur": "🫡",
        "honor": "🫡",
        "honte": "😳",
        "hood": "🏙️",
        "hoods": "🏙️",
        "hoofd": "🧠",
        "hoofddorp": "🇳🇱",
        "hook": "🎶",
        "hookah": "💨",
        "hooks": "🎶",
        "hoor": "👂",
        "hope": "🤞",
        "horen": "👂",
        "horloge": "⏰",
        "horse": "🐎",
        "horses": "🐎",
        "hot": "🔥",
        "hotel": "🏨",
        "hotels": "🏨",
        "hou": "❤️",
        "house": "🏠",
        "houses": "🏠",
        "houston": "🇺🇸",
        "hug": "🤗",
        "hugs": "🤗",
        "huil": "😭",
        "huilde": "😭",
        "huilen": "😭",
        "huilt": "😭",
        "huis": "🏠",
        "hungary": "🇭🇺",
        "hurghada": "🇪🇬",
        "hurt": "🩹",
        "hurting": "🩹",
        "husband": "💕",
        "hustle": "⛏️",
        "hustler": "⛏️",
        "hustlers": "⛏️",
        "hustling": "⛏️",
        "ibadan": "🇳🇬",
        "ibiza": "🌴",
        "ice": "💎",
        "iced": "💎",
        "iceland": "🇮🇸",
        "icy": "💎",
        "idea": "💡",
        "ideas": "💡",
        "idee": "💡",
        "idees": "💡",
        "ieper": "🇧🇪",
        "ier": "🇮🇪",
        "ierland": "🇮🇪",
        "ifrane": "🇲🇦",
        "ijs": "❄️",
        "ijsland": "🇮🇸",
        "ile": "🏝️",
        "iles": "🏝️",
        "imzouren": "🇲🇦",
        "incendie": "🔥",
        "inchallah": "🙏",
        "inde": "🇮🇳",
        "india": "🇮🇳",
        "indiaas": "🇮🇳",
        "indian": "🇮🇳",
        "indianapolis": "🇺🇸",
        "indic": "🐀",
        "indien": "🇮🇳",
        "indienne": "🇮🇳",
        "indonesia": "🇮🇩",
        "indonesian": "🇮🇩",
        "indonesie": "🇮🇩",
        "indonesien": "🇮🇩",
        "indonesienne": "🇮🇩",
        "infinity": "♾️",
        "innocent": "😇",
        "innsbruck": "🇦🇹",
        "insane": "🤯",
        "inshallah": "🙏",
        "insta": "📸",
        "instagram": "📱",
        "ipanema": "🇧🇷",
        "iphone": "📱",
        "irak": "🇮🇶",
        "irakees": "🇮🇶",
        "irakien": "🇮🇶",
        "irakienne": "🇮🇶",
        "iran": "🇮🇷",
        "iranian": "🇮🇷",
        "iranien": "🇮🇷",
        "iranienne": "🇮🇷",
        "iranier": "🇮🇷",
        "iraq": "🇮🇶",
        "iraqi": "🇮🇶",
        "ireland": "🇮🇪",
        "irish": "🇮🇪",
        "irlandais": "🇮🇪",
        "irlandaise": "🇮🇪",
        "irlande": "🇮🇪",
        "islamabad": "🇵🇰",
        "island": "🏝️",
        "islande": "🇮🇸",
        "islands": "🏝️",
        "israel": "🇮🇱",
        "istanbul": "🇹🇷",
        "italiaan": "🇮🇹",
        "italian": "🇮🇹",
        "italie": "🇮🇹",
        "italien": "🇮🇹",
        "italienne": "🇮🇹",
        "italy": "🇮🇹",
        "ivoire": "🇨🇮",
        "ivoirien": "🇨🇮",
        "ivoirienne": "🇨🇮",
        "ivoorkust": "🇨🇮",
        "ivorian": "🇨🇮",
        "ivry": "🇫🇷",
        "ixelles": "🇧🇪",
        "izmir": "🇹🇷",
        "jacket": "🧥",
        "jackpot": "🎰",
        "jacksonville": "🇺🇸",
        "jacmel": "🇭🇹",
        "jail": "⛓️",
        "jailed": "⛓️",
        "jakarta": "🇮🇩",
        "jaloers": "😒",
        "jaloezie": "😒",
        "jalouse": "😒",
        "jalousie": "😒",
        "jaloux": "😒",
        "jamaica": "🇯🇲",
        "jamaicaan": "🇯🇲",
        "jamaicain": "🇯🇲",
        "jamaicaine": "🇯🇲",
        "jamaican": "🇯🇲",
        "jamaique": "🇯🇲",
        "jamdown": "🇯🇲",
        "janna": "😇",
        "jannah": "😇",
        "japan": "🇯🇵",
        "japanese": "🇯🇵",
        "japanner": "🇯🇵",
        "japon": "🇯🇵",
        "japonais": "🇯🇵",
        "japonaise": "🇯🇵",
        "jas": "🧥",
        "jealous": "😒",
        "jealousy": "😒",
        "jeddah": "🇸🇦",
        "jemen": "🇾🇪",
        "jenin": "🇵🇸",
        "jerba": "🇹🇳",
        "jesus": "🙏",
        "jet": "✈️",
        "jets": "✈️",
        "jeu": "🎮",
        "jewelry": "💎",
        "jewels": "💎",
        "jezus": "🙏",
        "jijel": "🇩🇿",
        "job": "💼",
        "jobs": "💼",
        "joburg": "🇿🇦",
        "johannesburg": "🇿🇦",
        "joie": "😊",
        "joint": "🌿",
        "joints": "🌿",
        "joke": "🤡",
        "jokes": "🤡",
        "jolie": "😍",
        "jonko": "🌿",
        "jonkoe": "🌿",
        "jordan": "👟",
        "jordanian": "🇯🇴",
        "jordanie": "🇯🇴",
        "jordanien": "🇯🇴",
        "jordanienne": "🇯🇴",
        "jordans": "👟",
        "joy": "😊",
        "jozi": "🇿🇦",
        "jpp": "😂",
        "jsp": "🤷",
        "judge": "⚖️",
        "juge": "⚖️",
        "juges": "⚖️",
        "juice": "🧃",
        "jus": "🧃",
        "justice": "⚖️",
        "juut": "🚨",
        "kaaimaneilanden": "🇰🇾",
        "kaapverdie": "🇨🇻",
        "kaboel": "🇦🇫",
        "kaboul": "🇦🇫",
        "kabul": "🇦🇫",
        "kaduna": "🇳🇬",
        "kairouan": "🇹🇳",
        "kak": "🤬",
        "kalash": "🔫",
        "kalashnikov": "🔫",
        "kamer": "🏠",
        "kameroen": "🇨🇲",
        "kampala": "🇺🇬",
        "kampioen": "🏆",
        "kamsar": "🇬🇳",
        "kananga": "🇨🇩",
        "kankan": "🇬🇳",
        "kanker": "🤬",
        "kano": "🇳🇬",
        "kaolack": "🇸🇳",
        "kapot": "💔",
        "karachi": "🇵🇰",
        "kardash": "🤝",
        "karma": "🍀",
        "karukera": "🇬🇵",
        "kasserine": "🇹🇳",
        "kasteel": "🏰",
        "kawasaki": "🏍️",
        "kayes": "🇲🇱",
        "kayseri": "🇹🇷",
        "kazachstan": "🇰🇿",
        "kazakhstan": "🇰🇿",
        "kebab": "🥙",
        "kelibia": "🇹🇳",
        "kenia": "🇰🇪",
        "kenitra": "🇲🇦",
        "kentucky": "🇺🇸",
        "kenya": "🇰🇪",
        "kerk": "⛪",
        "kers": "🍒",
        "kerst": "🎄",
        "kerstmis": "🎄",
        "ketje": "🇧🇪",
        "keuf": "🚨",
        "keufs": "🚨",
        "keulen": "🇩🇪",
        "key": "🔑",
        "keys": "🗝️",
        "kfc": "🍔",
        "khalis": "💸",
        "khaliss": "💸",
        "kharkiv": "🇺🇦",
        "khartoum": "🇸🇩",
        "khenchela": "🇩🇿",
        "khey": "🤝",
        "kho": "🤝",
        "khouribga": "🇲🇦",
        "kichta": "💸",
        "kicks": "👟",
        "kid": "👶",
        "kidal": "🇲🇱",
        "kids": "👶",
        "kiev": "🇺🇦",
        "kiew": "🇺🇦",
        "kif": "🫶",
        "kiff": "🫶",
        "kiffe": "🫶",
        "kiffer": "🫶",
        "kiffes": "🫶",
        "kigali": "🇷🇼",
        "kikwit": "🇨🇩",
        "kill": "💀",
        "killed": "💀",
        "killer": "💀",
        "killing": "💀",
        "kills": "💀",
        "kinderen": "👶",
        "kindia": "🇬🇳",
        "kindje": "👶",
        "king": "👑",
        "kings": "👑",
        "kinois": "🇨🇩",
        "kinoise": "🇨🇩",
        "kinshasa": "🇨🇩",
        "kirghizstan": "🇰🇬",
        "kirgizie": "🇰🇬",
        "kiribati": "🇰🇮",
        "kisangani": "🇨🇩",
        "kiss": "💋",
        "kissed": "💋",
        "kisses": "💋",
        "kissing": "💋",
        "kitten": "🐱",
        "kitty": "🐱",
        "kizomba": "💃",
        "klap": "👊",
        "klappen": "👊",
        "kleding": "👕",
        "kleren": "👕",
        "kleuren": "🌈",
        "klootzak": "🤬",
        "knaken": "💸",
        "knap": "😍",
        "knappe": "😍",
        "knife": "🔪",
        "knives": "🔪",
        "knockout": "🥊",
        "knokke": "🇧🇪",
        "knuffel": "🤗",
        "knuffelen": "🤗",
        "ko": "🥊",
        "koekelberg": "🇧🇪",
        "koeweit": "🇰🇼",
        "koffie": "☕",
        "kogel": "🔫",
        "kogels": "🔫",
        "kolkata": "🇮🇳",
        "koln": "🇩🇪",
        "kolwezi": "🇨🇩",
        "koning": "👑",
        "koningin": "👑",
        "konya": "🇹🇷",
        "kopenhagen": "🇩🇰",
        "koptelefoon": "🎧",
        "koran": "📖",
        "korea": "🇰🇷",
        "koreaan": "🇰🇷",
        "korean": "🇰🇷",
        "korhogo": "🇨🇮",
        "kortrijk": "🇧🇪",
        "kosova": "🇦🇱",
        "kosovar": "🇽🇰",
        "kosovare": "🇽🇰",
        "kosovo": "🇽🇰",
        "kot": "🏠",
        "koud": "❄️",
        "koude": "❄️",
        "koumassi": "🇨🇮",
        "kourou": "🇬🇫",
        "koutiala": "🇲🇱",
        "koweit": "🇰🇼",
        "kracht": "💪",
        "krachtig": "💪",
        "krakau": "🇵🇱",
        "krakow": "🇵🇱",
        "kralingen": "🇳🇱",
        "kribi": "🇨🇲",
        "kroaat": "🇭🇷",
        "kroatie": "🇭🇷",
        "krokodil": "🐊",
        "kumasi": "🇬🇭",
        "kus": "💋",
        "kush": "🌿",
        "kussen": "💋",
        "kut": "🤬",
        "kuwait": "🇰🇼",
        "kwaad": "😤",
        "kyiv": "🇺🇦",
        "kyoto": "🇯🇵",
        "kyrgyzstan": "🇰🇬",
        "labe": "🇬🇳",
        "lach": "😊",
        "lachen": "😂",
        "lacht": "😂",
        "lachte": "😂",
        "lacoste": "🐊",
        "lacourneuve": "🇫🇷",
        "laeken": "🇧🇪",
        "lagos": "🇳🇬",
        "lahore": "🇵🇰",
        "lambo": "🏎️",
        "lamborghini": "🏎️",
        "lames": "🔪",
        "langue": "👄",
        "laos": "🇱🇦",
        "larache": "🇲🇦",
        "larme": "😭",
        "larmes": "😭",
        "lasgidi": "🇳🇬",
        "lasvegas": "🇺🇸",
        "latenight": "🌙",
        "latvia": "🇱🇻",
        "laugh": "😂",
        "laughed": "😂",
        "laughing": "😂",
        "lausanne": "🇨🇭",
        "lawyer": "⚖️",
        "ldn": "🇬🇧",
        "leader": "👑",
        "lean": "🥤",
        "lebanese": "🇱🇧",
        "lebanon": "🇱🇧",
        "leeds": "🇬🇧",
        "leeuw": "🦁",
        "legit": "💯",
        "leicester": "🇬🇧",
        "leiden": "🇳🇱",
        "leipzig": "🇩🇪",
        "lekker": "😍",
        "lekkere": "😍",
        "lelystad": "🇳🇱",
        "lesotho": "🇱🇸",
        "letland": "🇱🇻",
        "lettonie": "🇱🇻",
        "leuven": "🇧🇪",
        "level": "📈",
        "levres": "💋",
        "lewisham": "🇬🇧",
        "liar": "🤥",
        "liars": "🤥",
        "liasse": "💸",
        "liasses": "💸",
        "liban": "🇱🇧",
        "libanais": "🇱🇧",
        "libanaise": "🇱🇧",
        "libanees": "🇱🇧",
        "libanon": "🇱🇧",
        "liberia": "🇱🇷",
        "libie": "🇱🇾",
        "libre": "🕊️",
        "libreville": "🇬🇦",
        "libya": "🇱🇾",
        "libyan": "🇱🇾",
        "libye": "🇱🇾",
        "libyen": "🇱🇾",
        "licht": "☀️",
        "liechtenstein": "🇱🇮",
        "lied": "🎵",
        "liedje": "🎵",
        "liedjes": "🎵",
        "liefde": "❤️",
        "liefje": "❤️",
        "liege": "🇧🇪",
        "liegeois": "🇧🇪",
        "liegeoise": "🇧🇪",
        "lies": "🤥",
        "lieverd": "❤️",
        "light": "☀️",
        "lightning": "⚡",
        "lights": "☀️",
        "likasi": "🇨🇩",
        "lille": "🇫🇷",
        "lillois": "🇫🇷",
        "lilloise": "🇫🇷",
        "limbe": "🇨🇲",
        "limoges": "🇫🇷",
        "lion": "🦁",
        "lippen": "💋",
        "lips": "💋",
        "liquor": "🥃",
        "lisboa": "🇵🇹",
        "lisbon": "🇵🇹",
        "lisbonne": "🇵🇹",
        "lissabon": "🇵🇹",
        "listen": "👂",
        "listening": "👂",
        "lithuania": "🇱🇹",
        "litouwen": "🇱🇹",
        "lits": "🛏️",
        "lituanie": "🇱🇹",
        "liverpool": "🇬🇧",
        "lmaghrib": "🇲🇦",
        "lmao": "😂",
        "lmfao": "😂",
        "lmghrib": "🇲🇦",
        "loaded": "💰",
        "locked": "⛓️",
        "lockup": "⛓️",
        "loesoe": "🥴",
        "lol": "😂",
        "lome": "🇹🇬",
        "londen": "🇬🇧",
        "london": "🇬🇧",
        "londoner": "🇬🇧",
        "londres": "🇬🇧",
        "lonelier": "💔",
        "lonely": "💔",
        "lord": "🙏",
        "louboutin": "👠",
        "louche": "🤨",
        "louisiana": "🇺🇸",
        "louisiane": "🇺🇸",
        "loup": "🐺",
        "loups": "🐺",
        "louvain": "🇧🇪",
        "louviere": "🇧🇪",
        "louxor": "🇪🇬",
        "love": "❤️",
        "loved": "❤️",
        "lovely": "❤️",
        "lover": "❤️",
        "loves": "❤️",
        "lovin": "❤️",
        "loving": "❤️",
        "lowkey": "🤫",
        "loyal": "🫡",
        "loyalty": "🫡",
        "loyaute": "🫡",
        "lsd": "💊",
        "luanda": "🇦🇴",
        "lubumbashi": "🇨🇩",
        "luck": "🍀",
        "lucky": "🍀",
        "lugano": "🇨🇭",
        "luik": "🇧🇪",
        "luister": "👂",
        "luisteren": "👂",
        "lul": "🤬",
        "lumiere": "☀️",
        "lumieres": "☀️",
        "lundi": "📅",
        "lune": "🌙",
        "lunettes": "🕶️",
        "lushi": "🇨🇩",
        "luton": "🇬🇧",
        "luv": "❤️",
        "luxembourg": "🇱🇺",
        "luxemburg": "🇱🇺",
        "luxor": "🇪🇬",
        "lv": "👜",
        "lycee": "🏫",
        "lying": "🤥",
        "lyon": "🇫🇷",
        "lyonnais": "🇫🇷",
        "lyonnaise": "🇫🇷",
        "lyrics": "🎤",
        "maan": "🌙",
        "maastricht": "🇳🇱",
        "machallah": "🙏",
        "mad": "😤",
        "madagascar": "🇲🇬",
        "madagaskar": "🇲🇬",
        "madder": "😤",
        "madeira": "🇵🇹",
        "madere": "🇵🇹",
        "madinina": "🇲🇶",
        "madrid": "🇪🇸",
        "maghribi": "🇲🇦",
        "magnifique": "😍",
        "mahdia": "🇹🇳",
        "maille": "💸",
        "mains": "✋",
        "maison": "🏠",
        "maisons": "🏠",
        "majorque": "🇪🇸",
        "malade": "🤒",
        "malades": "🤒",
        "malaga": "🇪🇸",
        "malagasy": "🇲🇬",
        "malaisie": "🇲🇾",
        "malawi": "🇲🇼",
        "malaysia": "🇲🇾",
        "maldiven": "🇲🇻",
        "maldives": "🇲🇻",
        "maleisie": "🇲🇾",
        "malgache": "🇲🇬",
        "mali": "🇲🇱",
        "malian": "🇲🇱",
        "malien": "🇲🇱",
        "malienne": "🇲🇱",
        "malines": "🇧🇪",
        "mallorca": "🇪🇸",
        "malmo": "🇸🇪",
        "malta": "🇲🇹",
        "malte": "🇲🇹",
        "mam": "👩‍👦",
        "mama": "👩‍👦",
        "mamacita": "😍",
        "maman": "👩‍👦",
        "mami": "😍",
        "mamie": "👩‍👦",
        "mamou": "🇬🇳",
        "mamoudzou": "🇾🇹",
        "manaus": "🇧🇷",
        "manchester": "🇬🇧",
        "mandem": "🤝",
        "manette": "🎮",
        "mange": "🍔",
        "manger": "🍔",
        "manila": "🇵🇭",
        "manille": "🇵🇭",
        "manoir": "🏰",
        "manque": "💔",
        "manques": "💔",
        "mansion": "🏰",
        "manteau": "🧥",
        "manteslajolie": "🇫🇷",
        "marbella": "🌴",
        "marcory": "🇨🇮",
        "mari": "💕",
        "mariage": "💍",
        "marier": "💍",
        "marijuana": "🌿",
        "maroc": "🇲🇦",
        "marocain": "🇲🇦",
        "marocaine": "🇲🇦",
        "marocco": "🇲🇦",
        "marokkaan": "🇲🇦",
        "marokkaanse": "🇲🇦",
        "marokkanen": "🇲🇦",
        "marokko": "🇲🇦",
        "maroua": "🇨🇲",
        "marrakech": "🇲🇦",
        "marrakesh": "🇲🇦",
        "married": "💍",
        "marry": "💍",
        "marseillais": "⚓",
        "marseille": "⚓",
        "marshalleilanden": "🇲🇭",
        "martil": "🇲🇦",
        "martiniquais": "🇲🇶",
        "martiniquaise": "🇲🇶",
        "martinique": "🇲🇶",
        "maserati": "🏎️",
        "mashallah": "🙏",
        "masr": "🇪🇬",
        "massilia": "⚓",
        "massy": "🇫🇷",
        "masterclass": "🔥",
        "matadi": "🇨🇩",
        "match": "⚽",
        "matin": "🌅",
        "matinik": "🇲🇶",
        "mattie": "🤝",
        "matties": "🤝",
        "mauritania": "🇲🇷",
        "mauritanie": "🇲🇷",
        "mauritanien": "🇲🇷",
        "mauritanienne": "🇲🇷",
        "mauritius": "🇲🇺",
        "mauvais": "😈",
        "mayotte": "🇾🇹",
        "mbandaka": "🇨🇩",
        "mboa": "🇨🇲",
        "mbongo": "💸",
        "mbour": "🇸🇳",
        "mbujimayi": "🇨🇩",
        "mc": "🎤",
        "mcdo": "🍔",
        "mcdonalds": "🍔",
        "mclaren": "🏎️",
        "mcs": "🎤",
        "md": "💊",
        "mdma": "💊",
        "mdr": "😂",
        "mdrr": "😂",
        "mdrrr": "😂",
        "meaux": "🇫🇷",
        "mecca": "🕋",
        "mechant": "😈",
        "mechante": "😈",
        "mechants": "😈",
        "mechelen": "🇧🇪",
        "mecque": "🕋",
        "medellin": "🇨🇴",
        "medenine": "🇹🇳",
        "mekka": "🕋",
        "meknes": "🇲🇦",
        "melbourne": "🇦🇺",
        "melodie": "🎵",
        "melodies": "🎵",
        "melody": "🎵",
        "melun": "🇫🇷",
        "memories": "🔙",
        "memory": "🔙",
        "memphis": "🇺🇸",
        "menottes": "🔒",
        "mensonge": "🤥",
        "mensonges": "🤥",
        "mental": "🤯",
        "menteur": "🤥",
        "menteuse": "🤥",
        "mer": "🌊",
        "mercedes": "🚘",
        "merci": "🫶",
        "merco": "🚘",
        "merde": "🤬",
        "mere": "👩‍👦",
        "merksem": "🇧🇪",
        "mers": "🌊",
        "merzouga": "🇲🇦",
        "messen": "🔪",
        "metro": "🚇",
        "metz": "🇫🇷",
        "meuf": "💕",
        "meufs": "💕",
        "meurs": "💀",
        "meurt": "💀",
        "meute": "🐺",
        "mexicaan": "🇲🇽",
        "mexicain": "🇲🇽",
        "mexicaine": "🇲🇽",
        "mexican": "🇲🇽",
        "mexico": "🇲🇽",
        "mexique": "🇲🇽",
        "mghrib": "🇲🇦",
        "mghribi": "🇲🇦",
        "miam": "🍔",
        "miami": "🌴",
        "mic": "🎤",
        "micro": "🎤",
        "micronesia": "🇫🇲",
        "micronesie": "🇫🇲",
        "micros": "🎤",
        "mid": "😐",
        "midnight": "🌙",
        "miel": "🍯",
        "mif": "👪",
        "mignonne": "😍",
        "milaan": "🇮🇹",
        "milan": "🇮🇹",
        "milano": "🇮🇹",
        "miljoen": "💰",
        "miljonair": "💰",
        "milliardaire": "💰",
        "milliards": "💰",
        "million": "💰",
        "millionaire": "💰",
        "millionnaire": "💰",
        "millions": "💰",
        "milwaukee": "🇺🇸",
        "mind": "🧠",
        "mindelo": "🇨🇻",
        "minguettes": "🇫🇷",
        "minneapolis": "🇺🇸",
        "minuit": "🌙",
        "mirail": "🇫🇷",
        "miroir": "🪞",
        "mirror": "🪞",
        "misrata": "🇱🇾",
        "miss": "💔",
        "missing": "💔",
        "mississippi": "🇺🇸",
        "mist": "🌫️",
        "mitard": "⛓️",
        "mitraillette": "🔫",
        "mixtape": "💿",
        "mma": "🥊",
        "mobiel": "📱",
        "mocro": "🇲🇦",
        "mocromafia": "🇲🇦",
        "mocros": "🇲🇦",
        "moe": "😴",
        "moeder": "👩‍👦",
        "moeders": "👩‍👦",
        "moeskroen": "🇧🇪",
        "mogadiscio": "🇸🇴",
        "mogadishu": "🇸🇴",
        "mohammedia": "🇲🇦",
        "moheli": "🇰🇲",
        "mokum": "🇳🇱",
        "moldavie": "🇲🇩",
        "moldova": "🇲🇩",
        "molenbeek": "🇧🇪",
        "molly": "💊",
        "mom": "👩‍👦",
        "mombasa": "🇰🇪",
        "mommy": "👩‍👦",
        "monaco": "🇲🇨",
        "monastir": "🇹🇳",
        "moncler": "👜",
        "mond": "👄",
        "monde": "🌍",
        "money": "💸",
        "mongolia": "🇲🇳",
        "mongolie": "🇲🇳",
        "monnaie": "💸",
        "montagne": "🏔️",
        "montagnes": "🏔️",
        "monte": "📈",
        "montego": "🇯🇲",
        "montenegro": "🇲🇪",
        "monter": "📈",
        "monterrey": "🇲🇽",
        "montpellier": "🇫🇷",
        "montre": "⌚",
        "montreal": "🇨🇦",
        "montres": "⌚",
        "montreuil": "🇫🇷",
        "montserrat": "🇲🇸",
        "mooi": "😍",
        "mooie": "😍",
        "moon": "🌙",
        "mopti": "🇲🇱",
        "morning": "🌅",
        "morocan": "🇲🇦",
        "moroccan": "🇲🇦",
        "morocco": "🇲🇦",
        "moroco": "🇲🇦",
        "moroni": "🇰🇲",
        "morrocan": "🇲🇦",
        "morroco": "🇲🇦",
        "mort": "💀",
        "morts": "💀",
        "moscou": "🇷🇺",
        "moscow": "🇷🇺",
        "moskee": "🕌",
        "moskou": "🇷🇺",
        "moskva": "🇷🇺",
        "mosque": "🕌",
        "mosquee": "🕌",
        "mossoul": "🇮🇶",
        "mostaganem": "🇩🇿",
        "mostar": "🇧🇦",
        "mosul": "🇮🇶",
        "mother": "👩‍👦",
        "motherfucker": "🤬",
        "mothers": "👩‍👦",
        "moto": "🏍️",
        "motos": "🏍️",
        "moula": "💰",
        "moulaga": "💸",
        "mountain": "🏔️",
        "mountains": "🏔️",
        "mourir": "💀",
        "mourrai": "💀",
        "mouscron": "🇧🇪",
        "mouth": "👄",
        "move": "🕺",
        "moves": "🕺",
        "moving": "🕺",
        "mozambique": "🇲🇿",
        "msila": "🇩🇿",
        "mtl": "🇨🇦",
        "mula": "💸",
        "mulhouse": "🇫🇷",
        "mumbai": "🇮🇳",
        "munchen": "🇩🇪",
        "munich": "🇩🇪",
        "murcia": "🇪🇸",
        "murcie": "🇪🇸",
        "muscle": "💪",
        "muscles": "💪",
        "muscu": "💪",
        "music": "🎵",
        "musique": "🎵",
        "musiques": "🎵",
        "mutsamudu": "🇰🇲",
        "muziek": "🎵",
        "mwah": "😘",
        "mykonos": "🇬🇷",
        "mylove": "❤️",
        "mytho": "🤥",
        "mythomane": "🤥",
        "mythos": "🤥",
        "nabeul": "🇹🇳",
        "nablus": "🇵🇸",
        "nacht": "🌙",
        "nachten": "🌙",
        "nador": "🇲🇦",
        "naija": "🇳🇬",
        "nairobi": "🇰🇪",
        "namibia": "🇳🇦",
        "namibie": "🇳🇦",
        "namur": "🇧🇪",
        "nantais": "🇫🇷",
        "nanterre": "🇫🇷",
        "nantes": "🇫🇷",
        "napels": "🇮🇹",
        "naples": "🇮🇹",
        "naplouse": "🇵🇸",
        "napoli": "🇮🇹",
        "nashville": "🇺🇸",
        "naughty": "😈",
        "nauru": "🇳🇷",
        "nba": "🏀",
        "ndjamena": "🇹🇩",
        "nederland": "🇳🇱",
        "nederlander": "🇳🇱",
        "nederlanders": "🇳🇱",
        "neerlandais": "🇳🇱",
        "neerlandaise": "🇳🇱",
        "negril": "🇯🇲",
        "neige": "❄️",
        "neiges": "❄️",
        "neozelandais": "🇳🇿",
        "neozelandaise": "🇳🇿",
        "nepal": "🇳🇵",
        "nerves": "😰",
        "nerveus": "😰",
        "nerveux": "😤",
        "netflix": "📺",
        "netherlands": "🇳🇱",
        "neuhof": "🇫🇷",
        "neurenberg": "🇩🇪",
        "newyork": "🗽",
        "ngaoundere": "🇨🇲",
        "ngazidja": "🇰🇲",
        "niamey": "🇳🇪",
        "nicaragua": "🇳🇮",
        "nicois": "🇫🇷",
        "nicoise": "🇫🇷",
        "nieuwcaledonie": "🇳🇨",
        "nieuwzeeland": "🇳🇿",
        "niffo": "🤝",
        "niger": "🇳🇪",
        "nigeria": "🇳🇬",
        "nigeriaan": "🇳🇬",
        "nigerian": "🇳🇬",
        "nigeriane": "🇳🇬",
        "night": "🌙",
        "nightclub": "🪩",
        "nightmare": "😱",
        "nights": "🌙",
        "nijmegen": "🇳🇱",
        "nijvel": "🇧🇪",
        "nike": "👟",
        "nimes": "🇫🇷",
        "nique": "🖕",
        "niquer": "🖕",
        "niquez": "🖕",
        "niue": "🇳🇺",
        "nivelles": "🇧🇪",
        "nkongsamba": "🇨🇲",
        "noel": "🎄",
        "nola": "🇺🇸",
        "noordkorea": "🇰🇵",
        "noordmacedonie": "🇲🇰",
        "noorwegen": "🇳🇴",
        "nordcoreen": "🇰🇵",
        "nordcoreenne": "🇰🇵",
        "norvege": "🇳🇴",
        "norvegien": "🇳🇴",
        "norvegienne": "🇳🇴",
        "norway": "🇳🇴",
        "norwegian": "🇳🇴",
        "nostalgia": "🔙",
        "nostalgie": "🔙",
        "nottingham": "🇬🇧",
        "nouadhibou": "🇲🇷",
        "nouakchott": "🇲🇷",
        "nouvellecaledonie": "🇳🇨",
        "nouvellezelande": "🇳🇿",
        "ntm": "🤬",
        "nuit": "🌙",
        "nuits": "🌙",
        "numero": "🥇",
        "nummer": "🎵",
        "nummers": "🎵",
        "nuremberg": "🇩🇪",
        "nyc": "🗽",
        "nzerekore": "🇬🇳",
        "oakland": "🇺🇸",
        "objectif": "🎯",
        "objectifs": "🎯",
        "ocean": "🌊",
        "oceans": "🌊",
        "ochtend": "🌅",
        "ochtends": "🌅",
        "odessa": "🇺🇦",
        "oeganda": "🇺🇬",
        "oeil": "👀",
        "oeils": "👀",
        "oekraiener": "🇺🇦",
        "oekraine": "🇺🇦",
        "oezbekistan": "🇺🇿",
        "ogen": "👀",
        "ohio": "🇺🇸",
        "oinj": "🌿",
        "oiseau": "🐦",
        "oiseaux": "🐦",
        "okkie": "📱",
        "oklm": "😎",
        "ollo": "🎉",
        "oma": "👴",
        "oman": "🇴🇲",
        "omhoog": "📈",
        "omra": "🕋",
        "ong": "💯",
        "onitsha": "🇳🇬",
        "onweer": "🌧️",
        "oog": "👀",
        "oorlog": "⚔️",
        "oostende": "🇧🇪",
        "oostenrijk": "🇦🇹",
        "oostenrijker": "🇦🇹",
        "oosttimor": "🇹🇱",
        "opa": "👴",
        "opname": "🎙️",
        "opp": "⚔️",
        "opps": "⚔️",
        "orage": "🌧️",
        "orages": "🌧️",
        "oran": "🇩🇿",
        "oranjestad": "🇦🇼",
        "orly": "🇫🇷",
        "os": "🦴",
        "osaka": "🇯🇵",
        "osdorp": "🇳🇱",
        "osef": "🤷",
        "oseille": "💰",
        "osso": "🏠",
        "ostend": "🇧🇪",
        "ostende": "🇧🇪",
        "ottawa": "🇨🇦",
        "ouaga": "🇧🇫",
        "ouagadougou": "🇧🇫",
        "ouargla": "🇩🇿",
        "ouarzazate": "🇲🇦",
        "oudergem": "🇧🇪",
        "ouesso": "🇨🇬",
        "ouf": "🤯",
        "ouganda": "🇺🇬",
        "oujda": "🇲🇦",
        "outfit": "👕",
        "ouzbekistan": "🇺🇿",
        "owerri": "🇳🇬",
        "paard": "🐎",
        "paarden": "🐎",
        "pack": "🐺",
        "paix": "🕊️",
        "pakistan": "🇵🇰",
        "pakistanais": "🇵🇰",
        "pakistanaise": "🇵🇰",
        "pakistani": "🇵🇰",
        "palace": "🏨",
        "palaos": "🇵🇼",
        "palau": "🇵🇼",
        "palerme": "🇮🇹",
        "palermo": "🇮🇹",
        "palestijn": "🇵🇸",
        "palestinian": "🇵🇸",
        "palestinien": "🇵🇸",
        "palestinienne": "🇵🇸",
        "palmier": "🌴",
        "palmiers": "🌴",
        "panama": "🇵🇦",
        "paname": "🗼",
        "panic": "😰",
        "panique": "😰",
        "papa": "👨",
        "paparazzi": "📸",
        "paper": "💸",
        "papillon": "🦋",
        "papillons": "🦋",
        "papoeanieuwguinea": "🇵🇬",
        "papouasienouvelleguinee": "🇵🇬",
        "paradis": "😇",
        "paradise": "😇",
        "paraguay": "🇵🇾",
        "paramaribo": "🇸🇷",
        "pardon": "🥺",
        "pari": "🎰",
        "paris": "🗼",
        "parisien": "🗼",
        "parisienne": "🗼",
        "paroles": "🎤",
        "parties": "🎉",
        "party": "🎉",
        "partys": "🎉",
        "passion": "❤️",
        "patek": "⌚",
        "patron": "👑",
        "patrons": "👑",
        "patta": "👟",
        "pattas": "👟",
        "paye": "💸",
        "paysbas": "🇳🇱",
        "peace": "🕊️",
        "peach": "🍑",
        "pecho": "😘",
        "peckham": "🇬🇧",
        "pegels": "💸",
        "pekin": "🇨🇳",
        "peking": "🇨🇳",
        "peng": "😍",
        "pense": "🧠",
        "pensee": "🧠",
        "pensees": "🧠",
        "penser": "🧠",
        "penses": "🧠",
        "penthouse": "🏨",
        "perc": "💊",
        "percocet": "💊",
        "percs": "💊",
        "pere": "👨",
        "perou": "🇵🇪",
        "perpignan": "🇫🇷",
        "peru": "🇵🇪",
        "peruvian": "🇵🇪",
        "peruvien": "🇵🇪",
        "peruvienne": "🇵🇪",
        "pesos": "💸",
        "petionville": "🇭🇹",
        "peufra": "🔥",
        "peur": "😱",
        "peurs": "😱",
        "philadelphia": "🇺🇸",
        "philippin": "🇵🇭",
        "philippine": "🇵🇭",
        "philippines": "🇵🇭",
        "philly": "🇺🇸",
        "phoceen": "⚓",
        "phoceenne": "⚓",
        "phone": "📱",
        "phones": "📱",
        "photo": "📸",
        "photos": "📸",
        "phuket": "🇹🇭",
        "piano": "🎹",
        "pic": "📸",
        "pics": "📸",
        "picture": "📸",
        "pictures": "📸",
        "pied": "🦶",
        "pieds": "🦶",
        "pierrefitte": "🇫🇷",
        "piguet": "⌚",
        "pijn": "🩹",
        "pikine": "🇸🇳",
        "pill": "💊",
        "pills": "💊",
        "pilon": "🌿",
        "pilons": "🌿",
        "pinpas": "💳",
        "pinte": "🍺",
        "pionce": "😴",
        "pioncer": "😴",
        "pisa": "🇮🇹",
        "pise": "🇮🇹",
        "pissed": "😤",
        "pistolet": "🔫",
        "pitcairneilanden": "🇵🇳",
        "pittsburgh": "🇺🇸",
        "pizza": "🍕",
        "pizzas": "🍕",
        "placard": "⛓️",
        "plage": "🏖️",
        "plages": "🏖️",
        "plait": "🥺",
        "plane": "✈️",
        "planes": "✈️",
        "planet": "🌍",
        "planete": "🌍",
        "platine": "💿",
        "platines": "💿",
        "platinum": "📀",
        "playlist": "🎧",
        "playstation": "🎮",
        "please": "🥺",
        "pleurais": "😭",
        "pleurait": "😭",
        "pleure": "😭",
        "pleurent": "😭",
        "pleurer": "😭",
        "pleures": "😭",
        "pleurs": "😭",
        "pleut": "🌧️",
        "pleuvoir": "🌧️",
        "plovdiv": "🇧🇬",
        "pls": "🥺",
        "plug": "🔌",
        "pluie": "🌧️",
        "pluvieux": "🌧️",
        "poen": "💸",
        "poep": "💩",
        "poes": "🐱",
        "pognon": "💸",
        "pointeapitre": "🇬🇵",
        "pointenoire": "🇨🇬",
        "poitiers": "🇫🇷",
        "poker": "🎰",
        "poland": "🇵🇱",
        "polen": "🇵🇱",
        "police": "🚨",
        "policier": "🚨",
        "policiers": "🚨",
        "polish": "🇵🇱",
        "politie": "🚨",
        "pologne": "🇵🇱",
        "polonais": "🇵🇱",
        "polonaise": "🇵🇱",
        "pookie": "🥰",
        "popo": "🚨",
        "porsche": "🏎️",
        "portable": "📱",
        "portauprince": "🇭🇹",
        "portgentil": "🇬🇦",
        "portmore": "🇯🇲",
        "porto": "🇵🇹",
        "portonovo": "🇧🇯",
        "portugais": "🇵🇹",
        "portugaise": "🇵🇹",
        "portugal": "🇵🇹",
        "portugees": "🇵🇹",
        "portuguese": "🇵🇹",
        "pote": "🤝",
        "potes": "🤝",
        "poto": "🤝",
        "potopoto": "🇨🇬",
        "potos": "🤝",
        "poucave": "🐀",
        "poucaves": "🐀",
        "poukave": "🐀",
        "poulet": "🍗",
        "pourquoi": "🤔",
        "pow": "💥",
        "power": "💪",
        "prada": "👜",
        "pray": "🙏",
        "prayer": "🙏",
        "prayers": "🙏",
        "praying": "🙏",
        "pretoria": "🇿🇦",
        "pretty": "😍",
        "prie": "🙏",
        "prier": "🙏",
        "priere": "🙏",
        "prieres": "🙏",
        "printemps": "🌸",
        "prishtina": "🇽🇰",
        "prison": "⛓️",
        "pristina": "🇽🇰",
        "privejet": "✈️",
        "prizren": "🇽🇰",
        "proces": "⚖️",
        "profit": "🤑",
        "profits": "🤑",
        "promesse": "🤞",
        "promesses": "🤞",
        "promise": "🤞",
        "promised": "🤞",
        "proost": "🥂",
        "ps4": "🎮",
        "ps5": "🎮",
        "psg": "⚽",
        "ptdr": "😂",
        "puissance": "💪",
        "puma": "👟",
        "punch": "👊",
        "punches": "👊",
        "puntacana": "🇩🇴",
        "purmerend": "🇳🇱",
        "putain": "🤬",
        "pute": "🤬",
        "puteaux": "🇫🇷",
        "qatar": "🇶🇦",
        "qatari": "🇶🇦",
        "quad": "🏍️",
        "quartier": "🏙️",
        "quartiers": "🏙️",
        "quebec": "🇨🇦",
        "queen": "👑",
        "queens": "👑",
        "question": "🤔",
        "questions": "🤔",
        "quiero": "❤️",
        "quitte": "💔",
        "quittee": "💔",
        "quitter": "💔",
        "quran": "📖",
        "racing": "🏎️",
        "rack": "💸",
        "racks": "💸",
        "rafale": "🔫",
        "rage": "😤",
        "rager": "😤",
        "rageuse": "😤",
        "rageux": "😤",
        "raging": "😤",
        "rain": "🌧️",
        "rainbow": "🌈",
        "raining": "🌧️",
        "rainy": "🌧️",
        "ramadan": "🌙",
        "ramallah": "🇵🇸",
        "ran": "🏃",
        "rap": "🎤",
        "rappe": "🎤",
        "rapper": "🎤",
        "rappeur": "🎤",
        "rappeurs": "🎤",
        "rat": "🐀",
        "rats": "🐀",
        "razend": "😤",
        "rdc": "🇨🇩",
        "realest": "💯",
        "rechtbank": "⚖️",
        "rechter": "⚖️",
        "recife": "🇧🇷",
        "record": "🎙️",
        "recording": "🎙️",
        "reflechis": "🤔",
        "reflection": "🪞",
        "reflet": "🪞",
        "refrain": "🎙️",
        "refrains": "🎶",
        "regen": "🌧️",
        "regenboog": "🌈",
        "regenen": "🌧️",
        "regent": "🌧️",
        "reims": "🇫🇷",
        "reine": "👑",
        "reines": "👑",
        "relatie": "💕",
        "relation": "💕",
        "relationship": "💕",
        "relizane": "🇩🇿",
        "relou": "🙄",
        "ren": "🏃",
        "rennen": "🏃",
        "rennes": "🇫🇷",
        "requin": "👟",
        "requins": "👟",
        "respect": "🫶",
        "respecte": "🫶",
        "reuf": "🤝",
        "reufs": "🤝",
        "reussi": "📈",
        "reussir": "📈",
        "reussite": "📈",
        "reve": "💤",
        "reves": "💤",
        "rhum": "🥃",
        "rich": "💰",
        "riche": "💰",
        "richer": "💰",
        "riches": "💰",
        "richesse": "💰",
        "ride": "🚘",
        "riding": "🚘",
        "rigole": "😂",
        "rigoler": "😂",
        "rijk": "💰",
        "rijker": "💰",
        "ring": "💍",
        "rings": "💍",
        "riodejaneiro": "🇧🇷",
        "rip": "⚰️",
        "rire": "😂",
        "rires": "😂",
        "rise": "📈",
        "rising": "📈",
        "riyad": "🇸🇦",
        "riyadh": "🇸🇦",
        "rizz": "😏",
        "rizzler": "😏",
        "rock": "🎸",
        "rocket": "🚀",
        "rocks": "💎",
        "roemeen": "🇷🇴",
        "roemenie": "🇷🇴",
        "roeselare": "🇧🇪",
        "roi": "👑",
        "rois": "👑",
        "roken": "💨",
        "rokers": "💨",
        "rolex": "⌚",
        "romance": "❤️",
        "romania": "🇷🇴",
        "romanian": "🇷🇴",
        "romantic": "❤️",
        "romantique": "❤️",
        "rome": "🇮🇹",
        "rook": "💨",
        "rookt": "💨",
        "room": "🏠",
        "roosendaal": "🇳🇱",
        "rose": "🌹",
        "roses": "🌹",
        "rosny": "🇫🇷",
        "rotterdam": "🇳🇱",
        "rotterdammer": "🇳🇱",
        "roubaix": "🇫🇷",
        "rouen": "🇫🇷",
        "roumain": "🇷🇴",
        "roumaine": "🇷🇴",
        "roumanie": "🇷🇴",
        "royaumeuni": "🇬🇧",
        "rue": "🏙️",
        "rues": "🏙️",
        "rufisque": "🇸🇳",
        "ruimte": "🚀",
        "rum": "🥃",
        "run": "🏃",
        "runner": "🏃",
        "running": "🏃",
        "rupture": "💔",
        "rus": "🇷🇺",
        "rusland": "🇷🇺",
        "russe": "🇷🇺",
        "russia": "🇷🇺",
        "russian": "🇷🇺",
        "russie": "🇷🇺",
        "ruzie": "👊",
        "rwanda": "🇷🇼",
        "sacramento": "🇺🇸",
        "sad": "😭",
        "sadness": "😭",
        "sah": "💯",
        "sahbi": "🤝",
        "saigne": "🩸",
        "saigner": "🩸",
        "saigon": "🇻🇳",
        "saint": "😇",
        "saintbarthelemy": "🇧🇱",
        "saintchristopheetnieves": "🇰🇳",
        "sainte": "😇",
        "saintehelene": "🇸🇭",
        "saintelucie": "🇱🇨",
        "saintetienne": "🇫🇷",
        "saintjosse": "🇧🇪",
        "saintmarin": "🇸🇲",
        "saintmartin": "🇲🇫",
        "saintpaul": "🇷🇪",
        "saintpierreetmiquelon": "🇵🇲",
        "salaire": "💸",
        "salary": "💸",
        "salomonseilanden": "🇸🇧",
        "salope": "🤬",
        "salsa": "💃",
        "salty": "🧂",
        "salvador": "🇸🇻",
        "salzbourg": "🇦🇹",
        "salzburg": "🇦🇹",
        "samen": "💕",
        "samoa": "🇼🇸",
        "sanglant": "🩸",
        "sanglots": "😭",
        "sanjuan": "🇵🇷",
        "sante": "🥂",
        "santodomingo": "🇩🇴",
        "santorin": "🇬🇷",
        "santorini": "🇬🇷",
        "saoediarabie": "🇸🇦",
        "saoudien": "🇸🇦",
        "saoudienne": "🇸🇦",
        "saoul": "🥃",
        "saoule": "🙄",
        "sap": "🧃",
        "sape": "👕",
        "sapee": "👕",
        "sapes": "👕",
        "sapin": "🎄",
        "saragosse": "🇪🇸",
        "sarajevo": "🇧🇦",
        "sarcelles": "🇫🇷",
        "sardaigne": "🇮🇹",
        "sardinia": "🇮🇹",
        "sardinie": "🇮🇹",
        "satan": "😈",
        "saturday": "📅",
        "sauce": "😎",
        "saudi": "🇸🇦",
        "scared": "😱",
        "schaamte": "😳",
        "schaarbeek": "🇧🇪",
        "schaerbeek": "🇧🇪",
        "schat": "❤️",
        "schatje": "❤️",
        "scheveningen": "🇳🇱",
        "schiedam": "🇳🇱",
        "schieten": "🔫",
        "schmitt": "🚨",
        "schoenen": "👟",
        "school": "🏫",
        "schools": "🏫",
        "scoot": "🏍️",
        "scooter": "🏍️",
        "scoro": "🏫",
        "scotoe": "🚨",
        "sea": "🌊",
        "seas": "🌊",
        "seattle": "🇺🇸",
        "secret": "🤫",
        "secrets": "🤫",
        "seduire": "😏",
        "segou": "🇲🇱",
        "selfie": "📸",
        "senegal": "🇸🇳",
        "senegalais": "🇸🇳",
        "senegalaise": "🇸🇳",
        "senegalese": "🇸🇳",
        "seoul": "🇰🇷",
        "seraing": "🇧🇪",
        "serbe": "🇷🇸",
        "serbia": "🇷🇸",
        "serbian": "🇷🇸",
        "serbie": "🇷🇸",
        "serpent": "🐍",
        "serpents": "🐍",
        "servie": "🇷🇸",
        "servier": "🇷🇸",
        "setif": "🇩🇿",
        "settat": "🇲🇦",
        "seul": "🥀",
        "seum": "😤",
        "sevilla": "🇪🇸",
        "seville": "🇪🇸",
        "sevran": "🇫🇷",
        "seychellen": "🇸🇨",
        "seychelles": "🇸🇨",
        "sfax": "🇹🇳",
        "shades": "🕶️",
        "shake": "🕺",
        "shame": "😳",
        "shanghai": "🇨🇳",
        "shank": "🔪",
        "sharjah": "🇦🇪",
        "shark": "🦈",
        "sharks": "🦈",
        "shawty": "😍",
        "sheesh": "🥶",
        "sheets": "🛏️",
        "sheffield": "🇬🇧",
        "sheitan": "😈",
        "shh": "🤫",
        "shisha": "💨",
        "shit": "🤬",
        "shoot": "🔫",
        "shooter": "🔫",
        "shooting": "🔫",
        "shqip": "🇦🇱",
        "shqiperi": "🇦🇱",
        "shy": "😳",
        "sicile": "🇮🇹",
        "sicilie": "🇮🇹",
        "sicily": "🇮🇹",
        "sick": "🤒",
        "sigaret": "🚬",
        "sigaretten": "🚬",
        "siguiri": "🇬🇳",
        "sikasso": "🇲🇱",
        "sil": "🥺",
        "silence": "🤫",
        "sinaloa": "🇲🇽",
        "sing": "🎤",
        "singapore": "🇸🇬",
        "singapour": "🇸🇬",
        "singer": "🎤",
        "singing": "🎤",
        "sinjoor": "🇧🇪",
        "sinthelena": "🇸🇭",
        "sintjoost": "🇧🇪",
        "sintmaarten": "🇸🇽",
        "sintniklaas": "🇧🇪",
        "sirene": "🚨",
        "sirenes": "🚨",
        "sirens": "🚨",
        "sittard": "🇳🇱",
        "skeng": "🔪",
        "skiemen": "👀",
        "skikda": "🇩🇿",
        "skimask": "🥷",
        "skopje": "🇲🇰",
        "skull": "💀",
        "skunk": "🌿",
        "slaap": "😴",
        "slangen": "🐍",
        "slapen": "💤",
        "slaps": "🔥",
        "slay": "💅",
        "slayed": "💅",
        "slaying": "💅",
        "slays": "💅",
        "slecht": "😈",
        "sleep": "💤",
        "sleeping": "😴",
        "sleepy": "😴",
        "sleutel": "🔑",
        "sleutels": "🗝️",
        "slotervaart": "🇳🇱",
        "slovakia": "🇸🇰",
        "slovaquie": "🇸🇰",
        "slovenia": "🇸🇮",
        "slovenie": "🇸🇮",
        "slowakije": "🇸🇰",
        "smeris": "🚨",
        "smile": "😊",
        "smiling": "😊",
        "smoke": "💨",
        "smoked": "💨",
        "smoker": "💨",
        "smoking": "💨",
        "smooth": "😏",
        "snake": "🐍",
        "snakes": "🐍",
        "snap": "📸",
        "snapchat": "📱",
        "sneakers": "👟",
        "sneeuw": "❄️",
        "snel": "🏎️",
        "snitch": "🐀",
        "snitches": "🐀",
        "snitching": "🐀",
        "snoep": "🍬",
        "snow": "❄️",
        "soccer": "⚽",
        "soedan": "🇸🇩",
        "soir": "🌙",
        "soiree": "🌙",
        "soleil": "☀️",
        "soleils": "☀️",
        "solitude": "💔",
        "solo": "🥀",
        "somali": "🇸🇴",
        "somalia": "🇸🇴",
        "somalian": "🇸🇴",
        "somalie": "🇸🇴",
        "somalien": "🇸🇴",
        "somalienne": "🇸🇴",
        "somber": "😢",
        "sombre": "🖤",
        "sommet": "📈",
        "song": "🎵",
        "songs": "🎵",
        "sorrow": "😭",
        "sorry": "🥺",
        "soudan": "🇸🇩",
        "soulant": "🙄",
        "soumsoum": "🤫",
        "sound": "🎶",
        "sourire": "😊",
        "souris": "😊",
        "sousse": "🇹🇳",
        "southafrican": "🇿🇦",
        "southampton": "🇬🇧",
        "souvenir": "🔙",
        "souvenirs": "🔙",
        "soweto": "🇿🇦",
        "spaans": "🇪🇸",
        "space": "🚀",
        "spain": "🇪🇸",
        "spanish": "🇪🇸",
        "spanjaard": "🇪🇸",
        "spanje": "🇪🇸",
        "speed": "🏎️",
        "spel": "🎮",
        "spiegel": "🪞",
        "spliff": "🌿",
        "spook": "👻",
        "sprite": "🥤",
        "squad": "🤝",
        "srab": "🤝",
        "stack": "💸",
        "stacks": "💸",
        "stad": "🏙️",
        "stamboul": "🇹🇷",
        "star": "⭐",
        "starfoullah": "🙏",
        "starlight": "⭐",
        "starry": "⭐",
        "stars": "⭐",
        "steden": "🏙️",
        "ster": "⭐",
        "sterk": "💪",
        "sterker": "💪",
        "sterren": "⭐",
        "sterretje": "⭐",
        "sterven": "💀",
        "stil": "🤫",
        "stockholm": "🇸🇪",
        "storm": "🌧️",
        "storms": "🌧️",
        "stp": "🥺",
        "straat": "🏙️",
        "strand": "🏖️",
        "strap": "🔫",
        "straps": "🔫",
        "strasbourg": "🇫🇷",
        "straten": "🏙️",
        "street": "🏙️",
        "streets": "🏙️",
        "strength": "💪",
        "stress": "😰",
        "stresse": "😰",
        "stresser": "😰",
        "strijd": "⚔️",
        "strong": "💪",
        "stronger": "💪",
        "strongest": "💪",
        "stront": "💩",
        "studio": "🎙️",
        "studios": "🎙️",
        "stuttgart": "🇩🇪",
        "style": "😎",
        "subhanallah": "🙏",
        "sublime": "😍",
        "succes": "📈",
        "success": "📈",
        "successful": "📈",
        "sucre": "🍯",
        "sudafricain": "🇿🇦",
        "sudafricaine": "🇿🇦",
        "sudan": "🇸🇩",
        "suede": "🇸🇪",
        "suedois": "🇸🇪",
        "suedoise": "🇸🇪",
        "sueur": "🥵",
        "sugar": "🍯",
        "suiker": "🍯",
        "suisse": "🇨🇭",
        "summer": "☀️",
        "sun": "☀️",
        "sunglasses": "🕶️",
        "sunlight": "☀️",
        "sunny": "☀️",
        "sunrise": "🌅",
        "sunset": "🌇",
        "sunshine": "☀️",
        "superstar": "🌟",
        "suriname": "🇸🇷",
        "sus": "🤨",
        "sushi": "🍣",
        "sushis": "🍣",
        "suspicious": "🤨",
        "sussy": "🤨",
        "svp": "🥺",
        "swa": "🤝",
        "swag": "😎",
        "sweat": "🥵",
        "sweating": "🥵",
        "sweden": "🇸🇪",
        "swedish": "🇸🇪",
        "sweet": "🍯",
        "swiss": "🇨🇭",
        "switzerland": "🇨🇭",
        "syria": "🇸🇾",
        "syrian": "🇸🇾",
        "syrie": "🇸🇾",
        "syrien": "🇸🇾",
        "syrienne": "🇸🇾",
        "syrier": "🇸🇾",
        "taart": "🎂",
        "tabak": "🚬",
        "tabakka": "🚬",
        "tacos": "🌮",
        "tadjikistan": "🇹🇯",
        "tadzjikistan": "🇹🇯",
        "taff": "💼",
        "taffe": "💼",
        "taffer": "💼",
        "taiwan": "🇹🇼",
        "tajikistan": "🇹🇯",
        "takoradi": "🇬🇭",
        "talons": "👠",
        "tamanrasset": "🇩🇿",
        "tamatave": "🇲🇬",
        "tambacounda": "🇸🇳",
        "tampa": "🇺🇸",
        "tanger": "🇲🇦",
        "tangier": "🇲🇦",
        "tangiers": "🇲🇦",
        "tanzania": "🇹🇿",
        "tanzanie": "🇹🇿",
        "taourirt": "🇲🇦",
        "target": "🎯",
        "targets": "🎯",
        "taroudant": "🇲🇦",
        "tataouine": "🇹🇳",
        "taule": "⛓️",
        "taxi": "🚕",
        "taz": "💊",
        "tchad": "🇹🇩",
        "tchequie": "🇨🇿",
        "tea": "☕",
        "team": "🤝",
        "tear": "😭",
        "tears": "😭",
        "teci": "🏙️",
        "teheran": "🇮🇷",
        "tehran": "🇮🇷",
        "teille": "🍾",
        "teilles": "🍾",
        "teksten": "🎤",
        "tele": "📺",
        "telephone": "📱",
        "telephones": "📱",
        "televisie": "📺",
        "television": "📺",
        "temara": "🇲🇦",
        "tempest": "⛈️",
        "tempete": "⛈️",
        "tenerife": "🇪🇸",
        "tequila": "🥃",
        "tering": "🤬",
        "terre": "🌍",
        "tesla": "🚘",
        "tete": "🧠",
        "tetes": "🧠",
        "tetouan": "🇲🇦",
        "tetuan": "🇲🇦",
        "teuchi": "🌿",
        "texas": "🇺🇸",
        "thai": "🇹🇭",
        "thailand": "🇹🇭",
        "thailandais": "🇹🇭",
        "thailandaise": "🇹🇭",
        "thailande": "🇹🇭",
        "thank": "🫶",
        "thanks": "🫶",
        "thessaloniki": "🇬🇷",
        "thessalonique": "🇬🇷",
        "thies": "🇸🇳",
        "think": "🤔",
        "thinking": "🤔",
        "thought": "🤔",
        "thoughts": "🧠",
        "throne": "👑",
        "thuis": "🏠",
        "thunder": "⛈️",
        "thune": "💸",
        "thunes": "💸",
        "tiaret": "🇩🇿",
        "tiek": "🏙️",
        "tieks": "🏙️",
        "tiger": "🐅",
        "tigers": "🐅",
        "tigre": "🐅",
        "tijger": "🐅",
        "tijuana": "🇲🇽",
        "tiktok": "📱",
        "tilburg": "🇳🇱",
        "timbuktu": "🇲🇱",
        "timide": "😳",
        "timisoara": "🇷🇴",
        "timorleste": "🇹🇱",
        "tinghir": "🇲🇦",
        "tipaza": "🇩🇿",
        "tipsy": "🥃",
        "tirana": "🇦🇱",
        "tired": "😴",
        "tirer": "🔫",
        "tirs": "🔫",
        "tise": "🥃",
        "tiser": "🥃",
        "tiziouzou": "🇩🇿",
        "tiznit": "🇲🇦",
        "tlemcen": "🇩🇿",
        "tmax": "🏍️",
        "tn": "👟",
        "toamasina": "🇲🇬",
        "toast": "🥂",
        "tocard": "🤡",
        "tocards": "🤡",
        "tof": "😎",
        "together": "💕",
        "togo": "🇹🇬",
        "togolais": "🇹🇬",
        "togolaise": "🇹🇬",
        "tokelau": "🇹🇰",
        "tokyo": "🇯🇵",
        "tombes": "⚰️",
        "tombouctou": "🇲🇱",
        "tong": "👄",
        "tonga": "🇹🇴",
        "tongue": "👄",
        "tonight": "🌙",
        "tonnerre": "⛈️",
        "torcy": "🇫🇷",
        "torino": "🇮🇹",
        "toronto": "🇨🇦",
        "tottenham": "🇬🇧",
        "touba": "🇸🇳",
        "toulon": "🇫🇷",
        "toulousain": "🇫🇷",
        "toulousaine": "🇫🇷",
        "toulouse": "🇫🇷",
        "tounes": "🇹🇳",
        "tounsi": "🇹🇳",
        "tounsia": "🇹🇳",
        "tourcoing": "🇫🇷",
        "tournai": "🇧🇪",
        "tozeur": "🇹🇳",
        "traan": "😭",
        "trabzon": "🇹🇷",
        "track": "🎵",
        "tracks": "🎵",
        "trahi": "💔",
        "trahie": "💔",
        "trahison": "💔",
        "traitre": "🐍",
        "traitres": "🐍",
        "tranen": "😭",
        "tranquillou": "😎",
        "transpire": "🥵",
        "trap": "🏚️",
        "traphouse": "🏚️",
        "trappes": "🇫🇷",
        "travail": "💼",
        "travaille": "💼",
        "travailler": "💼",
        "travel": "✈️",
        "tree": "🌳",
        "trees": "🌳",
        "treichville": "🇨🇮",
        "trein": "🚆",
        "trenchtown": "🇯🇲",
        "tribunal": "⚖️",
        "triniteettobago": "🇹🇹",
        "triste": "😭",
        "tristes": "😭",
        "tristesse": "😭",
        "trommel": "🥁",
        "trone": "👑",
        "troon": "👑",
        "trophee": "🏆",
        "trophy": "🏆",
        "tropic": "🌴",
        "tropical": "🌴",
        "trouw": "🫡",
        "trouwen": "💍",
        "truth": "💯",
        "tsjaad": "🇹🇩",
        "tsjechie": "🇨🇿",
        "tube": "🔥",
        "tubes": "🔥",
        "tue": "💀",
        "tuer": "💀",
        "tues": "💀",
        "tuga": "🇵🇹",
        "tune": "💸",
        "tunesie": "🇹🇳",
        "tunesier": "🇹🇳",
        "tunesische": "🇹🇳",
        "tunis": "🇹🇳",
        "tunisia": "🇹🇳",
        "tunisian": "🇹🇳",
        "tunisie": "🇹🇳",
        "tunisien": "🇹🇳",
        "tunisienne": "🇹🇳",
        "turc": "🇹🇷",
        "turijn": "🇮🇹",
        "turin": "🇮🇹",
        "turk": "🇹🇷",
        "turken": "🇹🇷",
        "turkije": "🇹🇷",
        "turkish": "🇹🇷",
        "turkiye": "🇹🇷",
        "turkmenistan": "🇹🇲",
        "turnhout": "🇧🇪",
        "turque": "🇹🇷",
        "turquie": "🇹🇷",
        "tuvalu": "🇹🇻",
        "tv": "📺",
        "tweakin": "🤪",
        "tweaking": "🤪",
        "twensa": "🇹🇳",
        "twerk": "🕺",
        "twerking": "🕺",
        "twitter": "📱",
        "uber": "🚕",
        "uccle": "🇧🇪",
        "ufc": "🥊",
        "uganda": "🇺🇬",
        "ukkel": "🇧🇪",
        "ukraine": "🇺🇦",
        "ukrainian": "🇺🇦",
        "ukrainien": "🇺🇦",
        "ukrainienne": "🇺🇦",
        "ulis": "🇫🇷",
        "umrah": "🕋",
        "univers": "🌌",
        "universe": "🌌",
        "upgrade": "📈",
        "uruguay": "🇺🇾",
        "usa": "🇺🇸",
        "utrecht": "🇳🇱",
        "uzbekistan": "🇺🇿",
        "uzi": "🔫",
        "vacances": "🏖️",
        "vacation": "✈️",
        "vader": "👨",
        "vagues": "🌊",
        "vakantie": "✈️",
        "valenciennes": "🇫🇷",
        "valentine": "❤️",
        "valid": "💯",
        "vanavond": "🌙",
        "vancouver": "🇨🇦",
        "vannacht": "🌙",
        "vanuatu": "🇻🇺",
        "vape": "💨",
        "varna": "🇧🇬",
        "varsovie": "🇵🇱",
        "vaticaanstad": "🇻🇦",
        "vatican": "🇻🇦",
        "vaticane": "🇻🇦",
        "vaulxenvelin": "🇫🇷",
        "vechten": "👊",
        "vegas": "🇺🇸",
        "velo": "🚲",
        "velos": "🚲",
        "vendredi": "📅",
        "vener": "😤",
        "venere": "😤",
        "venetie": "🇮🇹",
        "venezia": "🇮🇹",
        "venezuela": "🇻🇪",
        "venezuelan": "🇻🇪",
        "venezuelien": "🇻🇪",
        "venezuelienne": "🇻🇪",
        "venice": "🇮🇹",
        "venise": "🇮🇹",
        "venissieux": "🇫🇷",
        "venlo": "🇳🇱",
        "verdien": "🤑",
        "verdienen": "🤑",
        "verdomme": "🤬",
        "verdriet": "😭",
        "verdrietig": "😭",
        "verite": "💯",
        "verjaardag": "🎂",
        "verklikker": "🐀",
        "verlaten": "💔",
        "verlegen": "😳",
        "verliefd": "❤️",
        "vermoord": "💀",
        "verona": "🇮🇹",
        "verone": "🇮🇹",
        "verraad": "💔",
        "verraden": "💔",
        "versace": "👜",
        "verses": "🎶",
        "verviers": "🇧🇪",
        "vibe": "🎶",
        "vibes": "🎶",
        "vibing": "🎶",
        "victoire": "🏆",
        "victoires": "🏆",
        "video": "📺",
        "videos": "📺",
        "vienna": "🇦🇹",
        "vietnam": "🇻🇳",
        "vietnamese": "🇻🇳",
        "vietnamien": "🇻🇳",
        "vietnamienne": "🇻🇳",
        "vilain": "😈",
        "villa": "🏰",
        "ville": "🏙️",
        "villepinte": "🇫🇷",
        "villes": "🏙️",
        "villetaneuse": "🇫🇷",
        "villeurbanne": "🇫🇷",
        "vilvoorde": "🇧🇪",
        "vin": "🍷",
        "vinger": "✋",
        "vingers": "✋",
        "vins": "🍷",
        "vinyl": "💿",
        "visa": "💳",
        "vise": "🎯",
        "viser": "🎯",
        "vite": "🏎️",
        "vitesse": "🏎️",
        "vitry": "🇫🇷",
        "vlaardingen": "🇳🇱",
        "vlammen": "🔥",
        "vliegen": "🕊️",
        "vliegtuig": "✈️",
        "vlinder": "🦋",
        "vlinders": "🦋",
        "vlora": "🇦🇱",
        "vlucht": "🏃",
        "vodka": "🥃",
        "voet": "🦶",
        "voetbal": "⚽",
        "voeten": "🦶",
        "vogel": "🐦",
        "vogels": "🐦",
        "voiture": "🚗",
        "voitures": "🚘",
        "voyage": "✈️",
        "voyager": "✈️",
        "vraag": "🤔",
        "vrai": "💯",
        "vraie": "💯",
        "vrais": "💯",
        "vrede": "🕊️",
        "vriend": "💕",
        "vrienden": "🤝",
        "vriendin": "💕",
        "vrij": "🕊️",
        "vrolijk": "😊",
        "vrouw": "💕",
        "vuitton": "👜",
        "vuur": "🔥",
        "waarheid": "💯",
        "waarom": "🤔",
        "wagen": "🚘",
        "waggie": "🚘",
        "wagie": "🚘",
        "wagwan": "👋",
        "wahran": "🇩🇿",
        "wajo": "👋",
        "wallah": "💯",
        "wallisetfutuna": "🇼🇫",
        "wapen": "🔫",
        "wapens": "🔫",
        "war": "⚔️",
        "warri": "🇳🇬",
        "wars": "⚔️",
        "warsaw": "🇵🇱",
        "warschau": "🇵🇱",
        "water": "💧",
        "waterpijp": "💨",
        "watertje": "💧",
        "wave": "🌊",
        "waver": "🇧🇪",
        "waves": "🌊",
        "wavre": "🇧🇪",
        "wazemmes": "🇫🇷",
        "wealthy": "💰",
        "wedding": "💍",
        "weed": "🌿",
        "weep": "😭",
        "weeping": "😭",
        "wenen": "🇦🇹",
        "wereld": "🌍",
        "werk": "💼",
        "werken": "💼",
        "werkt": "💼",
        "whatsapp": "📱",
        "wheelie": "🏍️",
        "whip": "🚗",
        "whips": "🚘",
        "whiskey": "🥃",
        "whisky": "🥃",
        "why": "🤔",
        "wicked": "😈",
        "wiet": "🌿",
        "wife": "💕",
        "wifey": "💕",
        "wijk": "🏙️",
        "wijn": "🍷",
        "willemstad": "🇨🇼",
        "win": "🏆",
        "winnen": "🏆",
        "winner": "🏆",
        "winning": "🏆",
        "wins": "🏆",
        "winter": "❄️",
        "woedend": "😤",
        "woest": "😤",
        "wolf": "🐺",
        "wolla": "💯",
        "wollah": "💯",
        "woluwe": "🇧🇪",
        "wolven": "🐺",
        "wolverhampton": "🇬🇧",
        "wolves": "🐺",
        "won": "🏆",
        "work": "💼",
        "worked": "💼",
        "working": "💼",
        "world": "🌍",
        "wound": "🩹",
        "wounds": "🩹",
        "wout": "🚨",
        "wouten": "🚨",
        "wow": "😍",
        "wroclaw": "🇵🇱",
        "xan": "💊",
        "xanax": "💊",
        "xmas": "🎄",
        "xoxo": "😘",
        "xptdr": "😂",
        "yacht": "🛥️",
        "yachts": "🛥️",
        "yamaha": "🏍️",
        "yamoussoukro": "🇨🇮",
        "yaounde": "🇨🇲",
        "yayo": "❄️",
        "yeezy": "👟",
        "yeezys": "👟",
        "yemen": "🇾🇪",
        "yeux": "👀",
        "yomb": "😤",
        "yopougon": "🇨🇮",
        "youtube": "📺",
        "ypres": "🇧🇪",
        "zaandam": "🇳🇱",
        "zagora": "🇲🇦",
        "zagreb": "🇭🇷",
        "zaire": "🇨🇩",
        "zaken": "💼",
        "zambia": "🇿🇲",
        "zambie": "🇿🇲",
        "zanger": "🎤",
        "zangeres": "🎤",
        "zanzibar": "🇹🇿",
        "zaragoza": "🇪🇸",
        "zarbi": "🤨",
        "zarzis": "🇹🇳",
        "zaterdag": "📅",
        "zaventem": "🇧🇪",
        "zaza": "🌿",
        "zbeul": "🌪️",
        "zeb": "🌿",
        "zebi": "🌿",
        "zee": "🌊",
        "ziek": "🤒",
        "ziguinchor": "🇸🇳",
        "zimbabwe": "🇿🇼",
        "zing": "🎤",
        "zingen": "🎤",
        "zinneke": "🇧🇪",
        "zoen": "💋",
        "zoenen": "💋",
        "zoetermeer": "🇳🇱",
        "zomer": "☀️",
        "zon": "☀️",
        "zone": "🏙️",
        "zonnebril": "🕶️",
        "zonnetje": "☀️",
        "zonnig": "☀️",
        "zonsondergang": "🌇",
        "zonzon": "⛓️",
        "zouk": "💃",
        "zouz": "😍",
        "zuidafrika": "🇿🇦",
        "zuidkorea": "🇰🇷",
        "zuidsoedan": "🇸🇸",
        "zurich": "🇨🇭",
        "zwanze": "😂",
        "zweden": "🇸🇪",
        "zweed": "🇸🇪",
        "zweet": "🥵",
        "zweten": "🥵",
        "zwitser": "🇨🇭",
        "zwitserland": "🇨🇭",
        "zwolle": "🇳🇱"
    ]

    /// Mots très courants : seulement si la ligne n'a aucun mot plus fort.
    static let weak: [String: String] = [
        "adios": "👋",
        "altijd": "♾️",
        "always": "♾️",
        "attend": "⏳",
        "attendre": "⏳",
        "attends": "⏳",
        "avant": "🔙",
        "before": "🔙",
        "best": "🔝",
        "beste": "🔝",
        "bye": "👋",
        "ciao": "👋",
        "crowd": "👥",
        "dag": "📅",
        "dagen": "📅",
        "day": "📅",
        "days": "📅",
        "dire": "🗣️",
        "dis": "🗣️",
        "disent": "🗣️",
        "dit": "🗣️",
        "doei": "👋",
        "eerste": "🥇",
        "first": "🥇",
        "forever": "♾️",
        "fort": "💪",
        "forte": "💪",
        "forts": "💪",
        "foule": "👥",
        "gens": "👥",
        "hallo": "👋",
        "haut": "⬆️",
        "hello": "👋",
        "heure": "⏰",
        "heures": "⏳",
        "hey": "👋",
        "hi": "👋",
        "high": "⬆️",
        "higher": "⬆️",
        "highest": "⬆️",
        "hoger": "⬆️",
        "hoi": "👋",
        "hola": "👋",
        "hoog": "⬆️",
        "hours": "⏳",
        "jamais": "♾️",
        "jour": "📅",
        "journee": "📅",
        "jours": "📅",
        "keek": "👀",
        "kijk": "👀",
        "kijken": "👀",
        "leven": "🌱",
        "life": "🌱",
        "look": "👀",
        "looked": "👀",
        "looking": "👀",
        "lopen": "🚶",
        "marche": "🚶",
        "marcher": "🚶",
        "marches": "🚶",
        "meilleur": "🔝",
        "meilleure": "🔝",
        "meilleurs": "🔝",
        "mensen": "👥",
        "minute": "⏳",
        "minutes": "⏳",
        "never": "♾️",
        "nooit": "♾️",
        "old": "👴",
        "older": "👴",
        "oud": "👴",
        "ouder": "👴",
        "parle": "🗣️",
        "parlent": "🗣️",
        "parler": "🗣️",
        "parles": "🗣️",
        "people": "👥",
        "praat": "🗣️",
        "praten": "🗣️",
        "premier": "🥇",
        "premiere": "🥇",
        "real": "💯",
        "regard": "👀",
        "regardait": "👀",
        "regarde": "👀",
        "regarder": "👀",
        "regardes": "👀",
        "said": "🗣️",
        "salam": "👋",
        "salem": "👋",
        "salut": "👋",
        "saw": "👀",
        "say": "🗣️",
        "saying": "🗣️",
        "seconde": "⏳",
        "secondes": "⏳",
        "seconds": "⏳",
        "see": "👀",
        "seeing": "👀",
        "seen": "👀",
        "semaine": "📅",
        "talk": "🗣️",
        "talked": "🗣️",
        "talking": "🗣️",
        "telefoon": "📱",
        "temps": "⏰",
        "tijd": "⏰",
        "time": "⏰",
        "times": "⏳",
        "toujours": "♾️",
        "uren": "⏳",
        "uur": "⏳",
        "vie": "🌱",
        "vieux": "👴",
        "voir": "👀",
        "vois": "👀",
        "voit": "👀",
        "vroeger": "🔙",
        "vu": "👀",
        "vue": "👀",
        "wacht": "⏳",
        "wachten": "⏳",
        "wait": "⏳",
        "waited": "⏳",
        "waiting": "⏳",
        "walk": "🚶",
        "walked": "🚶",
        "walking": "🚶",
        "watch": "👀",
        "watched": "👀",
        "watching": "👀",
        "week": "📅",
        "weekend": "📅",
        "weekends": "📅",
        "wesh": "👋",
        "yo": "👋",
        "zag": "👀",
        "zeg": "🗣️",
        "zeggen": "🗣️",
        "zie": "👀",
        "zien": "👀"
    ]

    /// Au plus trois emojis par ligne, différents l'un de l'autre.
    static let maxPerLine = 3

    private static var cache: [String: [EmojiPick]] = [:]

    /// Mots dont l'emoji a été retiré à la main (clic droit sur le bureau) : gardés dans les réglages.
    private(set) static var blocked: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "emojiBlocked") ?? [])

    /// Retire l'emoji de ce mot pour toujours (la forme normalisée est gardée).
    static func block(_ word: String) {
        let w = normalize(word)
        guard !w.isEmpty else { return }
        blocked.insert(w)
        UserDefaults.standard.set(Array(blocked).sorted(), forKey: "emojiBlocked")
        cache.removeAll()
    }

    /// L'économiseur d'écran reçoit la liste de l'app (il n'a pas les mêmes réglages).
    static func setBlocked(_ words: [String]) {
        let set = Set(words)
        guard set != blocked else { return }
        blocked = set
        cache.removeAll()
    }

    /// Le mot (tel qu'écrit dans la ligne) qui déclenche cet emoji.
    static func word(at index: Int, in line: String) -> String? {
        let raw = line.split(separator: " ").map(String.init)
        guard index >= 0, index < raw.count else { return nil }
        return raw[index].trimmingCharacters(in: .punctuationCharacters.union(.symbols))
    }

    /// Les emojis de la ligne, dans l'ordre des mots qui les déclenchent.
    /// Les mots forts passent d'abord ; les mots courants complètent s'il reste de la place.
    static func picks(_ line: String) -> [EmojiPick] {
        if let hit = cache[line] { return hit }
        let words = line.split(separator: " ").map { normalize(String($0)) }
        var out: [EmojiPick] = []
        // les mots de la langue de la ligne d'abord : ils sont plus sûrs que la liste commune
        if let lang = language(words), let table = byLanguage[lang] { collect(words, from: table, into: &out) }
        collect(words, from: map, into: &out)
        if out.count < maxPerLine { collect(words, from: weak, into: &out) }
        out.sort { $0.index < $1.index }
        if cache.count > 400 { cache.removeAll() }
        cache[line] = out
        return out
    }

    private static func collect(_ words: [String], from table: [String: String], into out: inout [EmojiPick]) {
        for (i, w) in words.enumerated() where w.count >= 2 && !blocked.contains(w) {
            if out.count >= maxPerLine { return }
            if out.contains(where: { $0.index == i }) { continue }
            var hit = table[w]
            if hit == nil, w.count > 3, w.hasSuffix("s") { hit = table[String(w.dropLast())] }
            if let e = hit, !out.contains(where: { $0.emoji == e }) {
                out.append(EmojiPick(index: i, emoji: e))
            }
        }
    }

    static func normalize(_ word: String) -> String {
        var w = word.lowercased()
            .folding(options: [.diacriticInsensitive], locale: nil)
        if let cut = w.lastIndex(where: { $0 == "'" || $0 == "’" }) {
            w = String(w[w.index(after: cut)...])
        }
        // lettres et chiffres : « +212 », « (212) » et « 212, » donnent 212
        return String(w.filter { $0.isLetter || ("0"..."9").contains($0) })
    }
}
