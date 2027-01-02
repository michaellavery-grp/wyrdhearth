package Wyrdhearth::Realm;
# Tables for the Founding (claiming the land for a hold) and for armies. No logic lives here.
use strict;
use warnings;
use Exporter 'import';
our @EXPORT = qw(%HOMELAND %HEART %WILD %CLAIMANT %PARLEY @FOUND %ROSTER %CHAMPION %KIN %TIER @UNITS %HOST %SPRITE %TRAIT %ENGINE %CRY %GUILD @GUILD_AT %LORD @LORD_COL %RETAINER);

# ---------------------------------------------------------------- the Founding
# race => class => [biome, kind of heart, its name, the name of the land]
our %HOMELAND = (
    human => {
        warrior => ['meadow', 'banner', 'the Standard of the Realm', 'the King\'s Acre'], paladin => ['meadow', 'flame', 'the Oath-Fire', 'the Field of Vows'],
        ranger  => ['hills', 'stones', 'the March Stones', 'the Long March'], rogue => ['hills', 'burrow', 'the House with No Door', 'Thieves\' Hollow'],
        mage    => ['tundra', 'stones', 'the Cold Observatory', 'the Clear Heights'], cleric => ['meadow', 'spring', 'the Lamp Well', 'Pilgrim\'s Rest'],
        shaman  => ['forest', 'tree', 'the Hawthorn King', 'the Hedge Kingdom'], necromancer => ['hills', 'bones', 'the Paupers\' Gate', 'Potter\'s Field'] },
    elf => {
        warrior => ['forest', 'banner', 'the Silver Pennon', 'the Long Watch'], paladin => ['tundra', 'flame', 'the Star-Beacon', 'Winterstar Vale'],
        ranger  => ['forest', 'tree', 'the World-Sapling', 'the Green Silence'], rogue => ['mire', 'tree', 'the Moth Willow', 'the Grey Eaves'],
        mage    => ['mountain', 'stones', 'the Star Circle', 'the High Archive'], cleric => ['forest', 'tree', 'the White Tree', 'the Singing Glade'],
        shaman  => ['forest', 'spring', 'the Elder Spring', 'Rootmother\'s Lap'], necromancer => ['mire', 'bones', 'the Pale Court', 'the Drowned Garden'] },
    dwarf => {
        warrior => ['mountain', 'forge', 'the Thane\'s Anvil', 'the Bolt-Hole'], paladin => ['mountain', 'forge', 'the Oath-Anvil', 'Vowstone Deep'],
        ranger  => ['hills', 'burrow', 'the Under-Gate', 'the Lampless Road'], rogue => ['mountain', 'burrow', 'the Vault of Vaults', 'Lockbreaker\'s Drift'],
        mage    => ['mountain', 'stones', 'the Rune Gallery', 'Thunderhall'], cleric => ['ash', 'forge', 'the Rekindled Forge', 'Cinder Delve'],
        shaman  => ['mountain', 'stones', 'the Humming Stone', 'the Mountain\'s Ear'], necromancer => ['hills', 'bones', 'the Ancestors\' Door', 'Greybeard Cairns'] },
    orc => {
        warrior => ['ash', 'banner', 'the Red War-Pole', 'Skullcap Ridge'], paladin => ['ash', 'flame', 'the Mercy Fire', 'the Ash-Oath Ground'],
        ranger  => ['tundra', 'burrow', 'the Wolf-Mother\'s Den', 'the Howling Flats'], rogue => ['mire', 'burrow', 'the Knife-Mother\'s Cave', 'Cut-Throat Fen'],
        mage    => ['desert', 'flame', 'the Burning Page', 'Flame-Tongue Waste'], cleric => ['hills', 'stones', 'the Drum Circle', 'Thunder Downs'],
        shaman  => ['desert', 'stones', 'the Red Moon Stones', 'the Bleeding Sands'], necromancer => ['ash', 'bones', 'the Throne of Skulls', 'the Unfinished Field'] },
    halfling => {
        warrior => ['meadow', 'burrow', 'the Sheriff\'s Burrow', 'the Nether Shire'], paladin => ['meadow', 'flame', 'the Hearthstone', 'Auntie\'s Green'],
        ranger  => ['forest', 'burrow', 'the Poacher\'s Holt', 'Stagwood'], rogue => ['hills', 'burrow', 'the Barrel Door', 'Smugglers\' Down'],
        mage    => ['meadow', 'burrow', 'the Crooked Chimney', 'Fairground Hill'], cleric => ['meadow', 'spring', 'the Ever-Full Kettle', 'Long Table Vale'],
        shaman  => ['meadow', 'tree', 'the Hive Oak', 'Honeyfield'], necromancer => ['hills', 'bones', 'the Family Plot', 'Uncle\'s Rise'] },
    goblin => {
        warrior => ['hills', 'banner', 'the Big Flag', 'Boss Hill'], paladin => ['mire', 'flame', 'the Holy Bonfire', 'Saint\'s Scrapheap'],
        ranger  => ['mire', 'burrow', 'the Beast Pit', 'Toothy Marsh'], rogue => ['mountain', 'burrow', 'the Stolen Door', 'Magpie Crags'],
        mage    => ['ash', 'forge', 'the Big Bang-Works', 'the Crater'], cleric => ['mire', 'stones', 'the Shrine of Left Shoes', 'Lost-and-Found Fen'],
        shaman  => ['mire', 'tree', 'the Great Morel', 'Sporewallow'], necromancer => ['mire', 'bones', 'the Stitching Table', 'Rag-and-Bone Bog'] },
    emberkin => {
        warrior => ['ash', 'forge', 'the Marshal\'s Furnace', 'the Coalfield'], paladin => ['ash', 'flame', 'the Tenth Hearth', 'Hearthscar'],
        ranger  => ['ash', 'tree', 'the Charred Oak', 'the Burned Wood'], rogue => ['desert', 'flame', 'the Stolen Sunbeam', 'the Mirage Quarter'],
        mage    => ['ash', 'flame', 'the Living Flame', 'the Red Scriptorium'], cleric => ['tundra', 'flame', 'the Last Lighthouse', 'the Lamplit Ice'],
        shaman  => ['desert', 'stones', 'the Ash Circle', 'the Ember Dunes'], necromancer => ['ash', 'bones', 'the Smouldering Crypt', 'the Quiet Cinders'] },
);
# What is raised in the middle of the land. b: its bonus to you, for good. verb: "You must ... it"
our %HEART = (
    tree   => { verb => 'plant', col => 'green', b => { regen => 4 }, perk => '+4 health a turn', need => 'A seed, a hole, and whatever wants to stop you.',
        done => 'You press the seed in with your thumb. Nothing happens for as long as a held breath. Then the ground lifts, and something green goes up past you like a shout, and keeps going, and puts out its arms.',
        art => ['      .@@@@@@@@.      ', '    .@@@%@@@@%@@@.    ', '     \'@@\\@@|@@/@@\'    ', '         \\\\|//        ', '          |||         ', '____.__--/|||\\--__.___'] },
    forge  => { verb => 'carve', col => 'orange', b => { arm => 12 }, perk => '+12 armour', need => 'Rock to cut, fire to feed, and something in the rock that objects.',
        done => 'The last wall comes down, and behind it the mountain has been keeping a heat of its own. You set the anvil where the glow is brightest and strike it once. It is still ringing when the others start to cheer.',
        art => [' /\\  _______________  ', '/  \\/  ||  ~~  ||   \\ ', '| []|  || (**) || [] |', '|   |  ||_)**(_||    |', '|  _|_ [=======]  ___|', '|_|____\\__ | __/_|____'] },
    stones => { verb => 'raise', col => 'ice', b => { fp => 12 }, perk => '+12 focus', need => 'Nine stones, each heavier than an argument, and a night to stand them in.',
        done => 'The ninth stone goes up, and rocks, and settles. The wind drops. Between the stones the air has the feel of a room where everybody has just stopped talking and turned to look at you, quite kindly.',
        art => ['        *             ', '   __________   *     ', '   |_|    |_|  ___    ', ' _ | |  _ | |  | |  _ ', '| || | (_)| |  | | | |', '|_||_|_/|\\|_|__|_|_|_|'] },
    flame  => { verb => 'light', col => 'f4', b => { pow => 4 }, perk => '+4% power', need => 'A spark. The dark will smell it, and come.',
        done => 'It takes on the first try, which fires never do. It gives no smoke. All across the land, small animals sit up and look this way, and then lie down again, easier than before.',
        art => ['          (  )        ', '         ( )) )       ', '        ( (**) )      ', '         \\(**)/       ', '      ___[====]___    ', '_____/____________\\___'] },
    spring => { verb => 'open', col => 'teal', b => { hp => 20 }, perk => '+20 health', need => 'It is under there. So is what has been sitting on it.',
        done => 'You lever up the slab and the water comes, unhurried, as if it had only gone to fetch something. It tastes of stone and early morning. Everyone who drinks stands up straighter.',
        art => ['        _______       ', '       /  ~ ~  \\      ', '      | ~  ~ ~  |     ', '      |\\_______/|     ', '   ~~ |_|_|_|_|_| ~~  ', '~~~__~~~_~~_~~~__~~~~~'] },
    bones  => { verb => 'open', col => 'night', b => { leech => 2 }, perk => '+2% life steal', need => 'The door is easy. The guests need sorting into yours and not yours.',
        done => 'The door opens inward, on hinges somebody has been oiling. They come up the stairs in good order, blinking at the moon, and the oldest of them hands you the key. "About time," it says.',
        art => ['       ___________    ', '   .--/  .-"""-.  \\--.', '  /   | /  o o  \\ |  \\', ' / +  | \\   ^   / | +|', '|  |  |  |=|=|=|  | ||', '|__|__|__|_|_|_|__|_||'] },
    banner => { verb => 'raise', col => 'red', b => { pow => 2, hp => 12 }, perk => '+2% power, +12 health', need => 'A pole, a hill, and somebody on it who thinks the hill is theirs.',
        done => 'The pole goes in, the rope squeals, and the cloth cracks open like a door in a gale. For three miles around, people who have been frightened for years look up and see whose land this is.',
        art => ['         |~~~~~~~~~.  ', '         | #  *  # /  ', '         |   ***  <   ', '         |_#__*__#_\\  ', '      __/|\\__         ', '_____/__/|\\__\\________'] },
    burrow => { verb => 'dig', col => 'tan', b => { dodge => 3 }, perk => '+3% dodge', need => 'A good spade. The present tenants have claws.',
        done => 'Round door, long hall, pantry before bedrooms. Two ways in and seven ways out, and only you know the seventh. You hang your cloak on the first peg, and it is a different sort of place from that moment.',
        art => ['          _.---._     ', '      _.-\' ,  \'  \'-._ ', '   .-\' .  .----. ,   \'', ' .\'  []  /  ()  \\  [] ', '/ ,      |  o   |   , ', '_________|______|_____'] },
);
# [level needed, what it is, words for the panel]
our @FOUND = ([9, 'seek', 'seek the land'], [10, 'power', 'first power'], [11, 'power', 'second power'], [12, 'settle', 'settle the land'],
    [12, 'power', 'third power'], [13, 'raise', 'raise its heart'], [14, 'claim', 'the claimant']);
