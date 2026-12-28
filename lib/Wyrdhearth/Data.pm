package Wyrdhearth::Data;
# Every table in the game: races, classes, followers, monsters, items, biomes,
# encounters and holds. No logic and no screen code lives here.
use strict;
use warnings;
use Exporter 'import';
our @EXPORT = qw(@ATTR %ATTR_NAME %RACE @RACES %CLASS @CLASSES %CALLING %STYLE @RANKS
    %BIOME @BIOMES %MONSTER %WARDEN %FAMILY @PREFIX %ART @RARITY %WEAPON %REACH @WT %SLOT_NAME %WORN @SLOTS
    %ARMOUR_BASE %AFFIX %WORTH @UNIQUE %RELIC %GARB %CONSUM @EVENTS %HOLD @HOLDS %ROOM @ROOMS %YARD @WALLS %GLINT
    %HAUL %DTHEME @EXPED %STATUS %PET %PET_FROM %PET_ART @PET_NAME @PET_LOOK @BOND %SKILL @SKILL_AT %SKILL_FROM %RISE %BOON);

our @ATTR = qw(mig agi vig wit spi pre);
our %ATTR_NAME = (mig => 'Might', agi => 'Agility', vig => 'Vigour',
                  wit => 'Wits', spi => 'Spirit', pre => 'Presence');

# ---------------------------------------------------------------- races
our @RACES = qw(human elf dwarf orc halfling goblin emberkin);
our %RACE = (
    human    => { n => 'Human', mod => { pre => 1, spi => 1 },
        perk => 'Restless: +10% experience, +1 follower',
        d => 'Short-lived, stubborn, everywhere. They light a new hearth before the old one is cold.' },
    elf      => { n => 'Elf', mod => { agi => 2, vig => -1 },
        perk => 'Far-sighted: +2 sight, +5% critical, sees secret doors',
        d => 'They remember when the stars were closer, and are quietly smug about it.' },
    dwarf    => { n => 'Dwarf', mod => { vig => 2, agi => -1 },
        perk => 'Stone-blooded: +15% armour, no poison, senses hidden doors',
        d => 'Born under a mountain, will die under a mountain, would like a drink in between.' },
    orc      => { n => 'Orc', mod => { mig => 2, wit => -1 },
        perk => 'Red Fury: +25% damage below half health',
        d => 'The old songs call them raiders. Their own songs are longer, sadder, and have drums.' },
    halfling => { n => 'Halfling', mod => { agi => 2, mig => -1 },
        perk => 'Uncanny Luck: +8% dodge, better loot, +2 on all checks',
        d => 'Small, well fed, and never where the axe lands.' },
    goblin   => { n => 'Goblin', mod => { wit => 1, agi => 1, pre => -1 },
        perk => 'Scavenger: +30% gold found, shops pay more',
        d => 'If it is nailed down, a goblin wants the nails too.' },
    emberkin => { n => 'Emberkin', mod => { spi => 1, wit => 1, vig => -1 },
        perk => 'Coal-hearted: immune to burning, blows may ignite',
        d => 'Folk born near a dying Hearth, with a spark of it lodged behind the ribs.' },
);

# ---------------------------------------------------------------- classes
# ab: [level, name, focus cost, target one|all|self, effect, text]
#   mul damage multiple, hits, el element, fx [status, %chance, turns],
#   self [status, turns], heal (fraction of max health), drain (fraction of damage),
#   exec (extra multiple against foes under 35% health)
# far: this craft's harmful skills can be cast at a distance
our @CLASSES = qw(warrior paladin ranger rogue mage cleric shaman necromancer);
our %CLASS = (
    warrior => { n => 'Warrior', key => 'mig', hp => 34, hpl => 10, fp => 10, fpl => 2, arm => 3, shield => 1,
        weap => [qw(sword axe mace)], start => 'sword', hold => 'castle', style => 'guard', join => 'hire',
        d => 'Steel, scars and a loud voice. The sturdiest of them all.', ab => [
        [1, 'Cleaving Blow', 4, 'one', { mul => 1.7 }, 'A heavy overhand cut.'],
        [3, 'Iron Stance', 4, 'self', { self => ['guard', 3] }, 'Take a third less damage for 3 turns.'],
        [5, 'Whirlwind', 8, 'all', { mul => 1.0 }, 'Strike every foe.'],
        [8, 'War Shout', 8, 'all', { mul => 0.4, fx => ['weak', 90, 3], self => ['might', 3] }, 'Foes falter; you hit harder.'],
        [12, 'Headsman', 12, 'one', { mul => 2.0, exec => 1.8 }, 'Devastating against the badly wounded.'],
        [16, 'Last Man Standing', 18, 'self', { heal => 0.45, self => ['might', 4] }, 'Refuse to die, loudly.']] },
    paladin => { n => 'Paladin', healer => 1, key => 'mig', hp => 31, hpl => 9, fp => 13, fpl => 3, arm => 3, shield => 1,
        weap => [qw(sword mace)], start => 'mace', hold => 'temple', style => 'guard', join => 'hire',
        d => 'A sworn oath in plate. Hits hard, heals, and hates the dead.', ab => [
        [1, 'Dawnstrike', 4, 'one', { mul => 1.5, el => 'holy' }, 'A blow wrapped in first light.'],
        [3, 'Lay on Hands', 6, 'self', { heal => 0.30 }, 'Restore 30% of your health.'],
        [5, 'Oathshield', 7, 'self', { self => ['ward', 4] }, 'A ward that soaks harm.'],
        [8, 'Censure', 9, 'all', { mul => 0.9, el => 'holy', fx => ['weak', 50, 2] }, 'Burning rebuke to every foe.'],
        [12, 'Judgement', 13, 'one', { mul => 2.5, el => 'holy', fx => ['stun', 45, 1] }, 'The verdict is a hammer.'],
        [16, 'Aegis of Dawn', 20, 'self', { heal => 0.4, self => ['guard', 4] }, 'Healing and iron resolve.']] },
    ranger => { n => 'Ranger', far => 1, key => 'agi', hp => 27, hpl => 8, fp => 12, fpl => 3, arm => 2, shield => 0,
        weap => [qw(bow dagger)], start => 'bow', hold => 'lodge', style => 'volley', join => 'hire',
        d => 'Bow, boots and patience. Sees farther and walks quieter.', ab => [
        [1, 'Aimed Shot', 4, 'one', { mul => 1.7 }, 'Wait. Breathe. Loose.'],
        [3, 'Thornsnare', 5, 'one', { mul => 0.9, el => 'nature', fx => ['chill', 90, 3] }, 'Roots drag at the foe.'],
        [5, 'Arrow Storm', 8, 'all', { mul => 0.95 }, 'Darken the sky a little.'],
        [8, 'Camouflage', 7, 'self', { heal => 0.12, self => ['evade', 3] }, 'Become scenery.'],
        [12, 'Serpent Barb', 11, 'one', { mul => 1.7, el => 'nature', fx => ['poison', 100, 4] }, 'A long, green death.'],
        [16, 'Heartseeker', 17, 'one', { mul => 3.4 }, 'There is only one arrow.']] },
    rogue => { n => 'Rogue', key => 'agi', hp => 26, hpl => 8, fp => 12, fpl => 3, arm => 1, shield => 0,
        weap => [qw(dagger sword)], start => 'dagger', hold => 'manor', style => 'ambush', join => 'hire',
        d => 'Knives, locks and exits. Fragile, fast, and rarely fair. Finds and disarms traps, picks locks, and from level 3 fights with two blades.', ab => [
        [1, 'Backstab', 4, 'one', { mul => 1.7 }, 'Kidneys are a weak point.'],
        [3, 'Smoke', 5, 'self', { self => ['evade', 3] }, 'Much harder to hit for 3 turns.'],
        [5, 'Lacerate', 7, 'one', { mul => 1.2, fx => ['bleed', 100, 4] }, 'A wound that keeps working.'],
        [8, 'Fan of Knives', 9, 'all', { mul => 0.95, fx => ['bleed', 35, 3] }, 'One for everybody.'],
        [12, 'Quicksilver', 12, 'self', { self => ['haste', 3] }, 'Act twice each turn.'],
        [16, 'Coup de Grace', 16, 'one', { mul => 2.4, exec => 2.0 }, 'End it.']] },
    mage => { n => 'Mage', far => 1, key => 'wit', hp => 23, hpl => 7, fp => 20, fpl => 5, arm => 0, shield => 0,
        weap => [qw(staff wand)], start => 'staff', hold => 'tower', style => 'spell', join => 'drift',
        d => 'Glass bones, terrible fire. The strongest spells in the land.', ab => [
        [1, 'Cinderbolt', 4, 'one', { mul => 1.8, el => 'fire', fx => ['burn', 30, 3] }, 'A bolt of clinging flame.'],
        [3, 'Mage Armour', 10, 'self', { boon => 'magearm' }, 'Woven air, buttoned to the neck.'],
        [5, 'Burning Runes', 12, 'self', { boon => 'runes' }, 'Whatever strikes you reads them, briefly.'],
        [8, 'Chain Storm', 12, 'all', { mul => 1.3, el => 'storm' }, 'Lightning, introduced to everyone.'],
        [12, 'Slow Hour', 14, 'all', { mul => 0.5, el => 'arcane', fx => ['stun', 55, 1] }, 'Time stumbles.'],
        [16, 'Starfall', 24, 'all', { mul => 2.2, el => 'arcane' }, 'Point at the sky. Point at them.']] },
    cleric => { n => 'Cleric', healer => 1, far => 1, key => 'spi', hp => 27, hpl => 8, fp => 17, fpl => 4, arm => 2, shield => 1,
        weap => [qw(mace staff)], start => 'mace', hold => 'temple', style => 'choir', join => 'drift',
        d => 'Keeper of the last lamps. Mends, wards and endures.', ab => [
        [1, 'Mend', 5, 'self', { heal => 0.32 }, 'Restore 32% of your health.'],
        [1, 'Lamplight', 4, 'one', { mul => 1.6, el => 'holy' }, 'A lance of clean light.'],
        [5, 'Lamp\'s Blessing', 12, 'self', { boon => 'lamp' }, 'A small light that walks a step ahead of you.'],
        [8, 'Sunburst', 11, 'all', { mul => 1.15, el => 'holy' }, 'Noon, all at once.'],
        [12, 'Vigil', 16, 'self', { boon => 'vigil' }, 'Somebody, somewhere, is staying awake for you.'],
        [16, 'Wrath of Lamps', 20, 'all', { mul => 1.8, el => 'holy', fx => ['burn', 60, 3] }, 'Mercy has a limit.']] },
    shaman => { n => 'Shaman', healer => 1, far => 1, key => 'spi', hp => 27, hpl => 8, fp => 16, fpl => 4, arm => 2, shield => 0,
        weap => [qw(staff axe)], start => 'staff', hold => 'lodge', style => 'hex', join => 'drift',
        d => 'Speaks with storm, bone and root. They speak back.', ab => [
        [1, 'Storm Lash', 4, 'one', { mul => 1.65, el => 'storm' }, 'A whip of blue-white light.'],
        [3, 'Spirit Balm', 6, 'self', { heal => 0.16, self => ['regen', 4] }, 'Ancestors stitch the wound.'],
        [5, 'Bramble Coat', 12, 'self', { boon => 'bramble' }, 'It grows as you walk, and it does not like being touched.'],
        [8, 'Wolf Skin', 14, 'self', { boon => 'wolf' }, 'Something else looks out of your eyes.'],
        [12, 'Earthwrath', 13, 'all', { mul => 1.45, el => 'nature', fx => ['stun', 25, 1] }, 'The ground objects.'],
        [16, 'Thunderhead', 20, 'one', { mul => 3.4, el => 'storm', fx => ['stun', 40, 1] }, 'The whole storm, one address.']] },
    necromancer => { n => 'Necromancer', far => 1, key => 'wit', hp => 24, hpl => 8, fp => 18, fpl => 5, arm => 1, shield => 0,
        weap => [qw(scythe staff)], start => 'scythe', hold => 'barrow', style => 'horde', join => 'raise',
        d => 'Death is a door, and you have the key, a scythe and a schedule.', ab => [
        [1, 'Grave Touch', 4, 'one', { mul => 1.45, el => 'shadow', drain => 0.3 }, 'Steal warmth. Heal from the harm.'],
        [3, 'Blood Pact', 10, 'self', { boon => 'pact' }, 'Signed in triplicate, all of it yours.'],
        [5, 'Bone Armour', 12, 'self', { boon => 'bonearm' }, 'Ribs, mostly. Not yours.'],
        [8, 'Wail', 11, 'all', { mul => 1.05, el => 'shadow', fx => ['weak', 60, 3] }, 'All your dead speak at once.'],
        [12, 'Soul Harvest', 14, 'all', { mul => 1.1, el => 'shadow', drain => 0.2 }, 'Reap the row.'],
        [16, 'Unmake', 20, 'one', { mul => 3.0, el => 'shadow', exec => 1.0 }, 'There was never anyone there.']] },
);