# How land looks once it is won, by kind of heart: glyphs and colour. See tame in World.pm.
$HEART{$_->[0]}{land} = [@$_[1, 2]] for ['tree', 'tYt\'', 'lime'], ['forge', '#=#+', 'orange'], ['stones', 'I.o.', 'ice'], ['flame', 'i,\'i', 'f4'], ['spring', 'o,"o', 'teal'],
    ['bones', '+.+_', 'white'], ['banner', '"|"=', 'yellow'], ['burrow', 'o"n"', 'lime'];
# Every craft has a guild, with a hall in every town. Ranks are won by trial at the levels of @GUILD_AT.
# [name, five ranks, who tests you, the way of the trial, words at the door]
our @GUILD_AT = (1, 5, 10, 15, 20);
our %GUILD = (
    warrior => ['The Broken Shield', [qw(Recruit Sergeant Captain Swordmaster Warlord)], 'Old Marta Nine-Fingers', 'hammers', 'A long room, sand on the floor, and a hundred dented shields on the wall, each with a name under it.'],
    paladin => ['The Open Gate', ['Postulant', 'Knight-Errant', 'Vigilant', 'Justiciar', 'High Paladin'], 'Sir Aumery the Unbending', 'rebukes', 'The door has no lock and never had one. Someone is polishing a floor that is already clean.'],
    ranger  => ['The Green Lodge', ['Stray', 'Tracker', 'Pathfinder', 'Warden', 'Master of the Wild'], 'Wren, Who Was Behind You', 'shoots', 'You find the hall on the third try. That was the entrance examination.'],
    rogue   => ['The Quiet Company', ['Nobody', 'Footpad', 'Shadow', 'Master Thief', 'Grey Eminence'], 'the Landlady', 'stabs', 'It is a perfectly ordinary haberdasher\'s. You ask for a hat in a size that does not exist.'],
    mage    => ['The Seventh Circle', ['Novice', 'Adept', 'Magus', 'Archmage', 'Grand Magus'], 'Professor Emeritus Voll', 'disproves', 'The hall is on the top floor of a building with no stairs. Several novices are still working on it.'],
    cleric  => ['The House of Lamps', ['Acolyte', 'Lampbearer', 'Curate', 'High Cleric', 'Hierophant'], 'Mother Candle', 'dazzles', 'Three hundred lamps, and somebody whose whole work is to see that none goes out. They nod to you.'],
    shaman  => ['The Ring of Drums', ['Listener', 'Dreamer', 'Spirit-Walker', 'Storm-Caller', 'Voice of the World'], 'Grandfather Two-Shadows', 'thunders at', 'A round hut behind the tannery. It is a good deal larger when the drums are going.'],
    necromancer => ['The Quiet Society', ['Mourner', 'Gravewright', 'Deathspeaker', 'Bone Lord', 'Regent of the Dead'], 'the late Doctor Amsel', 'exhumes', 'The brass plate says: Funeral Arrangements, Past and Future. The founder still takes the minutes.'],
);
# How each craft makes peace with something enormous: [attribute, menu line, success]
our %PARLEY = (
    warrior => ['mig', 'Wrestle it, by the old rules', 'It could have killed you twice. It lets you up, and snorts, and does not leave.'],
    paladin => ['spi', 'Lay down your weapon and swear an oath', 'It listens to all of it. Then it lowers its head until your hand can reach.'],
    ranger  => ['agi', 'Go still, and let it come to you', 'An hour. A leaf. A breath on the back of your neck, and then its weight against your shoulder.'],
    rogue   => ['agi', 'Take something from it, and give it back', 'It looks at what is in your hand, and at you. It makes a noise that you decide is laughter.'],
    mage    => ['wit', 'Speak its true name', 'You get the third vowel right. It has not heard that word in a thousand years, and sits down.'],
    cleric  => ['spi', 'Light a lamp, and sing', 'By the second verse it has closed its eyes. By the fourth, it hums.'],
    shaman  => ['spi', 'Dream its dream with it', 'You run beside it all night, on too many legs. In the morning it is still beside you.'],
    necromancer => ['wit', 'Introduce it to its ancestors', 'They have a great deal to say to it. Afterwards it looks at you with something like respect.'],
);
# The wild powers of each country: [name, health x, damage x, family, special, what you see]
our %WILD = (
    meadow => [['Old Gallop, the Moon Hare', .9, 1.1, 'beast', ['kicks', 'phys', 1.4, ['stun', 30, 1]], 'A hare the size of a haywain sits on the hill, washing one ear. The grass leans toward it.'],
        ['the Barley Bull', 1.3, 1, 'plant', ['tramples', 'phys', 1.5], 'The barley gets up, and has horns. Larks nest between them, and do not seem worried.'],
        ['Mother Skylark', .8, 1.2, 'spirit', ['sings through', 'storm', 1.3], 'A song you cannot see the end of, with something very large and bright at the top of it.'],
        ['the Harvest Giant', 1.5, .9, 'folk', ['threshes', 'phys', 1.6], 'He has been asleep under the stubble since the first plough. The plough was his. He would like it back.']],
    forest => [['the Crowned Stag', 1.1, 1.1, 'beast', ['gores', 'phys', 1.5], 'Its antlers are oak, in leaf. Owls live in them. It has never once stepped aside for anyone.'],
        ['Grandfather Hollow', 1.6, .8, 'plant', ['drops a bough on', 'nature', 1.5, ['stun', 25, 1]], 'You had taken him for the forest. He opens an eye like a pond and waits for you to explain yourself.'],
        ['the Three Birch Sisters', .8, 1.2, 'spirit', ['weave roots around', 'nature', 1, ['chill', 70, 2]], 'Three white trees that were not there yesterday. They are whispering, and one of them is laughing at your boots.'],
        ['Sowthistle, the Boar of the World', 1.4, 1.1, 'beast', ['charges', 'phys', 1.7], 'Trees grow on its back. It is rooting for something under a hill, and the hill is losing.']],
    hills  => [['the Barrow Hound', 1, 1.2, 'undead', ['bays at', 'shadow', 1, ['weak', 70, 2]], 'It guards nine graves, and has done since there were eight. Its eyes are two far-off lamps.'],
        ['the Walking Tor', 1.8, .8, 'construct', ['rolls over', 'phys', 1.6], 'It moves one step every hundred years. You have arrived on the day.'],
        ['the Ram of Thunder', 1.1, 1.1, 'beast', ['butts', 'storm', 1.5], 'Every storm in these hills starts when it stamps. It is standing very still, looking at you.'],
        ['the White Lady of the Down', .8, 1.2, 'spirit', ['passes through', 'frost', 1.2, ['chill', 60, 2]], 'She was cut into the chalk to keep something in. She has climbed out to see who is asking.']],
    mire   => [['the Hydra of Seven Opinions', 1.5, 1, 'dragon', ['disagrees with', 'nature', 1.1, ['poison', 70, 3]], 'The heads cannot agree whether to eat you. It has been put to a vote.'],
        ['Old Lamp-in-the-Reeds', .7, 1.3, 'spirit', ['dazzles', 'storm', 1.4], 'The first will-o-wisp, and the largest. It has led kings astray and is a little bored of kings.'],
        ['the Heron King', .9, 1.2, 'beast', ['spears', 'phys', 1.5, ['bleed', 60, 3]], 'It stands on one leg, forty feet up, and has not blinked since you came.'],
        ['Grandmother Toad', 1.6, .8, 'beast', ['swallows', 'nature', 1.3], 'What you took for an island yawns. There is a crown in there, and part of the last owner.']],
    desert => [['the Riddling Sphinx', 1.2, 1.1, 'construct', ['unmakes', 'arcane', 1.4], 'She asks you a riddle. It is not a good one. She watches closely to see if you will say so.'],
        ['the Glass Serpent', 1.1, 1.1, 'dragon', ['flashes at', 'fire', 1.3, ['burn', 60, 3]], 'You see it only where the light bends. The light bends for about a hundred yards.'],
        ['the Sirocco', .8, 1.3, 'spirit', ['scours', 'storm', 1.4], 'A wind with hands. It is carrying a small palace and does not seem to know where to put it.'],
        ['the Sun Scarab', 1.4, .9, 'insect', ['rolls the noon at', 'fire', 1.4], 'It pushes something bright ahead of it, up the last dune. It could use a rest. It could use a snack.']],
    tundra => [['the Bear Under the Star', 1.4, 1.1, 'beast', ['mauls', 'phys', 1.6], 'It has walked round the same star every night since the ice came, and there is a path worn in the sky.'],
        ['the Long Winter', .9, 1.2, 'spirit', ['breathes on', 'frost', 1.3, ['chill', 70, 2]], 'There is someone in the blizzard. There is nobody in the blizzard. The blizzard is someone.'],
        ['the Last Mammoth', 1.7, .9, 'beast', ['tramples', 'phys', 1.6], 'It looks past you, over and over, at a horizon where the others might still come.'],
        ['the Ice Wyrm Asleep', 1.3, 1, 'dragon', ['exhales on', 'frost', 1.5], 'Your footsteps have been echoing for some time before you notice that they echo from inside something.']],
    mountain => [['the Eagle of the Last Peak', 1, 1.2, 'beast', ['stoops on', 'phys', 1.5, ['bleed', 50, 3]], 'Its shadow crosses the valley before it does. It lands on a crag, and the crag thinks about it.'],
        ['the Stone Grandfather', 1.8, .8, 'folk', ['drops a cliff on', 'phys', 1.7], 'The cliff has a beard. The beard has goats. He would like you to keep your voice down.'],
        ['the Vein of Living Gold', 1.3, 1, 'construct', ['gilds', 'arcane', 1.2, ['stun', 25, 1]], 'It runs through the rock like a thought, and when you tap the wall, it taps back.'],
        ['the Storm That Lives Here', .8, 1.3, 'spirit', ['strikes', 'storm', 1.5], 'It comes home every evening and hangs itself up between two peaks. You are standing in its hall.']],
    ash    => [['the Salamander Queen', 1.1, 1.1, 'dragon', ['bathes in fire', 'fire', 1.3, ['burn', 70, 3]], 'She is curled in a lake of slag as in a bath, and lifts one languid claw for silence.'],
        ['the Mountain\'s Temper', .9, 1.3, 'spirit', ['erupts over', 'fire', 1.5], 'The volcano went out long ago. Its temper stayed behind, and has had nobody to talk to.'],
        ['the Cinder Ox', 1.5, .9, 'beast', ['tramples', 'fire', 1.4], 'It ploughs the ash in long straight lines. Behind it, here and there, something is trying to grow.'],
        ['the Smith Without Hands', 1.4, 1, 'construct', ['hammers', 'phys', 1.6], 'An empty apron at an empty forge. The hammer lifts itself, and points at you, and then at the bellows.']],
);
# The one who says the land was theirs first: [name, health x, damage x, family, special, words]
our %CLAIMANT = (
    meadow   => ['Baron Osric Threefields', 1.1, 1, 'folk', ['runs down', 'phys', 1.5], 'He has a deed. He has forty lawyers, buried at intervals along the boundary. "You have improved the place," he says. "I shall enjoy it."'],
    forest   => ['the Axe-Duke of Bare Hill', 1.1, 1.05, 'folk', ['fells', 'phys', 1.6], 'Behind him, for a hundred miles, there is nothing taller than a stump. He looks at what you have made, and spits on his hands.'],
    hills    => ['Hegg the Unburied', 1.2, .95, 'undead', ['drags down', 'shadow', 1.2, ['weak', 60, 2]], 'He was king of these hills when they were mountains. "You are standing," he remarks, "on my wife."'],
    mire     => ['the Leech-Margrave', 1.15, 1, 'fiend', ['drinks from', 'nature', 1.2, ['bleed', 70, 3]], 'He rises from the water already bowing. "A tenant," he says, delighted. "At last. Shall we discuss the rent?"'],
    desert   => ['Azimar, Prince of Noon', 1, 1.1, 'undead', ['judges', 'fire', 1.4, ['burn', 50, 3]], 'He casts no shadow, and is offended by yours. "This was a garden," he says. "I had it removed."'],
    tundra   => ['the Frost Jarl', 1.15, 1, 'folk', ['cleaves', 'frost', 1.4, ['chill', 50, 2]], 'He has come a long way over the ice, for the pleasure of putting out a fire. He wipes his feet first.'],
    mountain => ['Gorm Deep-Tyrant', 1.25, .95, 'construct', ['crushes', 'phys', 1.6], 'The old kings built him to keep the mountain empty. He consults a tablet, finds your name absent, and raises a fist like a gatehouse.'],
    ash      => ['Cardinal Slag', 1.1, 1.05, 'fiend', ['anathematises', 'fire', 1.4, ['burn', 60, 3]], '"Nothing grows here," he explains, patiently, as if to a child. "That was the whole point." His robes begin to smoke.'],
);

# ---------------------------------------------------------------- units
# Every hold can train the five kinds of its lord's people (t1-t5), the champions of the lord's craft
# (cls), and the kindred (kin) of any wild power that was won over and not killed.
# key: health, damage, new recruits a week, price, level needed, cost of the dwelling
our @UNITS = qw(t1 t2 t3 t4 t5 cls kin);
our %TIER = (
    t1 => { hp => 7, dmg => 2.0, grow => 40, price => 8, lv => 15, cost => 200 }, t2 => { hp => 12, dmg => 3.6, grow => 20, price => 22, lv => 15, cost => 450 },
    t3 => { hp => 26, dmg => 7.5, grow => 10, price => 60, lv => 16, cost => 900 }, t4 => { hp => 60, dmg => 16, grow => 5, price => 170, lv => 17, cost => 1800 },
    t5 => { hp => 160, dmg => 40, grow => 2, price => 480, lv => 18, cost => 3600 }, cls => { hp => 115, dmg => 29, grow => 2, price => 380, lv => 17, cost => 2800 },
    kin => { hp => 65, dmg => 16, grow => 1, price => 90, lv => 15, cost => 0 },
);
# Traits of a unit. A number is a chance in percent, or for shoot the number of shots.
our %TRAIT = (
    shoot => 'Shoots, %d times. Half harm beyond 7 squares, and in close quarters', magic => 'Its shots are magic: no armour helps, at any range', fly => 'Flies over everything',
    charge => 'Charges: 8%% more harm for each square it moved', wall => 'Holds the line: takes a quarter less harm', brace => 'Braced: chargers gain nothing, and suffer half again as much',
    heal => 'Mends a hurt stack instead of attacking', twice => 'Strikes twice', noret => 'Strikes and is gone: no blow is struck back', sweep => 'Its blows reach everything beside it',
    drain => 'Drinks life: heals and raises its own', regen => 'Heals itself every round', rise => 'When the last one falls, a third of them rise again, once',
    root => '%d%% chance to root a foe to the spot', stun => '%d%% chance to stun', fear => '%d%% chance to frighten: a third less harm', burn => '%d%% chance to set a stack on fire', poison => '%d%% chance to poison',
    counsel => 'While one lives, your spells and skills do a quarter more', blast => 'What it throws bursts over the stacks beside its mark');