# Lasting spells: n name, h hours, b: bonus => [base, more per level]. Kept in {boon}{key} = hours left.
our %BOON = (
    magearm => { n => 'Mage Armour', h => 24, b => { arm => [4, 1.2], ward => [6, 0] } },
    runes   => { n => 'Burning Runes', h => 12, b => { thorn => [3, .9] } },
    lamp    => { n => 'Lamp\'s Blessing', h => 24, b => { pow => [8, 0], dodge => [3, 0] } },
    vigil   => { n => 'Vigil', h => 12, b => { regen => [2, .5], arm => [2, .5] } },
    bramble => { n => 'Bramble Coat', h => 24, b => { arm => [3, .7], thorn => [2, .4] } },
    wolf    => { n => 'Wolf Skin', h => 12, b => { pow => [10, 0], crit => [5, 0] } },
    pact    => { n => 'Blood Pact', h => 12, b => { leech => [6, 0], pow => [10, 0] } },
    bonearm => { n => 'Bone Armour', h => 24, b => { arm => [4, 1], thorn => [1, .3] } },
);

# ---------------------------------------------------------------- callings
# race => class => [your title, singular follower, plural, how they find you]
our %CALLING = (
    human => {
        warrior => ['Captain of the Guard', 'guardsman', 'guardsmen', 'The magistrate hands you a ring of keys and a barracks full of bored young guards.'],
        paladin => ['Knight-Commander', 'squire', 'squires', 'Squires in borrowed mail kneel in the road until you agree to teach them.'],
        ranger  => ['Warden of the Marches', 'outrider', 'outriders', 'Border riders with no paymaster ask whose colours you carry.'],
        rogue   => ['Guildmaster', 'cutpurse', 'cutpurses', 'You catch a pickpocket. She offers you her whole street.'],
        mage    => ['Magister', 'apprentice', 'apprentices', 'Three apprentices arrive, singed, clutching letters from their last master\'s executor.'],
        cleric  => ['Prior of the Lamp', 'lay brother', 'lay brethren', 'Pilgrims follow your lantern for three days before one dares to speak.'],
        shaman  => ['Hedge-King', 'hedgefolk', 'hedgefolk', 'Barefoot folk step out of the hawthorn and call you by a name you never told anyone.'],
        necromancer => ['Lord of the Potter\'s Field', 'risen', 'risen', 'The paupers\' graveyard opens like a door. They would like work.'] },
    elf => {
        warrior => ['Blade of the Long Watch', 'blade-dancer', 'blade-dancers', 'Silent swords fall into step beside you without breaking stride.'],
        paladin => ['Starsworn', 'star-knight', 'star-knights', 'Knights whose order died a century ago ask you to begin it again.'],
        ranger  => ['Lord of the Green Silence', 'greenwatcher', 'greenwatchers', 'You notice the archers in the trees. They have been there for a week.'],
        rogue   => ['The Moth King', 'moth', 'moths', 'Grey-cloaked thieves leave you a gift: everything you lost last year.'],
        mage    => ['Archivist of Stars', 'star-reader', 'star-readers', 'Star-readers unroll a chart. Your birth is on it, circled twice.'],
        cleric  => ['Keeper of the White Tree', 'chorister', 'choristers', 'A choir finishes a hymn you were humming.'],
        shaman  => ['Voice of the Elderwood', 'dryad', 'dryads', 'Bark splits. Something with leaves for hair curtseys.'],
        necromancer => ['The Pale Regent', 'courtier shade', 'courtier shades', 'A dead court bows, rustling, and resumes its gossip around you.'] },
    dwarf => {
        warrior => ['Thane of the Shieldwall', 'shieldbearer', 'shieldbearers', 'Clanless shieldbearers bang their axes together until you say yes.'],
        paladin => ['Oathmaster', 'oathsworn', 'oathsworn', 'They carve your name in stone first and ask permission after.'],
        ranger  => ['Tunnel-Marshal', 'deep scout', 'deep scouts', 'Scouts with lamp-black faces surface at your campfire, asking for stew.'],
        rogue   => ['Master of Locks', 'delver', 'delvers', 'The crew that broke the Bank of Khar needs a brain. You have one.'],
        mage    => ['Runelord', 'rune-smith', 'rune-smiths', 'Rune-smiths bring you a broken anvil. You mend it by reading it aloud.'],
        cleric  => ['High Anvil-Priest', 'forge-acolyte', 'forge-acolytes', 'Acolytes carry a coal from a dead forge. It flares near you.'],
        shaman  => ['Stone-Speaker', 'stone-singer', 'stone-singers', 'The mountain hums. A dozen beards hum with it, looking at you.'],
        necromancer => ['Warden of Ancestors', 'tomb-guard', 'tomb-guards', 'Your great-grandfather climbs out of his cairn to complain, and stays.'] },
    orc => {
        warrior => ['Warchief', 'reaver', 'reavers', 'You beat their champion. The rest shrug and pick up your bags.'],
        paladin => ['Ash-Oath Champion', 'redeemed', 'redeemed', 'Raiders lay down their skull-poles and ask what mercy costs.'],
        ranger  => ['Pack Lord', 'wolf-rider', 'wolf-riders', 'The wolves choose you first. The riders come with the wolves.'],
        rogue   => ['Knife-Mother\'s Heir', 'throat-cutter', 'throat-cutters', 'The Knife-Mother is dead. Her crew find your work acceptable.'],
        mage    => ['Flame-Tongue', 'spark-caller', 'spark-callers', 'Young orcs beaten for reading come to you with stolen books.'],
        cleric  => ['Drum-Priest', 'drummer', 'drummers', 'Drums answer yours across the valley, then walk over.'],
        shaman  => ['Prophet of the Red Moon', 'cultist', 'cultists', 'Masked cultists paint your face on a cliff and wait beneath it.'],
        necromancer => ['Skull-Tyrant', 'bone reaver', 'bone reavers', 'An old battlefield remembers it was not finished.'] },
    halfling => {
        warrior => ['Sheriff of the Shires', 'bounder', 'bounders', 'Bounders with cudgels and excellent sandwiches report for duty.'],
        paladin => ['Knight of the Hearthstone', 'hearthguard', 'hearthguards', 'Someone\'s aunt has sewn a banner. Someone\'s cousins stand under it.'],
        ranger  => ['Master of the Hunt', 'poacher', 'poachers', 'Every poacher in the county takes off his hat.'],
        rogue   => ['Boss of the Barrel Road', 'burglar', 'burglars', 'The burglars left a card. It says they accept.'],
        mage    => ['Conjurer-at-Large', 'prestidigitator', 'prestidigitators', 'A troupe of fairground conjurers would like to learn the real thing.'],
        cleric  => ['Abbot of the Full Table', 'almoner', 'almoners', 'You fed one beggar. His whole order has come to help cook.'],
        shaman  => ['Bee-Speaker', 'bee-warden', 'bee-wardens', 'The hives have voted. The wardens simply follow the bees.'],
        necromancer => ['Undertaker General', 'departed uncle', 'departed uncles', 'Your late uncles sit up, straighten their waistcoats and ask about supper.'] },
    goblin => {
        warrior => ['Boss of Bosses', 'bruiser', 'bruisers', 'You are the tallest goblin here. That is the entire constitution.'],
        paladin => ['Saint of the Scrapheap', 'tin knight', 'tin knights', 'Goblins in saucepan helms swear by your boots.'],
        ranger  => ['Beast-Whistler', 'beast-herd', 'beast-herds', 'Your whistle brings forty small riders on things with too many teeth.'],
        rogue   => ['King of Thieves', 'sneak', 'sneaks', 'They stole you a crown. It is still warm.'],
        mage    => ['Grand Explodomancer', 'fuse-lighter', 'fuse-lighters', 'Goblins with no eyebrows gaze at you with love.'],
        cleric  => ['Pontiff of Lost Things', 'button-monk', 'button-monks', 'Monks bring offerings: buttons, keys, one left shoe. Yours.'],
        shaman  => ['Mushroom Oracle', 'spore-cultist', 'spore-cultists', 'The mushrooms told them to come. The mushrooms told you, too.'],
        necromancer => ['Rag-and-Bone King', 'patchwork', 'patchworks', 'You only sewed one together. It sewed the others.'] },
    emberkin => {
        warrior => ['Marshal of Coals', 'coal-guard', 'coal-guards', 'Soot-faced soldiers light their torches from your breath.'],
        paladin => ['Keeper of the Tenth Hearth', 'flamesworn', 'flamesworn', 'There were nine Hearths. They have decided you are another.'],
        ranger  => ['Lord of Smoke', 'smokejack', 'smokejacks', 'Trackers come in from the burned woods, following your warmth.'],
        rogue   => ['Prince of Cinders', 'fire-thief', 'fire-thieves', 'Thieves who steal only flame offer you a match, solemnly.'],
        mage    => ['Pyrarch', 'ember-scribe', 'ember-scribes', 'Scribes ask you to dictate. The ink catches fire. They applaud.'],
        cleric  => ['Bearer of the Last Light', 'lamplighter', 'lamplighters', 'Behind you, all along the road, someone has been lighting lamps.'],
        shaman  => ['Ash-Seer', 'ash-dancer', 'ash-dancers', 'Dancers circle your cold campfire until it is no longer cold.'],
        necromancer => ['The Unextinguished', 'cinder-wight', 'cinder-wights', 'Skeletons sit up in the ash, each with a small coal where the heart was.'] },
);
# Followers earn new names: once they are seasoned, and again as legends. one|many|one|many; the many are
# at most 15 long, to fit the panel.
our %RISE = (
    human => { warrior => 'man-at-arms|men-at-arms|banneret|bannerets', paladin => 'knight errant|knights errant|lion knight|lion knights',
        ranger => 'marcher|marchers|far-rider|far-riders', rogue => 'shadowhand|shadowhands|nameless|nameless', mage => 'adept|adepts|battle-mage|battle-mages',
        cleric => 'lantern monk|lantern monks|lamp saint|lamp saints', shaman => 'thornfolk|thornfolk|oakfolk|oakfolk', necromancer => 'grave knight|grave knights|unforgotten|unforgotten' },
    elf => { warrior => 'storm-dancer|storm-dancers|sword-poet|sword-poets', paladin => 'moon-knight|moon-knights|dawn-knight|dawn-knights',
        ranger => 'leafshadow|leafshadows|silent one|silent ones', rogue => 'night-moth|night-moths|death\'s-head|death\'s-heads', mage => 'star-weaver|star-weavers|comet-caller|comet-callers',
        cleric => 'cantor|cantors|white voice|white voices', shaman => 'elder dryad|elder dryads|walking oak|walking oaks', necromancer => 'pale duke|pale dukes|grave prince|grave princes' },
    dwarf => { warrior => 'shieldbreaker|shieldbreakers|ironbeard|ironbeards', paladin => 'oathkeeper|oathkeepers|living oath|living oaths',
        ranger => 'dark-walker|dark-walkers|lampless one|lampless ones', rogue => 'lockbreaker|lockbreakers|vault-ghost|vault-ghosts', mage => 'rune-binder|rune-binders|thunder-smith|thunder-smiths',
        cleric => 'hammer-priest|hammer-priests|anvil saint|anvil saints', shaman => 'stone-shaper|stone-shapers|mountain-voice|mountain-voices', necromancer => 'tomb-thane|tomb-thanes|old king|old kings' },
    orc => { warrior => 'red reaver|red reavers|doom-reaver|doom-reavers', paladin => 'ash-sworn|ash-sworn|unburnt|unburnt',
        ranger => 'dire-rider|dire-riders|alpha|alphas', rogue => 'heart-cutter|heart-cutters|last whisper|last whispers', mage => 'flame-caller|flame-callers|pyre-tongue|pyre-tongues',
        cleric => 'war-drummer|war-drummers|thunderer|thunderers', shaman => 'blood-seer|blood-seers|moon-mad|moon-mad', necromancer => 'skull reaver|skull reavers|bone colossus|bone colossi' },
    halfling => { warrior => 'gatekeeper|gatekeepers|shire-lion|shire-lions', paladin => 'kettle knight|kettle knights|hearth-hero|hearth-heroes',
        ranger => 'stag-stalker|stag-stalkers|royal poacher|royal poachers', rogue => 'master burglar|master burglars|dragon-robber|dragon-robbers', mage => 'illusionist|illusionists|actual wizard|actual wizards',
        cleric => 'feast-warden|feast-wardens|saint of pies|saints of pies', shaman => 'hive-speaker|hive-speakers|queen\'s own|queen\'s own', necromancer => 'great-uncle|great-uncles|grand ancestor|grand ancestors' },
    goblin => { warrior => 'big bruiser|big bruisers|boss bruiser|boss bruisers', paladin => 'copper knight|copper knights|gilt knight|gilt knights',
        ranger => 'beast-rider|beast-riders|monster-herd|monster-herds', rogue => 'super-sneak|super-sneaks|nobody|nobodies', mage => 'bomb-juggler|bomb-jugglers|crater-maker|crater-makers',
        cleric => 'sock-abbot|sock-abbots|spoon saint|spoon saints', shaman => 'cap-bearer|cap-bearers|walking morel|walking morels', necromancer => 'double-stitch|double-stitches|masterpiece|masterpieces' },
    emberkin => { warrior => 'blaze-guard|blaze-guards|furnace lord|furnace lords', paladin => 'pyre-knight|pyre-knights|tenth flame|tenth flames',
        ranger => 'cinderjack|cinderjacks|wildfire|wildfires', rogue => 'sun-thief|sun-thieves|dawn-thief|dawn-thieves', mage => 'flame-scribe|flame-scribes|ash-prophet|ash-prophets',
        cleric => 'beacon-keeper|beacon-keepers|lighthouse|lighthouses', shaman => 'flame-dancer|flame-dancers|phoenix|phoenixes', necromancer => 'ember-wight|ember-wights|undying coal|undying coals' },
);
# soak: chance that a foe aims at them instead of you
our %STYLE = (
    guard  => { hp => 1.25, dmg => 0.95, soak => 48, d => 'They hold the line and take blows meant for you.' },
    volley => { hp => 0.85, dmg => 1.20, soak => 25, d => 'They loose arrows from behind you.' },
    ambush => { hp => 0.85, dmg => 1.25, soak => 25, d => 'They strike from the flanks and may cause bleeding.' },
    spell  => { hp => 0.75, dmg => 0.80, soak => 22, d => 'Their small magics hit every foe at once.' },
    choir  => { hp => 0.95, dmg => 0.70, soak => 32, d => 'They mend you each turn.' },
    hex    => { hp => 0.95, dmg => 0.90, soak => 32, d => 'Their curses sap the strength of foes.' },
    horde  => { hp => 1.00, dmg => 0.75, soak => 50, d => 'They shamble in front. They do not mind.' },
);
our @RANKS = (['green', 0, 1.0], ['blooded', 12, 1.15], ['seasoned', 30, 1.3], ['veteran', 60, 1.5], ['fabled', 110, 1.75]);

# Skills of followers, by the hero's class, and of companions (pet): [key, name, d(efence) or a(ttack),
# text, value at level 1-3, effect, element, words for the log]. A key means the same skill in every list.
# Effects of follower skills: wall less harm to them; evade blows at them miss; cover they draw more blows;
# shield stops blows at you; medic; prayer heals you; opening hits all in round one; bolt and burst, one turn
# in four, hit the strongest or all; slow, stun, weak, poison. Points come at each number of won battles in @SKILL_AT.
our @SKILL_AT = (5, 12, 20, 30, 45, 60, 85, 110, 145);    # so level 10 is the highest
our %SKILL_FROM = (d => [2, 4, 7], a => [2, 5, 8]);    # the level that opens the first, second and third of each kind
my $MEDIC = ['medic', 'Field Medic', 'd', 'After a fight, each of the newly wounded has a %d%% chance to be back up at once.', 15, 25, 40, 'medic'];
our %SKILL = (
    warrior => [
        ['lock', 'Lock Shields', 'd', 'Blows that land on them do %d%% less harm.', 10, 18, 25, 'wall'],
        ['guard', 'Bodyguard', 'd', 'They step in front of %d%% more of the blows meant for you.', 6, 10, 15, 'cover'],
        ['walkoff', 'Walk It Off', 'd', 'After a fight, each of the newly wounded has a %d%% chance to insist it is only a scratch.', 15, 25, 40, 'medic'],
        ['cry', 'War Cry', 'a', 'Each turn, a %d%% chance to shake the strongest foe: 30%% less damage for two turns.', 12, 18, 24, 'weak'],
        ['cleave', 'Cleave', 'a', 'One turn in four, wide swings hit every foe for %d%% of their damage.', 25, 38, 50, 'burst', 'phys', 'cleave into'],
        ['charge', 'Charge', 'a', 'In the first round they run at every foe for %d%% of their damage.', 25, 40, 55, 'opening', 'phys', 'charge']],
    paladin => [
        ['wall', 'Shield Wall', 'd', 'Blows that land on them do %d%% less harm.', 10, 18, 25, 'wall'],
        $MEDIC,
        ['prayer', 'Battle Prayer', 'd', 'Heals you for %.1f%% of your health every turn.', 0.8, 1.4, 2, 'prayer', '', 'pray'],
        ['smite', 'Smite', 'a', 'One turn in four, a second blow of holy fire for %d%% of their damage.', 45, 70, 95, 'bolt', 'holy', 'smite'],
        ['volley', 'Opening Volley', 'a', 'In the first round they also hit every foe for %d%% of their damage.', 25, 40, 55, 'opening', 'phys', 'open with a volley at'],
        ['hamstring', 'Hamstring', 'a', 'Each turn, a %d%% chance to slow a foe, which may then lose its turn.', 10, 16, 22, 'slow']],
    ranger => [
        ['bark', 'Barkskin', 'd', 'Their skin turns to bark: blows that land on them do %d%% less harm.', 10, 18, 25, 'wall'],
        ['camo', 'Camouflage', 'd', 'Blows aimed at them have a %d%% chance to hit nothing but leaves.', 10, 18, 25, 'evade'],
        $MEDIC,
        ['snipe', 'Snipe', 'a', 'One turn in four, a careful shot at the strongest foe for %d%% of their damage.', 45, 70, 95, 'bolt', 'phys', 'snipe'],
        ['hail', 'Hail of Arrows', 'a', 'One turn in four, arrows hit every foe for %d%% of their damage.', 25, 38, 50, 'burst', 'phys', 'rain arrows on'],
        ['sky', 'Blacken the Sky', 'a', 'In the first round every bow looses at once: all foes take %d%% of their damage.', 25, 40, 55, 'opening', 'phys', 'blacken the sky above']],
    rogue => [
        ['smoke', 'Smoke Bomb', 'd', 'Blows aimed at them have a %d%% chance to hit only smoke.', 10, 18, 25, 'evade'],
        ['decoy', 'Decoy', 'd', 'A blow meant for you has a %d%% chance to hit your hat on a stick instead.', 5, 8, 12, 'shield', '', 'Your hat, on a stick, fools'],
        ['surgeon', 'Back-Alley Surgeon', 'd', 'After a fight, each of the newly wounded has a %d%% chance to be sewn up at once, no questions asked.', 15, 25, 40, 'medic'],
        ['venom', 'Poisoned Blades', 'a', 'Each turn, a %d%% chance to poison the strongest foe for three turns.', 15, 22, 30, 'poison'],
        ['backstab', 'From Behind', 'a', 'One turn in four, a knife in the back of the strongest foe for %d%% of their damage.', 45, 70, 95, 'bolt', 'phys', 'backstab'],
        ['caltrops', 'Caltrops', 'a', 'Each turn, a %d%% chance to slow a foe, which may then lose its turn.', 10, 16, 22, 'slow']],
    mage => [
        ['shield', 'Shield', 'd', 'A blow meant for you has a %d%% chance to stop on a pane of light.', 5, 8, 12, 'shield', '', 'A pane of light stops'],
        ['armour', 'Mage Armour', 'd', 'Blows that land on them do %d%% less harm.', 10, 18, 25, 'wall'],
        ['blur', 'Blur', 'd', 'Blows aimed at them have a %d%% chance to miss.', 10, 18, 25, 'evade'],
        ['grasp', 'Shocking Grasp', 'a', 'Each turn, a %d%% chance to stun a foe.', 5, 8, 12, 'stun'],
        ['lightning', 'Lightning', 'a', 'One turn in four, a bolt of storm hits the strongest foe for %d%% of their damage.', 45, 70, 95, 'bolt', 'storm', 'call lightning on'],
        ['fireball', 'Fireball', 'a', 'One turn in four, fire hits every foe for %d%% of their damage.', 25, 38, 50, 'burst', 'fire', 'throw a fireball at']],
    cleric => [
        ['sanctuary', 'Sanctuary', 'd', 'A blow meant for you has a %d%% chance to think better of it.', 5, 8, 12, 'shield', '', 'A quiet light turns aside'],
        ['hymn', 'Hymn of Mending', 'd', 'Their singing heals you for a further %.1f%% of your health every turn.', 0.8, 1.4, 2, 'prayer', '', 'sing'],
        ['hands', 'Gentle Hands', 'd', 'After a fight, each of the newly wounded has a %d%% chance to be healed at once.', 15, 25, 40, 'medic'],
        ['bell', 'Toll the Bell', 'a', 'Each turn, a %d%% chance that the bell stuns a foe.', 5, 8, 12, 'stun'],
        ['flame', 'Sacred Flame', 'a', 'One turn in four, holy fire falls on the strongest foe for %d%% of their damage.', 45, 70, 95, 'bolt', 'holy', 'call down a flame on'],
        ['dawn', 'Break of Dawn', 'a', 'In the first round a holy light burns every foe for %d%% of their damage.', 25, 40, 55, 'opening', 'holy', 'raise the dawn on']],
    shaman => [
        ['totem', 'Earth Totem', 'd', 'Blows that land on them do %d%% less harm.', 10, 18, 25, 'wall'],
        ['rain', 'Healing Rain', 'd', 'Heals you for %.1f%% of your health every turn.', 0.8, 1.4, 2, 'prayer', '', 'call the rain'],
        ['veil', 'Spirit Veil', 'd', 'Blows aimed at them have a %d%% chance to pass through an ancestor instead.', 10, 18, 25, 'evade'],
        ['roots', 'Strangling Roots', 'a', 'Each turn, a %d%% chance to slow a foe, which may then lose its turn.', 10, 16, 22, 'slow'],
        ['serpent', 'Serpent Spirit', 'a', 'Each turn, a %d%% chance to poison the strongest foe for three turns.', 15, 22, 30, 'poison'],
        ['tempest', 'Call the Tempest', 'a', 'One turn in four, storm hits every foe for %d%% of their damage.', 25, 38, 50, 'burst', 'storm', 'call the tempest on']],
    necromancer => [
        ['bones', 'Bone Wall', 'd', 'A blow meant for you has a %d%% chance to break on a wall of bone.', 5, 8, 12, 'shield', '', 'A wall of bone stops'],
        ['stitch', 'Stitch Together', 'd', 'After a fight, each of the newly broken has a %d%% chance to be put back in roughly the right order.', 15, 25, 40, 'medic'],
        ['tithe', 'Life Tithe', 'd', 'What they take, they share: heals you for %.1f%% of your health every turn.', 0.8, 1.4, 2, 'prayer', '', 'pay the tithe'],
        ['grave', 'Grave Chill', 'a', 'Each turn, a %d%% chance to slow a foe, which may then lose its turn.', 10, 16, 22, 'slow'],
        ['burst', 'Corpse Burst', 'a', 'One turn in four, one of the spares explodes: shadow hits every foe for %d%% of their damage.', 25, 38, 50, 'burst', 'shadow', 'burst a corpse beside'],
        ['reach', 'Grasping Hands', 'a', 'In the first round hands come up through the ground: every foe takes %d%% of their damage.', 25, 40, 55, 'opening', 'phys', 'reach up through the ground at']],
    pet => [
        ['growl', 'Growl', 'd', 'Each turn, a %d%% chance to weaken the strongest foe: 30%% less damage for two turns.', 15, 25, 35],
        ['protect', 'Protect', 'd', 'Steps in front of %d%% more of the blows meant for you.', 6, 10, 15],
        ['lick', 'Lick Wounds', 'd', 'After a victory, heals itself and you by %d%%.', 4, 7, 10],
        ['slash', 'Slash', 'a', 'Its attacks have a %d%% chance to leave a foe bleeding for three turns.', 20, 32, 45],
        ['throat', 'Go for the Throat', 'a', 'Does %d%% more damage to foes below a third of their health.', 25, 45, 65],
        ['knock', 'Knock Down', 'a', 'Its attacks have a %d%% chance to stun for a turn.', 6, 10, 14]],
);