# [one, many, improved one, improved many, dwelling, sprite, colour, health x, damage x, speed, traits]
our %ROSTER = (
    human => [
        ['pikeman', 'pikemen', 'halberdier', 'halberdiers', 'Drill Yard', 'spear', 'white', 1.1, 1, 3, { brace => 1 }],
        ['crossbowman', 'crossbowmen', 'arbalester', 'arbalesters', 'The Butts', 'bow', 'tan', 1, 1, 3, { shoot => 10 }],
        ['field chaplain', 'field chaplains', 'war chaplain', 'war chaplains', 'Wayside Chapel', 'priest', 'yellow', 1, .8, 3, { heal => 1 }],
        ['knight', 'knights', 'banner knight', 'banner knights', 'Tourney Ground', 'rider', 'ice', 1.1, 1, 6, { charge => 1 }],
        ['griffon', 'griffons', 'war griffon', 'war griffons', 'Griffon Tower', 'bird', 'orange', 1, .95, 7, { fly => 1, sweep => 1 }]],
    elf => [
        ['glade spear', 'glade spears', 'moon spear', 'moon spears', 'Glade Camp', 'spear', 'lime', 1.1, 1.15, 4, { brace => 1 }],
        ['leaf archer', 'leaf archers', 'star archer', 'star archers', 'Archers\' Canopy', 'bow', 'green', 1, 1.35, 4, { shoot => 12 }],
        ['dryad', 'dryads', 'elder dryad', 'elder dryads', 'Dryad Grove', 'dryad', 'lime', 1.15, 1, 5, { root => 35, noret => 1 }],
        ['stag rider', 'stag riders', 'dawn rider', 'dawn riders', 'Stag Paddock', 'rider', 'yellow', 1.1, 1.15, 7, { charge => 1 }],
        ['treant', 'treants', 'ancient treant', 'ancient treants', 'Walking Wood', 'tree', 'green', 1.4, .9, 2, { root => 50, sweep => 1, regen => 1 }]],
    dwarf => [
        ['axe-hand', 'axe-hands', 'axe-master', 'axe-masters', 'Deep Hall', 'foot', 'tan', 1.2, 1, 2, { wall => 1 }],
        ['bolt-dwarf', 'bolt-dwarves', 'thunder-dwarf', 'thunder-dwarves', 'Powder Hall', 'bow', 'orange', 1.1, 1.05, 2, { shoot => 9, stun => 8 }],
        ['ironguard', 'ironguard', 'oathguard', 'oathguard', 'Shield Hall', 'shield', 'white', 1.35, .9, 3, { wall => 1, brace => 1 }],
        ['ram rider', 'ram riders', 'bear rider', 'bear riders', 'Beast Pens', 'rider', 'olive', 1.15, 1, 5, { charge => 1, stun => 12 }],
        ['forge golem', 'forge golems', 'rune golem', 'rune golems', 'Golem Foundry', 'golem', 'red', 1.35, .95, 3, { sweep => 1, burn => 40 }]],
    orc => [
        ['howler', 'howlers', 'berserker', 'berserkers', 'War Pit', 'foot', 'red', 1.15, 1.2, 4, { fear => 10 }],
        ['axe-thrower', 'axe-throwers', 'skull-splitter', 'skull-splitters', 'Throwing Yard', 'bow', 'olive', 1.25, 1.15, 3, { shoot => 8 }],
        ['wolf rider', 'wolf riders', 'dire rider', 'dire riders', 'Wolf Pens', 'rider', 'grey', 1.15, .85, 7, { twice => 1 }],
        ['war drummer', 'war drummers', 'doom drummer', 'doom drummers', 'Drum Hill', 'drum', 'tan', 1.2, 1, 4, { shoot => 8, magic => 1, fear => 40 }],
        ['war mammoth', 'war mammoths', 'iron mammoth', 'iron mammoths', 'Mammoth Pens', 'mammoth', 'olive', 1.3, 1.05, 4, { sweep => 1, charge => 1 }]],
    halfling => [
        ['hedge-guard', 'hedge-guards', 'hill-guard', 'hill-guards', 'The Burrows', 'shield', 'lime', .95, .9, 3, { wall => 1 }],
        ['shire archer', 'shire archers', 'master archer', 'master archers', 'Archery Green', 'bow', 'green', .95, 1.15, 3, { shoot => 14 }],
        ['centaur', 'centaurs', 'centaur captain', 'centaur captains', 'Centaur Paddock', 'centaur', 'tan', 1.1, 1.1, 7, { charge => 1 }],
        ['white wizard', 'white wizards', 'grand wizard', 'grand wizards', 'Wizards\' Lodging', 'wizard', 'white', .85, 1.1, 3, { shoot => 10, magic => 1, blast => 1 }],
        ['elven counsellor', 'elven counsellors', 'high counsellor', 'high counsellors', 'The Guest Hall', 'dryad', 'ice', .8, 1, 5, { shoot => 10, magic => 1, counsel => 1, heal => 1 }]],
    goblin => [
        ['scrapper', 'scrappers', 'big scrapper', 'big scrappers', 'Scrap Heap', 'foot', 'lime', 1.05, 1.2, 4, {}],
        ['bomb-chucker', 'bomb-chuckers', 'bigger-bomber', 'bigger-bombers', 'Fireworks Shed', 'bomb', 'orange', 1.1, 1, 3, { shoot => 7, blast => 1, burn => 15 }],
        ['pig rider', 'pig riders', 'mad pig rider', 'mad pig riders', 'The Sty', 'rider', 'pink', 1, 1.05, 6, { charge => 1, stun => 8 }],
        ['bridge troll', 'bridge trolls', 'armoured troll', 'armoured trolls', 'Under the Bridge', 'giant', 'green', 1.3, 1, 3, { regen => 1 }],
        ['clanker', 'clankers', 'great clanker', 'great clankers', 'The Shed That Ticks', 'golem', 'tan', 1.2, 1.1, 4, { sweep => 1, stun => 15 }]],
    emberkin => [
        ['coal-bearer', 'coal-bearers', 'coal-knight', 'coal-knights', 'Coal Yard', 'foot', 'f3', 1.15, 1.1, 3, { burn => 15 }],
        ['spark archer', 'spark archers', 'flare archer', 'flare archers', 'Tinder Range', 'bow', 'f4', .95, 1, 3, { shoot => 10, burn => 25 }],
        ['smoke wraith', 'smoke wraiths', 'soot wraith', 'soot wraiths', 'The Tall Chimney', 'ghost', 'grey', 1.15, 1.05, 6, { fly => 1, noret => 1 }],
        ['salamander', 'salamanders', 'white salamander', 'white salamanders', 'Slag Pools', 'dragon', 'f3', 1.1, 1, 4, { burn => 50, sweep => 1 }],
        ['firebird', 'firebirds', 'sunbird', 'sunbirds', 'The Ash Nest', 'bird', 'f4', .95, 1, 7, { fly => 1, rise => 1, burn => 40 }]],
);
our %CHAMPION = (
    warrior => ['champion', 'champions', 'grand champion', 'grand champions', 'Hall of Champions', 'shield', 'orange', 1.15, .75, 5, { twice => 1 }],
    paladin => ['lantern angel', 'lantern angels', 'dawn angel', 'dawn angels', 'The High Window', 'angel', 'yellow', 1.1, 1.05, 6, { fly => 1 }],
    ranger  => ['spirit bear', 'spirit bears', 'moon bear', 'moon bears', 'Bear Wood', 'bear', 'ice', 1.25, 1, 5, { stun => 25 }],
    rogue   => ['assassin', 'assassins', 'night assassin', 'night assassins', 'An Unmarked Door', 'foot', 'purple', .8, 1.15, 6, { noret => 1, poison => 50 }],
    mage    => ['storm elemental', 'storm elementals', 'tempest', 'tempests', 'Circle of Summoning', 'ghost', 'ice', .9, 1, 5, { shoot => 10, magic => 1, fly => 1 }],
    cleric  => ['bell priest', 'bell priests', 'high bell priest', 'high bell priests', 'The Belfry', 'priest', 'yellow', 1.1, .95, 4, { heal => 1, stun => 20 }],
    shaman  => ['walking totem', 'walking totems', 'thunder totem', 'thunder totems', 'Totem Field', 'golem', 'teal', 1.2, 1, 3, { shoot => 8, magic => 1, root => 35 }],
    necromancer => ['bone dragon', 'bone dragons', 'ghost dragon', 'ghost dragons', 'The Dragons\' Graveyard', 'dragon', 'white', 1, 1, 6, { fly => 1, drain => 1 }],
);
our %KIN = (
    meadow => ['giant hare', 'giant hares', 'moon hare', 'moon hares', 'The Form on the Hill', 'beast', 'tan', .9, 1, 8, { noret => 1 }],
    forest => ['great stag', 'great stags', 'crowned stag', 'crowned stags', 'The Deer Path', 'beast', 'green', 1.05, 1.05, 7, { charge => 1 }],
    hills  => ['barrow hound', 'barrow hounds', 'elder hound', 'elder hounds', 'The Ninth Grave', 'beast', 'grey', 1, 1.05, 6, { fear => 30 }],
    mire   => ['bog hydra', 'bog hydras', 'elder hydra', 'elder hydras', 'The Deep Pool', 'dragon', 'teal', 1.3, .9, 3, { sweep => 1, regen => 1 }],
    desert => ['young sphinx', 'young sphinxes', 'sphinx', 'sphinxes', 'The Buried Gate', 'beast', 'yellow', 1.1, 1, 5, { fly => 1, stun => 20 }],
    tundra => ['ice bear', 'ice bears', 'star bear', 'star bears', 'The Den in the Drift', 'bear', 'ice', 1.25, 1, 5, { stun => 15 }],
    mountain => ['stone eagle', 'stone eagles', 'storm eagle', 'storm eagles', 'The Last Crag', 'bird', 'white', .95, 1.05, 8, { fly => 1 }],
    ash    => ['cinder ox', 'cinder oxen', 'magma ox', 'magma oxen', 'The Warm Field', 'mammoth', 'f3', 1.2, .95, 5, { charge => 1, burn => 40 }],
);
# War machines: [name, what it does, costs of levels 1-3, values]
our %ENGINE = (
    tent => ['First-Aid Tent', 'Each round it mends the worst-hurt stack for %d health, and after the battle it saves %d in 100 of your fallen.', [400, 1000, 2200], [[30, 20], [65, 35], [120, 50]]],
    bolt => ['Bolt-Thrower', 'Each round it shoots the strongest foes in sight for about %d harm.', [500, 1200, 2600], [[35], [80], [150]]],
);