# ---------------------------------------------------------------- biomes
# col: colour name; h: hours to cross; enc: encounter % per step
our @BIOMES = qw(meadow forest hills mire desert tundra mountain ash blight);
our %BIOME = (
    sea      => { n => 'The Cold Sea', c => '~', g => '~~.~', col => 'blue', h => 0 },
    road     => { n => 'Old Road', c => '=', g => '::::', col => 'tan', h => 1, enc => 3 },
    meadow   => { n => 'Meadowland', c => '"', g => '".,\'', col => 'lime', h => 1, enc => 5, site => 'crypt' },
    forest   => { n => 'Elderwood', c => 'T', g => 'T&T%', col => 'green', h => 2, enc => 8, site => 'root' },
    hills    => { n => 'Barrow Hills', c => 'n', g => 'nn.n', col => 'olive', h => 2, enc => 7, site => 'crypt' },
    mire     => { n => 'Weeping Mire', c => ';', g => ';,;"', col => 'teal', h => 3, enc => 9, site => 'sunken' },
    desert   => { n => 'Glass Waste', c => '.', g => '. .-', col => 'yellow', h => 2, enc => 7, site => 'tomb' },
    tundra   => { n => 'Frostreach', c => '*', g => '* .*', col => 'ice', h => 2, enc => 7, site => 'ice' },
    mountain => { n => 'Skyteeth', c => '^', g => '^^A^', col => 'grey', h => 4, enc => 8, site => 'mine' },
    ash      => { n => 'Ashfall', c => '%', g => '%,.%', col => 'red', h => 2, enc => 9, site => 'forge' },
    blight   => { n => 'The Unlit Lands', c => '#', g => '#,x#', col => 'purple', h => 2, enc => 11, site => 'crypt' },
);

# ---------------------------------------------------------------- monsters
our %FAMILY = (
    beast     => { weak => 'fire' },
    undead    => { weak => 'holy', res => 'shadow' },
    folk      => { weak => 'shadow' },
    spirit    => { weak => 'arcane', res => 'phys' },
    fiend     => { weak => 'holy', res => 'fire' },
    plant     => { weak => 'fire', res => 'nature' },
    construct => { weak => 'storm', res => 'nature' },
    dragon    => { weak => 'arcane', res => 'fire' },
    insect    => { weak => 'frost' },
);
# [name, health x, damage x, family, special [name, element, x, status fx]]
our %MONSTER = (
    meadow => [['field wolf', .9, .9, 'beast'], ['highwayman', 1, 1, 'folk'], ['giant hornet', .6, 1.1, 'insect', ['stings', 'nature', .8, ['poison', 60, 3]]],
        ['scarecrow', 1.1, .9, 'construct', ['stares emptily at', 'shadow', .5, ['weak', 70, 2]]], ['plough-wight', 1.2, 1, 'undead']],
    forest => [['dire boar', 1.2, 1, 'beast', ['gores', 'phys', 1.5]], ['wood-hag', .9, 1.1, 'fiend', ['curses', 'shadow', .8, ['weak', 70, 3]]], ['strangleroot', 1.4, .8, 'plant', ['entangles', 'nature', .8, ['chill', 70, 2]]],
        ['web-widow', .8, 1.1, 'insect', ['bites', 'nature', .9, ['poison', 70, 3]]], ['outlaw archer', .8, 1.2, 'folk']],
    hills  => [['barrow-wight', 1.1, 1, 'undead', ['chills', 'frost', .9, ['chill', 50, 2]]], ['hill brute', 1.6, 1.1, 'folk', ['smashes', 'phys', 1.6]], ['cairn hound', .8, 1.1, 'beast'],
        ['standing stone', 1.7, .8, 'construct'], ['bone piper', .8, .9, 'undead', ['pipes a dirge at', 'shadow', .8, ['weak', 80, 3]]]],
    mire   => [['bog-drowned', 1.1, .9, 'undead'], ['mire leech', .8, 1, 'insect', ['drains', 'nature', 1, ['bleed', 60, 3]]], ['will-o-wisp', .6, 1.2, 'spirit', ['sears', 'storm', 1.3]],
        ['marsh hydra', 1.7, 1.1, 'dragon', ['spits on', 'nature', 1, ['poison', 70, 3]]], ['toad-cultist', .9, 1, 'folk']],
    desert => [['glass scorpion', 1, 1.1, 'insect', ['stings', 'nature', 1, ['poison', 60, 3]]], ['dune reaver', 1, 1.1, 'folk'], ['sand djinn', 1, 1.2, 'spirit', ['scours', 'storm', 1.3]],
        ['mirror-self', .9, 1.2, 'construct'], ['sun-dried king', 1.3, 1, 'undead', ['withers', 'shadow', 1, ['weak', 60, 3]]]],
    tundra => [['snow lion', 1, 1.2, 'beast', ['pounces on', 'phys', 1.4]], ['ice troll', 1.6, 1.1, 'folk'], ['frost wraith', .8, 1.1, 'spirit', ['freezes', 'frost', 1.1, ['chill', 70, 2]]],
        ['frozen soldier', 1.1, 1, 'undead'], ['rime worm', 1.4, 1, 'dragon', ['breathes on', 'frost', 1.4]]],
    mountain => [['griffon', 1.1, 1.2, 'beast', ['rakes', 'phys', 1.1, ['bleed', 70, 3]]], ['stone giant', 1.9, 1.2, 'folk', ['hurls a boulder at', 'phys', 1.6]], ['cliff harpy', .8, 1.1, 'beast'],
        ['ore golem', 1.7, .9, 'construct'], ['storm drake', 1.3, 1.2, 'dragon', ['blasts', 'storm', 1.5]]],
    ash    => [['cinder imp', .6, 1.2, 'fiend', ['ignites', 'fire', .9, ['burn', 70, 3]]], ['magma hound', 1, 1.2, 'beast', ['breathes on', 'fire', 1.2, ['burn', 40, 3]]], ['obsidian knight', 1.4, 1.1, 'construct'],
        ['ash wyrm', 1.6, 1.2, 'dragon', ['engulfs', 'fire', 1.5]], ['slag priest', .9, 1.1, 'fiend', ['damns', 'shadow', 1.1, ['weak', 60, 3]]]],
    blight => [['unlit one', 1.1, 1.2, 'undead', ['darkens', 'shadow', 1.2, ['weak', 60, 3]]], ['hollow angel', 1.3, 1.3, 'spirit', ['unmakes', 'arcane', 1.4]], ['night-eater', 1.5, 1.2, 'fiend'],
        ['thing with your face', 1, 1.4, 'fiend', ['screams at', 'shadow', .8, ['stun', 45, 1]]], ['candle-snuffer', .9, 1.3, 'folk']],
);
# What each family leaves behind, rolled once for every foe at its own level.
# gold: coins, against an average foe. gear: % chance of an item, from these slots.
# shiny: % chance of a small valuable, paid as gold. brew: % chance of a draught from the list.
our %HAUL = (
    folk      => { gold => 1.5, gear => 18, slots => [qw(weapon weapon off head body hands feet)], shiny => 8, brew => 10, brews => [qw(heal heal bomb camp band)],
        things => ['a purse of clipped coins', 'a pair of loaded dice', 'a gold tooth', 'somebody else\'s wedding ring'] },
    undead    => { gold => 1.1, gear => 14, slots => [qw(weapon off head body ring neck)], shiny => 14, brew => 5, brews => [qw(salve heal)],
        things => ['the coins from its eyes', 'a tarnished grave-brooch', 'a silver coffin nail', 'a burial comb'] },
    fiend     => { gold => 1, gear => 13, slots => [qw(ring neck weapon cloak)], shiny => 14, brew => 9, brews => [qw(bomb focus)],
        things => ['a horn tipped with brass', 'a signed contract, void', 'a small hot coin', 'a black glass bead'] },
    construct => { gold => .7, gear => 13, slots => [qw(hands feet off weapon ring)], shiny => 26, brew => 3, brews => [qw(bomb)],
        things => ['a copper cog', 'a garnet eye', 'a rivet of true silver', 'a length of gold wire'] },
    dragon    => { gold => 1.5, gear => 18, slots => [qw(ring neck weapon body off)], shiny => 32, brew => 5, brews => [qw(heal focus)],
        things => ['a handful of bright scales', 'a half-melted goblet', 'a swallowed crown, dented', 'a warm ruby chip'] },
    spirit    => { gold => .4, gear => 12, slots => [qw(ring neck cloak)], shiny => 28, brew => 16, brews => [qw(focus focus salve)],
        things => ['a locket with no picture', 'a tear, set hard', 'a thread of moonlight', 'a bell that rings late'] },
    beast     => { gold => .3, gear => 9, slots => [qw(ring ring neck cloak)], shiny => 34, brew => 5, brews => [qw(heal)],
        things => ['a fine pelt', 'a swallowed signet', 'a bright collar buckle', 'a pair of good tusks'] },
    insect    => { gold => .3, gear => 9, slots => [qw(ring neck)], shiny => 34, brew => 8, brews => [qw(salve heal)],
        things => ['an iridescent wing-case', 'a silk-wrapped trinket', 'a bead of amber', 'a stinger like a needle'] },
    plant     => { gold => .3, gear => 8, slots => [qw(ring neck)], shiny => 24, brew => 26, brews => [qw(heal heal salve focus band)],
        things => ['a ring grown into a root', 'a seed like a pearl', 'a knot of heartwood', 'a lump of gold resin'] },
);
our @PREFIX = (['', 1, 1], ['', 1, 1], ['', 1, 1], ['', 1, 1], ['', 1, 1], ['young ', .8, .9], ['scarred ', 1.2, 1], ['frenzied ', .9, 1.25],
    ['armoured ', 1.35, .95], ['starving ', .75, 1.15]);
our %WARDEN = (
    forest   => { n => 'Old Mother Briar', lair => 'The Strangled Grove', fam => 'plant', sp => ['throttles', 'nature', 1.2, ['poison', 70, 3]], boon => ['vig', 'Emerald Ember'], d => 'She was the forest\'s nurse. The Hearth went out, and she kept nursing.' },
    mire     => { n => 'The Drowned Bishop', lair => 'Cathedral Under Water', fam => 'undead', sp => ['baptises', 'frost', 1.3, ['weak', 60, 3]], boon => ['spi', 'Pearl Ember'], d => 'His sermon has no breath in it, and no end.' },
    desert   => { n => 'Queen of Ten Thousand Mirrors', lair => 'The Palace of Glass', fam => 'construct', sp => ['reflects', 'arcane', 1.4, ['stun', 25, 1]], boon => ['pre', 'Golden Ember'], d => 'She asked the desert to show her true face. It is still showing her.' },
    tundra   => { n => 'Hraskir the Patient', lair => 'The Winter Tooth', fam => 'dragon', sp => ['breathes winter on', 'frost', 1.5, ['chill', 60, 2]], boon => ['agi', 'White Ember'], d => 'A dragon who decided to wait for the end of the world, and grew bored.' },
    mountain => { n => 'The Under-King of Khar', lair => 'Hall of Dead Forges', fam => 'construct', sp => ['hammers', 'phys', 1.7], boon => ['mig', 'Iron Ember'], d => 'The dwarves built a king who could not die. Then they all did.' },
    ash      => { n => 'Vashka, Saint of Burning', lair => 'The Red Basilica', fam => 'fiend', sp => ['immolates', 'fire', 1.4, ['burn', 90, 3]], boon => ['wit', 'Crimson Ember'], d => 'She tried to relight the Hearth with herself.' },
    king     => { n => 'The Unlit King', lair => 'The First Hearth', fam => 'undead', sp => ['snuffs out', 'shadow', 1.6, ['weak', 60, 3]], boon => ['spi', 'Last Ember'], d => 'He put the first fire out because he could not bear to see what it showed him.' },
);
our %ART = (
    beast     => ['  /\\_/\\  ', ' ( o.o ) ', ' /|vVv|\\ ', '/_|   |_\\'],
    undead    => ['   .-.   ', '  (o o)  ', '  |=|=|  ', ' /|_|_|\\ '],
    folk      => ['   _O_   ', '  /|#|\\/ ', '   |_|/  ', '   / \\   '],
    spirit    => ['   ,~.   ', '  ( " )~ ', '  ~) (~  ', '   ~~    '],
    fiend     => [' ^\\___/^ ', '  (> <)  ', ' /{www}\\ ', '  /   \\  '],
    plant     => ['  @%@%@  ', '  \\@|@/  ', ' ~~\\|/~~ ', '  /_|_\\  '],
    construct => ['  [___]  ', '  [o_o]  ', ' /[###]\\ ', '  [| |]  '],
    dragon    => ['   __/>  ', '  /o _}~ ', ' /##/~   ', '<#^#^\\__ '],
    insect    => [' \\_   _/ ', ' _(oOo)_ ', '/ (===) \\', '  /\\ /\\  '],
);
our %STATUS = (
    poison => ['Poison', 'lime'], burn => ['Burn', 'orange'], bleed => ['Bleed', 'red'], stun => ['Stun', 'yellow'],
    chill => ['Chill', 'ice'], weak => ['Weak', 'purple'], guard => ['Guard', 'white'], might => ['Might', 'orange'],
    regen => ['Regen', 'lime'], haste => ['Haste', 'yellow'], evade => ['Evade', 'teal'], ward => ['Ward', 'ice'],
);

# ---------------------------------------------------------------- items
# rarity: name, colour, quality multiple, affix range, value multiple
our @RARITY = (['Common', 'white', 1, 0, 0, 1], ['Fine', 'lime', 1.08, 1, 1, 1.8], ['Magic', 'ice', 1.15, 2, 2, 3.2],
    ['Rare', 'yellow', 1.22, 2, 3, 6], ['Epic', 'purple', 1.30, 3, 4, 11], ['Legendary', 'orange', 1.40, 4, 5, 22]);
our @SLOTS = qw(weapon off head body hands feet cloak neck ring);
our %WORN = (weapon => 'Wielded in the main hand', off => 'Held in the off hand', head => 'Worn on the head', body => 'Worn on the body', hands => 'Worn on the hands',
    feet => 'Worn on the feet', cloak => 'Worn over the shoulders', neck => 'Worn around the neck', ring => 'Worn on a finger');