# ---------------------------------------------------------------- war hosts
# Whoever has raised an army in that country. units: [one, many, tier, family, sprite, colour, health x, damage x, speed, traits]
our %HOST = (
    meadow => { n => ['The Harrow-Men', 'The Barley Rising', 'The Company of the Empty Sack'], units => [
        ['scarecrow', 'scarecrows', 't1', 'construct', 'foot', 'yellow', 1, .95, 3, {}], ['highwayman', 'highwaymen', 't2', 'folk', 'bow', 'tan', 1, 1, 3, { shoot => 8 }],
        ['plough-wight', 'plough-wights', 't3', 'undead', 'skull', 'grey', 1.1, 1, 3, {}], ['hornet rider', 'hornet riders', 't4', 'insect', 'bug', 'yellow', .9, 1.05, 7, { fly => 1, poison => 30 }], ['harrow giant', 'harrow giants', 't5', 'folk', 'giant', 'olive', 1.1, 1, 3, { sweep => 1 }]] },
    forest => { n => ['The Outlaw King\'s Men', 'The Strangled Wood', 'The Hag\'s Household'], units => [
        ['wild wolf', 'wild wolves', 't1', 'beast', 'beast', 'grey', .95, 1.05, 6, {}], ['outlaw archer', 'outlaw archers', 't2', 'folk', 'bow', 'green', .95, 1.1, 3, { shoot => 10 }],
        ['strangleroot', 'strangleroots', 't3', 'plant', 'tree', 'olive', 1.2, .85, 2, { root => 40 }], ['wood-hag', 'wood-hags', 't4', 'fiend', 'wizard', 'purple', .85, 1, 3, { shoot => 8, magic => 1, fear => 30 }], ['web-mother', 'web-mothers', 't5', 'insect', 'bug', 'red', 1.1, 1, 5, { poison => 60 }]] },
    hills => { n => ['The Barrow Host', 'The Bone Pipers', 'The Brutes of Low Down'], units => [
        ['barrow thrall', 'barrow thralls', 't1', 'undead', 'skull', 'grey', 1.1, .95, 2, {}], ['cairn hound', 'cairn hounds', 't2', 'beast', 'beast', 'olive', 1, 1, 6, {}],
        ['bone piper', 'bone pipers', 't3', 'undead', 'drum', 'white', .9, .95, 3, { shoot => 8, magic => 1, fear => 25 }], ['hill brute', 'hill brutes', 't4', 'folk', 'giant', 'tan', 1.15, 1.05, 3, {}], ['standing stone', 'standing stones', 't5', 'construct', 'golem', 'grey', 1.4, .85, 2, { sweep => 1 }]] },
    mire => { n => ['The Drowned Levy', 'The Toad Crusade', 'The Congregation of Mud'], units => [
        ['bog-drowned', 'bog-drowned', 't1', 'undead', 'skull', 'teal', 1.1, .95, 2, {}], ['toad-cultist', 'toad-cultists', 't2', 'folk', 'priest', 'lime', 1, .95, 3, { shoot => 8, poison => 20 }],
        ['giant leech', 'giant leeches', 't3', 'insect', 'bug', 'purple', 1.05, .95, 3, { drain => 1 }], ['marsh light', 'marsh lights', 't4', 'spirit', 'ghost', 'ice', .8, 1.1, 7, { fly => 1, noret => 1 }], ['marsh hydra', 'marsh hydras', 't5', 'dragon', 'dragon', 'teal', 1.25, .95, 3, { sweep => 1, regen => 1 }]] },
    desert => { n => ['The Army of Mirrors', 'The Sun-Dried Legion', 'The Dune Reavers'], units => [
        ['dune reaver', 'dune reavers', 't1', 'folk', 'foot', 'yellow', 1, 1.05, 4, {}], ['mirror archer', 'mirror archers', 't2', 'construct', 'bow', 'ice', .95, 1.05, 3, { shoot => 10 }],
        ['glass scorpion', 'glass scorpions', 't3', 'insect', 'bug', 'yellow', 1, 1, 4, { poison => 30 }], ['sand djinn', 'sand djinns', 't4', 'spirit', 'ghost', 'orange', .95, 1.05, 6, { fly => 1 }], ['sun-dried king', 'sun-dried kings', 't5', 'undead', 'giant', 'yellow', 1.1, 1, 4, { fear => 50 }]] },
    tundra => { n => ['The Frozen Regiment', 'The Jarl\'s Oathmen', 'The White Hunger'], units => [
        ['frozen soldier', 'frozen soldiers', 't1', 'undead', 'spear', 'ice', 1.1, .95, 2, { brace => 1 }], ['ice skirmisher', 'ice skirmishers', 't2', 'folk', 'bow', 'white', 1, 1, 4, { shoot => 8 }],
        ['snow lion', 'snow lions', 't3', 'beast', 'beast', 'white', 1, 1.05, 7, { charge => 1 }], ['frost wraith', 'frost wraiths', 't4', 'spirit', 'ghost', 'ice', .9, 1, 5, { fly => 1, root => 25 }], ['ice troll', 'ice trolls', 't5', 'folk', 'giant', 'ice', 1.2, 1, 3, { regen => 1 }]] },
    mountain => { n => ['The Crag Raiders', 'The Under-King\'s Remnant', 'The Harpy Moot'], units => [
        ['crag raider', 'crag raiders', 't1', 'folk', 'foot', 'tan', 1.05, 1, 3, {}], ['cliff harpy', 'cliff harpies', 't2', 'beast', 'bird', 'pink', .95, 1, 7, { fly => 1 }],
        ['stone-thrower', 'stone-throwers', 't3', 'folk', 'giant', 'grey', 1, 1, 2, { shoot => 6 }], ['ore golem', 'ore golems', 't4', 'construct', 'golem', 'tan', 1.35, .85, 2, { wall => 1 }], ['storm drake', 'storm drakes', 't5', 'dragon', 'dragon', 'yellow', 1, 1.05, 7, { fly => 1, stun => 20 }]] },
    ash => { n => ['The Red Basilica\'s Faithful', 'The Cinder Tithe', 'The Obsidian Order'], units => [
        ['cinder imp', 'cinder imps', 't1', 'fiend', 'foot', 'f3', .9, 1.1, 5, { burn => 10 }], ['slag priest', 'slag priests', 't2', 'fiend', 'priest', 'red', .95, 1, 3, { shoot => 8, magic => 1 }],
        ['magma hound', 'magma hounds', 't3', 'beast', 'beast', 'f3', 1, 1.05, 6, { burn => 25 }], ['obsidian knight', 'obsidian knights', 't4', 'construct', 'shield', 'purple', 1.2, .95, 4, { wall => 1 }], ['ash wyrm', 'ash wyrms', 't5', 'dragon', 'dragon', 'red', 1.1, 1.05, 5, { burn => 60, sweep => 1 }]] },
    blight => { n => ['The Unlit March', 'The Snuffers\' Guild', 'The Long Dark'], units => [
        ['unlit one', 'unlit ones', 't1', 'undead', 'skull', 'purple', 1.05, 1.05, 3, { fear => 8 }], ['candle-snuffer', 'candle-snuffers', 't2', 'folk', 'bow', 'purple', 1, 1.05, 4, { shoot => 9 }],
        ['shadow hound', 'shadow hounds', 't3', 'fiend', 'beast', 'purple', 1, 1.1, 7, {}], ['night-eater', 'night-eaters', 't4', 'fiend', 'giant', 'night', 1.15, 1.05, 4, { drain => 1 }], ['hollow angel', 'hollow angels', 't5', 'spirit', 'angel', 'purple', 1.05, 1.1, 7, { fly => 1, noret => 1 }]] },
);
# Two rows of five, facing right; the other side is drawn mirrored. Last: one figure in a crowd.
# Small, two lines of 5; one letter for a crowd; and large, three lines of 6. All face right.
our %SPRITE = (
    foot => [' O_/ ', '/|\  ', 'i'], shield => [' O [)', '/|-[)', 'i'], spear => [' O---', '/|\  ', '/'], bow => [' O |)', '/|-|>', '}'],
    priest => [' O +-', '/#\| ', '+'], wizard => [' ^  *', '/O\_|', '*'], drum => [' O_, ', '/|(_)', 'o'], bomb => [' O_o*', '/|\  ', 'o'],
    rider => ['  O_/', '/##\>', 'h'], centaur => ['  O_)', '/##| ', 'h'], beast => ['   /^', '/~~|>', 'n'], bear => [' .-n.', '(__"<', 'm'],
    mammoth => [' .__,', '/||_J', 'M'], bird => ['\\\\ //', ' \V/>', 'v'], dragon => [' /^o<', '~##/ ', 'W'], bug => [' ,,, ', '<oOo>', 'x'],
    tree => ['(@@@)', '_/|\_', 'T'], dryad => [' @o@ ', ' )|( ', 'Y'], ghost => [' .-. ', '~(oo)', '~'], skull => [' .o. ', '/|=|/', 'i'],
    giant => [' (O) ', '/[#]\\', 'H'], golem => [' [o] ', '/[=]\\', 'H'], angel => ['\ O /', ' )|( ', 'V'],
);
my %BIG = (
    foot => ['  O  /', ' /|\\/ ', ' / \\  '],
    shield => ['  O.-.', ' /#|+|', ' / \\-\''],
    spear => ['  O   ', '--|-->', ' / \\  '],
    bow => ['  O |\\', ' /|-|>', ' / \\|/'],
    priest => ['  O  +', ' /#\\-|', ' /_\\ |'],
    wizard => ['  ^  *', ' (o)-|', ' /_\\ |'],
    drum => ['  O //', ' /|(=)', ' / \\  '],
    bomb => ['  O ,*', ' /|(@)', ' / \\  '],
    rider => ['   O_/', '~(##)>', ' /\\ /\\'],
    centaur => ['   O_)', '~(##| ', ' /\\ |\\'],
    beast => ['    /^', '~(--\'>', ' /| |\\'],
    bear => [' .--n.', '(   "<', ' ww ww'],
    mammoth => [' .--.,', '/||  J', ' || ||'],
    bird => ['\\\\  //', ' \\\\//>', '  \\^  '],
    dragon => ['/\\ /o<', '\\ \\/\' ', '~(#\\_ '],
    bug => ['\\ ,, /', '<(oo)>', '/ ^^ \\'],
    tree => [' @@@@ ', '(@@@@)', ' _||_ '],
    dryad => ['  @o@ ', '  )|(-', '  /_\\ '],
    ghost => ['  .-. ', ' (o o)', '~~~~\' '],
    skull => [' (oo) ', ' /=|=/', ' / \\  '],
    giant => ['  (O) ', ' /###\\', ' [] []'],
    golem => [' [oo] ', '[/==\\]', ' [] []'],
    angel => [' \\\\O//', '  )|( ', '  /_\\ '],
);
push @{ $SPRITE{$_} }, @{ $BIG{$_} } for keys %BIG;
# How the followers of each fighting style stand in a battle: [sprite, traits]
our %RETAINER = (
    guard => ['shield', { wall => 1 }], volley => ['bow', { shoot => 12 }], ambush => ['foot', { noret => 1 }], spell => ['wizard', { shoot => 10, magic => 1 }],
    choir => ['priest', { heal => 1 }], hex => ['drum', { fear => 40 }], horde => ['skull', { drain => 1 }],
);
# ---------------------------------------------------------------- rival lords
# What a lord of each craft wants. war, gold, land: how much battles, plunder and wide borders tempt them.
# nerve: how many times stronger than a foe they like to be. eye: how far they misjudge that. is: for the screen.
our @LORD_COL = qw(pink red purple orange ice);
our %LORD = (
    warrior => { spell => ['Break Them', 'phys'], war => 1.6, gold => .8, land => .9, nerve => 1.05, eye => .35, is => 'Goes where the fight is, and counts afterwards.', by => ['the Toll-Taker', 'Broken-Gate', 'the Unwelcome', 'Seven-Scars'],
        hail => ['"You stand like somebody who has been hit before. Good."', '"Peace is just the bit where we eat."'], scorn => ['"I was going to come to you. This saves my boots."', '"That is your army? All of it?"'] },
    paladin => { spell => ['Judgement', 'holy'], war => .8, gold => .7, land => 1.3, nerve => 1.4, eye => .15, is => 'Builds first, and keeps a truce to the day.', by => ['the Upright', 'of the Long Vow', 'the Unbending', 'Candle-Shield'],
        hail => ['"Our people share a well. Let us keep it that way."', '"I have sworn a great many things. None of them against you."'], scorn => ['"I have prayed about you. The answer was regrettably clear."', '"You will be buried with every courtesy."'] },
    ranger => { spell => ['Black-Feather Volley', 'phys'], war => .7, gold => 1.4, land => 1, nerve => 1.3, eye => .15, is => 'Wanders far, and knows what is hidden where.', by => ['Far-Walker', 'the Unfenced', 'Nine-Rivers', 'the Quiet Mile'],
        hail => ['"I have been following you since Tuesday. You hum."', '"Mind the third ford. Something lives in it, now."'], scorn => ['"You walk loudly for somebody with enemies."', '"There is an arrow on you. There has been for an hour."'] },
    rogue => { spell => ['Knives from Nowhere', 'phys'], war => 1.1, gold => 1.5, land => .7, nerve => 1.7, eye => .2, is => 'Strikes only where nobody is looking.', by => ['Soft-Hands', 'the Late Guest', 'Two-Ledgers', 'of No Address'],
        hail => ['"Friend! Check your pockets. No, it is all there. Practice."', '"I never rob people I like. It is a short list; well done."'], scorn => ['"I know what is in your coffer. To the penny."', '"Who is minding your house, while you are out here?"'] },
    mage => { spell => ['Falling Star', 'arcane'], war => .8, gold => 1.6, land => .8, nerve => 1.3, eye => .3, is => 'Digs for old things, and minds being disturbed.', by => ['the Annotated', 'Glass-Eye', 'the Ninth Footnote', 'Ink-to-the-Elbow'],
        hail => ['"You are not in any of the prophecies. How restful."', '"Do you have a moment to hold this? With tongs, I would suggest."'], scorn => ['"I have calculated your chances. Do sit down."', '"You are standing on my hypothesis."'] },
    cleric => { spell => ['The Great Bell', 'holy'], war => .7, gold => .8, land => 1.4, nerve => 1.4, eye => .2, is => 'Spreads by kindness, and by fences.', by => ['the Well-Meaning', 'Bell-Tongue', 'of the Open Door', 'the Forgiver'],
        hail => ['"You look thin. Is anybody feeding you?"', '"All are welcome. Boots off, please."'], scorn => ['"I forgive you in advance."', '"It is for your own good. It nearly always is."'] },
    shaman => { spell => ['Thunder Called by Name', 'storm'], war => 1, gold => 1.1, land => 1.1, nerve => 1.2, eye => .45, is => 'Listens to the wind, which is sometimes wrong.', by => ['Storm-Uncle', 'the Listener', 'Moon-in-a-Bucket', 'Three-Drums'],
        hail => ['"The hills said somebody would come. They were rude about your hat."', '"Sit. The rain will want to meet you."'], scorn => ['"The thunder has asked for you by name."', '"The crows voted. It was not close."'] },
    necromancer => { spell => ['Cold Hands', 'shadow'], war => 1.4, gold => 1, land => 1, nerve => 1.1, eye => .25, is => 'Never short of soldiers, one way or the other.', by => ['the Patient', 'Grave-Warden', 'Last-of-the-Line', 'the Second Opinion'],
        hail => ['"Do look after yourself. Or do not. I am flexible."', '"I knew your grandmother. I know her quite well, in fact."'], scorn => ['"You would make a splendid sergeant."', '"Fight me or serve me. The order matters less than you think."'] },
);
# What is shouted before a charge, by people
our %CRY = (
    human => ['For the hearth, and whoever is sitting at it!', 'They have come a long way to be buried here!'], elf => ['Let the trees remember this morning!', 'One arrow each. Do not waste them.'],
    dwarf => ['Not one step! Not one stone!', 'Shields! And mind the beard!'], orc => ['Tonight we eat their breakfast!', 'Louder! I want their mothers to hear it!'],
    halfling => ['They are standing in our vegetables!', 'Quick as you like, everyone. Supper is at six.'], goblin => ['Last one there gets the small boots!', 'There are more of them! That means MORE POCKETS!'],
    emberkin => ['Burn low, burn long, burn last!', 'Let them see what the dark is afraid of!'],
);
1;