our %SLOT_NAME = (weapon => 'Weapon', off => 'Off hand', head => 'Head', body => 'Body', hands => 'Hands',
    feet => 'Feet', cloak => 'Cloak', neck => 'Neck', ring => 'Ring');
# weapon type => [names, damage x, crit bonus]
# how far a weapon can strike on the dungeon map; anything else must be adjacent
our %REACH = (bow => 11, staff => 9, wand => 9, dagger => 5);
our %WEAPON = (
    sword  => [['shortsword', 'arming sword', 'longsword', 'falchion', 'bastard sword'], 1.00, 4],
    axe    => [['hatchet', 'bearded axe', 'war axe', 'greataxe'], 1.10, 0],
    mace   => [['cudgel', 'mace', 'flail', 'warhammer', 'morning star'], 1.04, 1],
    bow    => [['hunting bow', 'recurve bow', 'longbow', 'horn bow'], 1.03, 5],
    dagger => [['knife', 'dirk', 'stiletto', 'kris', 'main gauche'], 0.93, 12],
    staff  => [['gnarled staff', 'ash staff', 'rune staff', 'skull staff'], 1.02, 1],
    wand   => [['willow wand', 'bone wand', 'silver wand', 'sceptre'], 0.96, 7],
    scythe => [['sickle', 'reaping hook', 'scythe', 'war scythe'], 1.06, 3],
);
# armour weights 0..3 => [word, factor, names per slot]
our @WT = (
    ['cloth', .5, { head => ['hood', 'circlet', 'pointed hat'], body => ['robe', 'vestment', 'gown'], hands => ['wraps', 'silk gloves'], feet => ['slippers', 'sandals'] }],
    ['leather', .8, { head => ['cap', 'half-mask', 'hide hood'], body => ['jerkin', 'brigandine', 'hide coat'], hands => ['gloves', 'bracers'], feet => ['boots', 'soft boots'] }],
    ['mail', 1.1, { head => ['coif', 'kettle helm'], body => ['hauberk', 'scale shirt', 'ring mail'], hands => ['mail mitts', 'scale gloves'], feet => ['mail boots', 'shod boots'] }],
    ['plate', 1.4, { head => ['great helm', 'barbute', 'sallet'], body => ['breastplate', 'half plate', 'full harness'], hands => ['gauntlets'], feet => ['sabatons', 'greaves'] }],
);
our %ARMOUR_BASE = (body => 5, off => 4, head => 2.5, hands => 1.5, feet => 1.5, cloak => 1.2, neck => 0, ring => 0);
# stat => [label, base, per level, prefix name, suffix name, weight]
our %AFFIX = (
    mig => ['Might', 1, .14, 'Brutal', 'of the Bear', 6], agi => ['Agility', 1, .14, 'Quick', 'of the Hare', 6],
    vig => ['Vigour', 1, .14, 'Stout', 'of the Ox', 6], wit => ['Wits', 1, .14, 'Cunning', 'of the Owl', 6],
    spi => ['Spirit', 1, .14, 'Hallowed', 'of the Lamp', 6], pre => ['Presence', 1, .14, 'Lordly', 'of Banners', 4],
    hp => ['Health', 4, 2.0, 'Vital', 'of Long Life', 8], fp => ['Focus', 2, .7, 'Lucid', 'of Still Water', 6],
    crit => ['% critical', 2, .25, 'Keen', 'of Slaying', 5], dodge => ['% dodge', 2, .2, 'Blurred', 'of Smoke', 5],
    leech => ['% life steal', 2, .22, 'Thirsting', 'of the Leech', 3], thorn => ['thorns', 2, .8, 'Barbed', 'of Thorns', 4],
    gold => ['% gold', 8, 1, 'Gilded', 'of Greed', 4], xp => ['% experience', 3, .25, 'Studious', 'of the Scholar', 3],
    regen => ['health per turn', 1, .3, 'Mending', 'of the Spring', 4], pow => ['% power', 3, .45, 'Mighty', 'of Ruin', 6],
    ward => ['% spell ward', 4, .8, 'Warded', 'of Warding', 5], arm => ['Armour', 2, .7, 'Tempered', 'of the Tortoise', 5],
);
# how useful each bonus is in a fight, against an average one: sets prices
our %WORTH = (hp => 1.25, leech => 1.25, thorn => 1.25, regen => 1.2, vig => 1.15, pow => 1.15, arm => 1.1,
    crit => .95, xp => .95, gold => .9, ward => .8, fp => .8, pre => .8);
# named legendaries: name, slot, type (weapon type or armour weight), bonus keys, element, lore
our @UNIQUE = (
    ['Nightbreaker', 'weapon', 'sword', [qw(mig pow crit leech)], 'holy', 'It was forged at dawn and has never quite cooled.'],
    ['Widow\'s Argument', 'weapon', 'axe', [qw(mig pow hp thorn)], 'phys', 'She won.'],
    ['The Bell of Osmund', 'weapon', 'mace', [qw(mig spi pow hp)], 'holy', 'Each blow tolls once, for whom you would expect.'],
    ['Far Regret', 'weapon', 'bow', [qw(agi crit pow dodge)], 'storm', 'The arrow arrives a moment before the choice.'],
    ['Whisper & Sons', 'weapon', 'dagger', [qw(agi crit leech pow)], 'shadow', 'Family business. Established before counting.'],
    ['Root of the World', 'weapon', 'staff', [qw(spi wit pow regen fp)], 'nature', 'Plant it and stand well back.'],
    ['Comet\'s Finger', 'weapon', 'wand', [qw(wit pow crit fp)], 'arcane', 'Do not point it at anything you like.'],
    ['The Last Harvest', 'weapon', 'scythe', [qw(wit leech pow hp)], 'shadow', 'The field is everyone.'],
    ['Crown of the Unasked', 'head', 0, [qw(pre wit fp xp)], '', 'Nobody offered it. It came anyway.'],
    ['Helm of the Ninth Gate', 'head', 3, [qw(vig arm hp ward)], '', 'Eight gates fell. This one had someone in it.'],
    ['Coat of Many Knives', 'body', 1, [qw(agi thorn dodge crit)], '', 'Hugging is discouraged.'],
    ['Harness of the Sun Marshal', 'body', 3, [qw(mig vig arm hp ward)], '', 'Polished daily by a ghost who takes pride in it.'],
    ['Robe of Unwritten Stars', 'body', 0, [qw(wit spi fp ward pow)], '', 'New constellations appear after washing.'],
    ['Gloves of the Honest Thief', 'hands', 1, [qw(agi gold crit)], '', 'He returned everything except these.'],
    ['Boots of the Long Way Home', 'feet', 1, [qw(vig dodge regen)], '', 'They know the road. Let them.'],
    ['Cloak of Quiet Weather', 'cloak', 0, [qw(dodge ward agi hp)], '', 'It is always just about to rain, elsewhere.'],
    ['Heart-Coal', 'neck', 0, [qw(hp regen pow spi)], '', 'A chip of the Fourth Hearth, still beating.'],
    ['Ring of the Second Chance', 'ring', 0, [qw(vig hp leech regen)], '', 'Engraved inside: AGAIN.'],
);
# level 10 class relics: name, element, lore
our %RELIC = (
    warrior => ['Oathcleaver', 'phys', 'Your name is on the blade. It was there when you found it.'],
    paladin => ['Daybreak', 'holy', 'The head of the mace glows like a window at the end of a long road.'],
    ranger  => ['Heronwing', 'storm', 'The string hums a note only birds and you can hear.'],
    rogue   => ['Little Sister', 'phys', 'She is very sharp and she does not like strangers.'],
    mage    => ['The Argument Staff', 'arcane', 'It disagrees with physics, and has never lost.'],
    cleric  => ['Lantern-Crook', 'holy', 'The flame inside leans toward the lost.'],
    shaman  => ['Thunder\'s Knucklebone', 'storm', 'The sky wants it back. The sky can wait.'],
    necromancer => ['Gentle Reaper', 'shadow', 'The dead lean into it, like cats.'],
);
# level 8 class garments
our %GARB = (
    warrior => 'Lionheart Harness', paladin => 'Harness of the Vigil', ranger => 'Mantle of Fallen Leaves', rogue => 'Shadowstitched Jerkin',
    mage => 'Robe of the Seventh Circle', cleric => 'Vestments of the Lamp', shaman => 'Stormhide Coat', necromancer => 'Shroud of the Quiet Host');
# consumables: name, kind, power, base price, minimum level in shops, text
our %CONSUM = (
    heal1 => ['Red Draught', 'heal', .35, 18, 1, 'Restores 35% health'], heal2 => ['Crimson Philtre', 'heal', .65, 70, 7, 'Restores 65% health'],
    heal3 => ['Phoenix Tears', 'heal', 1, 210, 13, 'Restores all health'],
    focus => ['Blue Tonic', 'focus', .5, 30, 1, 'Restores half your focus'], bomb => ['Firebomb', 'bomb', 1.5, 40, 1, 'Burns every foe'],
    band  => ['Bandage Kit', 'mend', .5, 22, 1, 'Between fights: gets a companion up, or restores half its health, or puts two wounded followers back on their feet'],
    salve => ['Bitter Salve', 'cure', 1, 15, 1, 'Cures all ills in a fight'], camp => ['Camp Kit', 'camp', .7, 16, 1, 'Camp in the wild (R)'],
    recall => ['Hearthstone Shard', 'recall', 1, 60, 1, 'Carries you to the last town, or your hold'],
);

# ---------------------------------------------------------------- companions
# hp, dmg: multiples; soak: % of blows drawn from you; fx: [status, chance, turns] on its attacks;
# b: bonuses to you while it is up; sight; fetch: % after a victory; watch: guards the camp;
# pounce: first attack x2; mend: share of its damage that heals you; w: weight; price
our %PET_FROM = (ranger => [qw(wolf fox lynx boar bear owl badger)], mage => [qw(crow bat rat cat)], shop => [qw(dog cat hawk)]);
our %PET = (
    wolf   => { n => 'wolf', art => 'dog', hp => 1.0, dmg => 1.15, soak => 20, w => 5, verb => 'bites', fx => ['bleed', 30, 3], d => 'Its bite may leave a foe bleeding.' },
    fox    => { n => 'fox', art => 'dog', hp => .7, dmg => .9, soak => 10, w => 5, verb => 'nips', b => { gold => 15, dodge => 2 }, fetch => 15, d => '+15% gold, +2% dodge, and brings you things.' },
    lynx   => { n => 'lynx', art => 'cat', hp => .8, dmg => 1.2, soak => 14, w => 4, verb => 'rakes', pounce => 1, d => 'Pounces: its first attack in a fight does double damage.' },
    boar   => { n => 'boar', art => 'big', hp => 1.3, dmg => 1.0, soak => 24, w => 4, verb => 'gores', fx => ['stun', 14, 1], d => 'Its charge may stun.' },
    bear   => { n => 'young bear', art => 'big', hp => 1.7, dmg => 1.05, soak => 32, w => 2, verb => 'mauls', d => 'Enormous. Draws many blows meant for you, and minds few of them.' },
    owl    => { n => 'owl', art => 'bird', hp => .6, dmg => .85, soak => 8, w => 4, verb => 'slashes', b => { crit => 4 }, sight => 2, watch => 1, d => '+2 sight, +4% critical, and it watches while you sleep.' },
    badger => { n => 'badger', art => 'small', hp => 1.1, dmg => 1.05, soak => 22, w => 4, verb => 'savages', b => { thorn => 2 }, d => 'Furious. Foes that strike you take thorns.' },
    crow   => { n => 'crow', art => 'bird', hp => .6, dmg => .85, soak => 8, w => 5, verb => 'pecks', b => { gold => 10 }, fetch => 22, d => 'A thief: +10% gold, and often brings you things.' },
    bat    => { n => 'bat', art => 'bird', hp => .6, dmg => .95, soak => 8, w => 5, verb => 'bites', mend => .5, d => 'Drinks deep and shares: half its damage heals you.' },
    rat    => { n => 'rat', art => 'small', hp => .7, dmg => .8, soak => 10, w => 5, verb => 'gnaws', fx => ['poison', 40, 3], d => 'Its bite may poison.' },
    cat    => { n => 'cat', art => 'cat', hp => .75, dmg => .95, soak => 10, w => 5, verb => 'claws', b => { dodge => 5, crit => 2 }, fetch => 12, rat => 1, d => 'Lucky: +5% dodge, +2% critical. Leaves presents.', price => 45 },
    dog    => { n => 'dog', art => 'dog', hp => 1.25, dmg => .95, soak => 32, verb => 'bites', watch => 1, d => 'Loyal. Steps in front of blows, and guards your camp.', price => 60 },
    hawk   => { n => 'hawk', art => 'bird', hp => .65, dmg => 1.05, soak => 8, verb => 'stoops on', fx => ['weak', 35, 2], sight => 1, d => 'Goes for the eyes: may weaken a foe. +1 sight.', price => 80 },
);
our @PET_LOOK = qw(one-eyed scarred sleek ragged sleepy soot-black pale very-small very-large grizzled three-legged elegant suspicious freckled);
our @PET_NAME = qw(Biscuit Thistle Gravy Button Mischief Soot Pickle Bramblefoot Widdershins Turnip Nettle Bishop Crumpet Magnus Pudding Hex Tuppence Moth Gristle Duchess);
our @BOND = (['wary of you', 0, 1], ['used to you', 10, 1.1], ['devoted', 30, 1.22], ['inseparable', 70, 1.35]);
our %PET_ART = (
    cat   => [' /\\_/\\  ', '( o.o ) ', ' > ^ <  '], dog  => [' /^ ^\\  ', '/ 0 0 \\ ', 'V\\ Y /V '], bird => ['  ,_    ', ' (o >   ', ' //\\_   '],
    small => ['  ()()  ', ' ( .. ) ', '~(_""_) '], big => [' n___n  ', '( . . ) ', '(  oo ) '],
);

# ---------------------------------------------------------------- dungeon themes
our %DTHEME = (
    crypt => { n => ['Crypt', 'Catacomb', 'Barrow', 'Ossuary'], col => 'grey', pool => [qw(hills blight meadow)] },
    root => { n => ['Hollow', 'Rootcellar', 'Warren', 'Thornhall'], col => 'green', pool => [qw(forest mire)] },
    sunken => { n => ['Sunken Shrine', 'Cistern', 'Drowned Keep'], col => 'teal', pool => [qw(mire hills)] },
    tomb => { n => ['Sun Tomb', 'Glass Vault', 'Buried Palace'], col => 'yellow', pool => [qw(desert hills)] },
    ice => { n => ['Ice Cavern', 'Frozen Keep', 'Glacier Hall'], col => 'ice', pool => [qw(tundra mountain)] },
    mine => { n => ['Lost Mine', 'Deep Delve', 'Broken Hold'], col => 'tan', pool => [qw(mountain hills)] },
    forge => { n => ['Ruined Forge', 'Cinder Pit', 'Furnace'], col => 'red', pool => [qw(ash mountain)] },
);

# ---------------------------------------------------------------- encounters
# Each: biomes ('' = any), text, choices.
# choice: [label, attribute or '', difficulty bonus, success outcome, failure outcome]
# outcome: [text, effect => value ...]
#   gold (x level), xp (share of a level), hp/fp (fraction), item (min rarity), con (consumable),
#   fight (number), reveal, attr, follower, bless, hours
our @EVENTS = (
    { b => '', t => 'A tinker\'s cart has lost a wheel. The tinker is swearing at it in four languages.', c => [
        ['Lift the cart', 'mig', 0, ['The wheel slams home. She pays in stock.', con => 'heal1', xp => .06], ['Something pops. It is not the cart.', hp => -.15]],
        ['Mend the axle', 'wit', 1, ['Better than new. She is almost offended.', gold => 14, xp => .06], ['Now it has lost two wheels. You leave quickly.']],
        ['Walk on', '', 0, ['The swearing fades behind you.']]] },
    { b => '', t => 'Two duelists face each other over a bridge. Neither seems to want to begin.', c => [
        ['Talk them down', 'pre', 1, ['It was about a goose. They buy you a drink and share the purse.', gold => 18, xp => .08], ['United at last, they both attack you.', fight => 2]],
        ['Rob them while they glare', 'agi', 2, ['Neither notices. Honour is very absorbing.', gold => 24], ['They notice.', fight => 2]],
        ['Swim across instead', 'vig', -1, ['Cold, but dignified.', xp => .03], ['Less dignified than planned.', hp => -.12]]] },
    { b => '', t => 'A child sits by the road, holding a candle that gives no light. "It went out," she says. "Can you fix it?"', c => [
        ['Light it with your own breath', 'spi', 1, ['The flame catches. The child is gone. You feel warmer than you have in years.', bless => 1, xp => .1], ['The dark in the wick looks back at you.', hp => -.2]],
        ['Give her your cloak money', '', 0, ['She smiles with too many teeth, but it is a smile.', gold => -8, con => 'recall']],
        ['Run', '', 0, ['You feel foolish, then less foolish the farther you get.']]] },
    { b => '', t => 'A gallows at a crossroads. The hanged man clears his throat. "While you are here..."', c => [
        ['Cut him down', '', 0, ['He bows, collapses into bones, and leaves you the rope and his boots.', item => 1], undef],
        ['Ask what he knows', 'pre', 0, ['The dead hear everything. He tells you of a place nearby.', reveal => 1, xp => .05], ['He is offended by your tone, and so are his friends.', fight => 2]],
        ['Decline politely', '', 0, ['"Suit yourself," says the hanged man.']]] },
    { b => '', t => 'A merchant, tied to a tree in his underclothes, insists this is not what it looks like.', c => [
        ['Untie him', '', 0, ['He pays you for your discretion.', gold => 15, xp => .04]],
        ['Track the thieves', 'agi', 1, ['You find them counting. You interrupt.', fight => 2, gold => 25], ['You find only his trousers.', gold => 3]]] },
    { b => 'forest', t => 'A ring of mushrooms glows softly. There is music, and it knows your name.', c => [
        ['Step inside and dance', 'agi', 2, ['You dance until morning and leave lighter on your feet.', attr => 'agi', hours => 10], ['You dance for a night. It was three.', hours => 60, hp => -.2]],
        ['Leave an offering', '', 0, ['The coins are gone when you blink. Something is in your pack.', gold => -10, con => 'focus']],
        ['Kick the mushrooms over', 'mig', 0, ['The music stops with a squeak. Under the caps: treasure.', item => 1], ['The forest takes this personally.', fight => 3]]] },
    { b => 'forest', t => 'An ancient stag, antlers hung with old medals, blocks the path and waits.', c => [
        ['Kneel', 'spi', 0, ['It touches your brow. You know the woods better now.', reveal => 1, bless => 1], ['It is unimpressed, and heavier than it looks.', hp => -.18]],
        ['Hunt it', 'agi', 3, ['It falls, and turns into a pile of rusted swords. One is not rusted.', item => 2], ['The herd arrives.', fight => 3]]] },
    { b => 'mire', t => 'A hand rises from the bog holding a fine sword, hilt first.', c => [
        ['Take the sword', 'spi', 1, ['The hand gives you a thumbs-up and sinks.', item => 2], ['The hand has a grip. It also has relatives.', fight => 2]],
        ['Shake the hand', 'pre', 0, ['Firm. Professional. It passes you a purse as well.', gold => 22], ['It does not let go for some time.', hp => -.15]],
        ['Go around', '', 0, ['The hand droops, disappointed.']]] },
    { b => 'mire', t => 'A witch\'s hut on stilts wades past, then stops and kneels. The door opens.', c => [
        ['Drink what she offers', 'vig', 1, ['It tastes of pennies and thunder.', attr => 'vig', hp => 1], ['You see through time. Time is nauseating.', hp => -.3, hours => 8]],
        ['Trade stories', 'wit', 0, ['She laughs so hard the hut wobbles.', con => 'heal2', xp => .06], ['She has heard it.', fp => -.5]]] },
    { b => 'desert', t => 'Out of the shimmer walks someone wearing your face, older, very tired.', c => [
        ['Ask how it ends', 'wit', 2, ['"Badly, then well." They hand you what they carried.', item => 2, xp => .1], ['"You always ask that," they sigh, and draw.', fight => 1]],
        ['Share your water', '', 0, ['They drink. They cry. They are gone, and you are less tired.', bless => 1, hp => .5]]] },
    { b => 'desert', t => 'A buried statue\'s hand juts from the glass, palm up, cupping a jewel.', c => [
        ['Climb for it', 'agi', 1, ['The fingers twitch, too late.', gold => 40], ['The fingers are not too late.', hp => -.3]],
        ['Bow to the statue', 'spi', 0, ['The hand tips the jewel gently into yours.', gold => 30, bless => 1], ['It appears to want a proper worshipper.', xp => .02]]] },
    { b => 'tundra', t => 'A frozen battlefield, a thousand soldiers upright in the ice. One is knocking.', c => [
        ['Chip them out', 'mig', 0, ['A half-thawed veteran salutes you and will not be told the war is over.', follower => 1, xp => .08], ['The wrong one thaws first.', fight => 2]],
        ['Loot the frozen', 'agi', 1, ['Cold fingers give up warm gold.', gold => 30], ['Cold fingers close.', hp => -.2]]] },
    { b => 'mountain', t => 'A stone face in the cliff asks: "What is lighter than a promise and heavier than a mountain?"', c => [
        ['"The same promise, broken."', 'wit', 1, ['The mountain is silent a long time. A door opens.', item => 2, xp => .1], ['"Too clever," says the mountain, and drops something.', hp => -.25]],
        ['"A dwarf\'s bar tab."', 'pre', 1, ['The avalanche turns out to be laughter.', gold => 35], ['The avalanche turns out to be an avalanche.', hp => -.25]]] },
    { b => 'ash', t => 'A forge burns with nobody at it. The hammer hangs in the air, waiting.', c => [
        ['Take the hammer', 'mig', 2, ['It shows your arms something they will not forget.', attr => 'mig'], ['It is very hot. Everything here is very hot.', hp => -.25]],
        ['Feed the fire', 'spi', 0, ['The fire gives you something back.', item => 2], ['The fire wants seconds.', fight => 2]]] },
    { b => 'hills', t => 'A barrow stands open. Inside, a feast is laid, still steaming.', c => [
        ['Eat', 'vig', 1, ['The dead king toasts your health, and means it.', hp => 1, bless => 1], ['It was steaming for other reasons.', hp => -.25]],
        ['Take the silver', 'agi', 1, ['Forty spoons.', gold => 32], ['"Excuse me," says the king.', fight => 2]],
        ['Close the door', '', 0, ['From inside, a faint "thank you."', xp => .06]]] },
    { b => 'blight', t => 'All the colour goes out of the world. Something without edges asks what you would trade for a light.', c => [
        ['"Nothing. I brought my own."', 'spi', 3, ['It flinches. You did not know they could.', xp => .2, bless => 1], ['It decides to check.', fight => 3]],
        ['"A memory."', '', 0, ['You cannot say what you gave. The pack is heavier.', item => 3, xp => -.1]]] },
    { b => 'meadow', t => 'A village fair, with a greased pole, a pie table and a wrestling ring.', c => [
        ['Wrestle the champion', 'mig', 1, ['Down she goes. The crowd roars, and so does she, laughing.', gold => 16, xp => .06], ['You study the sky for a while.', hp => -.1]],
        ['Climb the pole', 'agi', 1, ['At the top: a ham, a view, and a purse.', gold => 14, hp => .3], ['Grease works.', hp => -.08]],
        ['Eat pie', '', 0, ['It is very good pie.', hp => .4, hours => 1]]] },
    { b => '', t => 'A scholar sits in the road, sorting bones by size. "Left or right femur?" she asks, without looking up.', c => [
        ['Study them', 'wit', 0, ['Left. She marks something interesting on your map.', reveal => 1, xp => .05], ['You confidently hold up an arm.', xp => .01]],
        ['Leave her to it', '', 0, ['"Everyone\'s a critic," she tells a skull.']]] },
    { b => '', t => 'Rain. An empty shepherd\'s hut. A dry bed, a full woodpile, and a note: STAY AS LONG AS YOU LIKE.', c => [
        ['Sleep', 'spi', 0, ['You dream of a fire that is glad to see you.', hp => 1, fp => 1, hours => 8], ['You wake. The hut is closing its mouth.', fight => 2, hours => 4]],
        ['Take the firewood and go', '', 0, ['Behind you, the hut sighs.', con => 'camp']]] },
);

# ---------------------------------------------------------------- holds
our @HOLDS = qw(manor tower castle lodge temple barrow);
our %HOLD = (
    manor  => { n => 'Manor House', cost => 1500, inc => 1.5, cap => 2, wall => 10, d => 'Cellars, ledgers and a good kitchen. Half as much income again.',
        perk => '+20% gold found', b => { gold => 20 }, art => ['      _||_______      ', '     /          \\     ', '    /____________\\    ', '    | [] [__] [] |    ', '    | [] |  | [] |    ', '____|____|__|____|____'] },
    tower  => { n => 'Mage Tower', cost => 2200, inc => .8, cap => 1, wall => 20, d => 'Taller inside than out. The top floor is a matter of opinion.',
        perk => '+12% power, +15 focus', b => { pow => 12, fp => 15 }, art => ['         /\\           ', '        /  \\   *      ', '       |_()_|         ', '        |  |          ', '        |[]|          ', '_______/|__|\\_________'] },
    castle => { n => 'Castle', cost => 3200, inc => 1, cap => 5, wall => 50, d => 'Curtain wall, gatehouse, murder holes. Room for a small army.',
        perk => '+40 health, +20 armour, +5 followers', b => { hp => 40, arm => 20 }, art => [' |>        |>       |>', '[^^]_nnnn_[^^]_nn_[^^]', '|  | [] [] |  | [] |  ', '|  |___  __|  |____|  ', '|  |   ||  |  |    |  ', '|__|___||__|__|____|__'] },
    lodge  => { n => 'Hunting Lodge', cost => 1800, inc => 1, cap => 3, wall => 20, d => 'Antlers, dogs, wet boots. The wild is on your side here.',
        perk => '+6% critical, +5% dodge', b => { crit => 6, dodge => 5 }, art => ['   /\\      __    /\\   ', '  /**\\   _/  \\_ /**\\  ', ' /****\\ /______/****\\ ', '  /**\\  | [] |  /**\\  ', ' /****\\ | |  | /****\\ ', '___||___|_|__|___||___'] },
    temple => { n => 'Temple', cost => 2200, inc => 1, cap => 3, wall => 25, d => 'A tenth Hearth, small and new. Pilgrims are already queueing.',
        perk => '+6 health per turn, +10% spell ward', b => { regen => 6, ward => 10 }, art => ['         _^_          ', '     ___/ + \\___      ', '    /___________\\     ', '    | | | ) | | |     ', '    | | |( )| | |     ', '____|_|_|_|_|_|_|_____'] },
    barrow => { n => 'Barrow-Hall', cost => 1800, inc => .8, cap => 4, wall => 35, d => 'Cool, quiet, underground. The staff never leave.',
        perk => '+7% life steal', b => { leech => 7 }, art => ['                      ', '      .-"""""""-.     ', '   .-"  _____    "-.  ', '  /    |     |     \\  ', ' /  +  |  .  |   +   \\', '/______|_____|_______\\'] },
);
our @ROOMS = qw(walls hall forge garden vault library);
our %ROOM = (
    walls   => ['Walls & Ditch', 'Each level: +25 defence against raids', 500], hall => ['Great Hall', 'Each level: +2 followers', 600],
    forge   => ['Smithy', 'Each level: gear can be tempered 2 steps further, cheaper', 700], garden => ['Physic Garden', 'Each level: brews draughts every 3 days', 400],
    vault   => ['Counting House', 'Each level: +50% hold income', 800], library => ['Library', 'Each level: +5% experience, +3% power', 900],
);
# The hold as it is seen from the road. Outbuildings, 10 wide and at most 6 tall, by level 1-3:
# [colour, rows]. %GLINT: characters with a colour of their own.
our %YARD = (
    garden  => [['olive', ' .  ,  .  ', ' v  v  v  ', '_|__|__|__'], ['green', ' @  *  @  ', '\|/\|/\|/ ', '_|__|__|__', '=========='], ['ice', '   ____   ', '  /_/__\  ', ' /_/____\ ', ' |@|*|@|| ', ' |Y|Y|Y|| ']],
    forge   => [['tan', '   ____   ', '  /____\  ', '  | T_ |  '], ['white', '      ~   ', '   ___||  ', '  /_____\ ', '  | T |*| ', '  |___|_| '], ['orange', '   ~   ~  ', '  || ~||  ', ' _||__||_ ', '/________\\', '|[]|**|T |', '|__|__|__|']],
    hall    => [['tan', '   ____   ', '  /____\  ', '  |_[]_|  '], ['white', '  ______  ', ' /______\ ', ' |[]  []| ', ' |__||__| '], ['red', ' |>    |> ', ' |______| ', '/________\\', '|[] [] []|', '|   __   |', '|__|__|__|']],
    vault   => [['tan', '    __    ', '   /$ \   ', '   |_#|   '], ['white', '   ____   ', '  /_$$_\  ', '  |#||#|  ', '  |_||_|  '], ['yellow', '    /\    ', '  _/$$\_  ', ' /______\ ', ' || || || ', ' ||#||#|| ', ' ||_||_|| ']],
    library => [['tan', '   ____   ', '  /____\  ', '  |=[]=|  '], ['white', '    /\    ', '  _/__\_  ', ' /______\ ', ' |=|[]|=| ', ' |=|__|=| '], ['purple', '    *     ', '  .-^-.   ', ' (_____)_ ', ' |=|=|=|=|', ' |=|=|=|=|', ' |_|_|_|_|']],
);
# What stands in front, by level of the walls: [colour, repeated pattern x 3 rows, gate x 3 rows].
our @WALLS = (
    ['green', ['            ', '  ,    .  \' ', ' .   ,    . '], ['              ', '     .  .     ', '    .    .    ']],
    ['tan', ['            ', '--+---+---+-', '--+---+---+-'], ['              ', '-[]--------[]-', '-[]_\____/_[]-']],
    ['grey', ['____________', '|___|___|___', '__|___|___|_'], ['___.------.___', '|_|   ||   |_|', '__|  o||o  |__']],
    ['white', ['[]_[]_[]_[]_', '|___|___|___', '__|___|___|_'], ['|^^|.----.|^^|', '|[]|++++++|[]|', '|__|++++++|__|']],
);
our %GLINT = ('*' => 'f3', '~' => 'grey', '@' => 'pink', '$' => 'yellow', 'T' => 'grey', 'Y' => 'green', '+' => 'teal');
# expeditions: name, days, risk %, reward text, kind
our @EXPED = (['Forage the countryside', 2, 6, 'draughts and gold', 'forage'], ['Scout the far lands', 3, 10, 'reveals sites on the map', 'scout'],
    ['Raid a monster den', 4, 22, 'gold and magic gear', 'raid'], ['Seek a lost relic', 7, 35, 'epic or legendary gear', 'relic']);
1;
