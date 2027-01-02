# Wyrdhearth

**Roll a hero. Win a banner. Raise a roof. Put the fire back.**

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)
[![Perl](https://img.shields.io/badge/Perl-5-purple.svg)](https://www.perl.org/)

A single-player fantasy role-playing game for the terminal, in Perl and Curses.
Concept by Spike, vibe-coded by Claude.

Nine Hearths once held back the dark. Two are lost, six lie in the hands of things that should
not hold a fire, and in the first of them sits the king who put it out. You start with a cheap
weapon and three red draughts. You finish, if you finish, with a relic, an army and a house.

Every world, dungeon, monster band, encounter and piece of loot is random.

![The title screen, with its fire](screenshots/title.png)

## The name

**Wyrd** is Old English for fate: *what comes to be*. It grew from the verb *weorþan*, "to become",
and behind that lies an older root meaning "to turn". Its Norse sister is *Urðr*, the name of one
of the Norns who shape the lives of men. It is also where we get **weird**. Shakespeare's Weird
Sisters were not odd; they were the sisters of fate, and the modern meaning came later. The poet of
*Beowulf* put it plainly: *Gæð a wyrd swa hio scel*, "fate goes ever as she must."

**Hearth** is Old English *heorð*, the fireplace, and by extension the house and home around it. Its
root probably means "to burn". A lord's sworn companions were his *heorðgeneatas*, his
**hearth-companions**, the people who shared his fire. That is the word used for the followers who
mourn Beowulf at the very end of the poem.

**Wyrdhearth** is a modern joining of the two, not a word the Anglo-Saxons left us. It describes the
game: *wyrd* is the dice, and the *hearth* is what you make of them. You begin with whatever fate
rolls you, gather companions, and end up with a fire of your own for them to sit around.

## Running it

```bash
./launch_wyrdhearth.sh
```

You need Perl 5.20 or later with `Curses` (`cpan Curses`), and a terminal of at least 80 x 24.
Bigger is better, and 256 colours are used if you have them.

**On Windows**, open your WSL terminal (Ubuntu or Debian), go to the game's folder and run:

```bash
./install_wyrdhearth.sh
```

It says what it is about to do, asks first, installs what is missing and offers to start the game. If you do not
have WSL yet, run `wsl --install` in PowerShell and restart.

## The life of a hero

| Level | What happens |
|---|---|
| 1 | Choose from 7 peoples and 8 crafts. Re-roll attributes as often as you like, set a roll aside, swap two values |
| 2-20 | Each level raises an attribute of your choice; new skills at 3, 5, 8, 12 and 16 (clerics start with two) |
| 3 | Rangers learn to tame an animal, mages to call a familiar (`e`). Everyone else can buy a dog, cat or hawk |
| 3 | Rogues learn to fight with two blades |
| 8 | Magic garb made for your craft |
| 9 | **The Calling**: a title and followers, different for all 56 pairings. A human warrior becomes Captain of the Guard, an orc shaman the Prophet of the Red Moon, a halfling necromancer the Undertaker General |
| 10 | Your relic weapon finds you |
| 5, 10, 15, 20 | A trial for higher rank in your guild |
| 9-14 | **The Founding**: find a land of your own, tame it, and win it |
| 15 | Build a manor, mage tower, castle, lodge, temple or barrow on your land, and raise an army |
| 20 | The summit |

**Winning.** Defeat the six Wardens, take their Embers, and walk into the First Hearth. Winners are
written among the **Keepers of the Flame** on the title screen, and the First Fire burns on the roof of their
hold. Once a day it heals and blesses you.

**Companions** fight beside you and each kind has a talent: wolves draw blood, bats heal you, crows
steal, dogs guard your camp, cats bring you rats. What comes to a ranger or mage is random. They gain levels
and learn skills too (`e`): Growl, Protect and Lick Wounds, or Slash, Go for the Throat and Knock Down.

![The overworld](screenshots/world.png)

**The world** has nine kinds of country, from meadow to the Unlit Lands, and gets more dangerous
the farther you walk from home. The panel shows how dangerous. Type a word as the world seed to
share a world with a friend.

**Healing the others.** A night of rest heals your companion and your wounded followers. Where there is
no bed, press `p`. A bandage kit gets a companion up at half health, or two followers back on their
feet, and a healing draught can be shared with either. Paladins, clerics and shamans can also spend
focus on them with `c`.

**Fights** are fought in turns, with your companion and followers beside you. Every kind of foe has a weakness.

![A mage and their star-weavers in a fight](screenshots/fight.png)

**Lasting spells.** The four casting classes have spells that hold for 12 or 24 hours: Mage Armour and Burning
Runes, Lamp's Blessing and Vigil, Bramble Coat and Wolf Skin, Blood Pact and Bone Armour. Cast them with `c`;
the panel counts the hours. Spells and shots from afar lose half their force once a foe has noticed you.

**Dungeon craft.** Some chests (`$`) are locked, some are trapped, and some rooms lie behind secret doors (`+`
once found). Hidden rooms hold better chests, and sometimes a guard. `x` stops beside a chest; step onto it or press
Enter to open it. `.` waits and searches again.

![A rogue has found a trap, a chest and a secret door](screenshots/dungeon.png)

| | Traps (`^`) | Locked chests | Secret doors |
|---|---|---|---|
| Rogue | spots most, can disarm them | picks the lock | finds many |
| Elf | spots some | as their craft allows | sees most |
| Dwarf | spots some | as their craft allows | finds many, and hears when a floor is hollow |
| Others | rarely spot them | force it, or leave it | rarely find them |

Forcing a lock is loud. It may wake the neighbours or break something inside, each failure hurts, and too many jam
the chest for good: the odds of that are 20% after the first failure, 40% after the second, and so on. Rogues may
retry a lock as often as they like.

**Two blades.** From level 3 a rogue can hold a dagger, dirk or shortsword in the off hand. It strikes after each
attack, and after each skill aimed at one foe.

**Tasks** come from notice boards in towns, and bigger ones, dungeons and Wardens, from your guild. Either pays. `g` lists them first and takes you there; for a cull it
finds the nearest patch of the right country, and choosing it again hunts something down. The map
names every region and marks your tasks with `!`.

**Loot** depends on what you beat and how dangerous the land is. People carry coins, weapons and
armour. Beasts and insects have swallowed rings and shiny things. The dead are buried with their
grave goods, plants yield draughts, spirits leave focus, and dragons are worth the trouble. Every item says
where it is worn and is shown beside the one you have on.

![Comparing a new dagger with the one in hand](screenshots/items.png)

**Packs.** Underground a small letter is a lone foe and a CAPITAL is a pack. The panel lists who is
in sight, how many there are, and how the fight looks, from easy to DEADLY.

**Death.** In an ordinary chronicle you wake in town, poorer. In a **hardcore** chronicle the
save is erased and your name goes to the Hall of the Fallen.

## Followers

At level 9 comes **the Calling**. Your people and your craft together decide your title and who
answers: 7 peoples x 8 crafts, 56 different followings. An orc warrior becomes Warchief of a band of
reavers. A goblin mage becomes the Grand Explodomancer, adored by fuse-lighters with no eyebrows.

**How they fight** depends on your craft:

| Craft | Followers | How more join | Pay |
|---|---|---|---|
| Warrior, paladin | hold the line and take blows meant for you | hired in towns | daily |
| Ranger | loose arrows from behind you | hired in towns | daily |
| Rogue | strike from the flanks, may cause bleeding | hired in towns | daily |
| Mage | small magics that hit every foe at once | find you on their own | none |
| Cleric | mend you each turn | find you on their own | none |
| Shaman | curses that weaken foes | find you on their own | none |
| Necromancer | shamble in front, and do not mind | rise from those you defeat | none |

- **Orders** (`f`, or `o` in a fight). *Strike*: full strength. *Guard me*: they draw far more blows
  and suffer less from each, but hit weakly. *Hold back*: they sit the fight out.
- **Experience.** They improve together, from green through blooded, seasoned and veteran to fabled,
  which makes them 75% stronger than when they started.
- **Skills.** They gain levels by winning battles, and each level you choose a skill for them to learn or
  improve. The first defence and attack skills come first; the others open at levels 4, 5, 7 and 8. Level 10 is
  the highest. Two can be in use at once, three from level 7. Swap them between fights with `f`, one by one or
  as a set.

  ![Choosing followers' skills](screenshots/followers.png)

  | Followers | Defence | Attack |
  |---|---|---|
  | Warrior's | Lock Shields, Bodyguard, Walk It Off | War Cry, Cleave, Charge |
  | Paladin's | Shield Wall, Field Medic, Battle Prayer | Smite, Opening Volley, Hamstring |
  | Ranger's | Barkskin, Camouflage, Field Medic | Snipe, Hail of Arrows, Blacken the Sky |
  | Rogue's | Smoke Bomb, Decoy, Back-Alley Surgeon | Poisoned Blades, From Behind, Caltrops |
  | Mage's | Shield, Mage Armour, Blur | Shocking Grasp, Lightning, Fireball |
  | Cleric's | Sanctuary, Hymn of Mending, Gentle Hands | Toll the Bell, Sacred Flame, Break of Dawn |
  | Shaman's | Earth Totem, Healing Rain, Spirit Veil | Strangling Roots, Serpent Spirit, Call the Tempest |
  | Necromancer's | Bone Wall, Stitch Together, Life Tithe | Grave Chill, Corpse Burst, Grasping Hands |

- **Names.** They earn a new name as seasoned fighters and another as legends. An orc warrior's reavers become
  red reavers, then doom-reavers. A halfling mage's prestidigitators end up as actual wizards.
- **Losses.** About three in four of the fallen are only wounded. They stay with you but sit out
  fights until healed. The rest are gone for good.
- **Wages.** If you cannot pay hired followers, they take what you have and one leaves each night.
- **How many** you can lead grows with your level and your Presence. A hold adds more, and so does
  its Great Hall. Humans can lead one extra and goblins two.

## Guilds

Every craft has a guild, with a hall in every town: the Broken Shield for warriors, the Quiet Company for rogues
(ask for a hat in a size that does not exist). There are five ranks. At levels 5, 10, 15 and 20 you can stand trial
for the next: one fight, alone, against the master. Nobody dies of it, and you can try again. Each rank gives +2%
power, +5 health and 10% more pay for the guild's commissions.

![A dwarf at the Broken Shield](screenshots/guild.png)

## The Founding

At level 9 your guild has a charter for you. Your people and craft decide what country your land lies in: an elf
ranger looks for the Green Silence in the deep woods, a dwarf warrior for a bolt-hole in the mountains.

| Level | Step |
|---|---|
| 9 | Take up the charter at your guild, find the right country, and search it for the place |
| 10, 11, 12 | Meet three of the great wild powers that live there. Make peace in the manner of your craft, or fight. Those you win over send their kindred to your army one day |
| 12 | Drive out twelve of the things that prey on the land |
| 13 | Raise its heart: plant a world-tree, carve a forge, light a flame, dig a burrow. It gives a lasting bonus, and it draws attackers |
| 14 | Face the one who says the land is theirs |

Nobody passes level 14 until this is done. Experience you earn meanwhile is kept for you.

**The map changes** where you have won. Your land spreads step by step, in the look of its heart, and grows again with
your hold and your army. Clearing a dungeon, felling a Warden or breaking a war host tames the ground around it
too. Trouble finds you far less often there.

![Won land around a mage's hold, among the mountains](screenshots/land.png)

## Holds

At level 15, go to your land and raise your hold there. Building takes a week, a road is laid to the nearest town, and
your craft's favoured hold costs 40% less.

```
 |>        |>       |>
[^^]_nnnn_[^^]_nn_[^^]
|  | [] [] |  | [] |
|  |___  __|  |____|
|  |   ||  |  |    |
|__|___||__|__|____|__
```

| Hold | Gold | Gives you, wherever you are | Extra followers | Defence | Favoured by |
|---|---|---|---|---|---|
| Manor House | 1500 | +20% gold found; earns half as much income again | 2 | 10 | rogue |
| Mage Tower | 2200 | +12% power, +15 focus; earns less | 1 | 20 | mage |
| Castle | 3200 | +40 health, +20 armour | 5 | 50 | warrior |
| Hunting Lodge | 1800 | +6% critical, +5% dodge | 3 | 20 | ranger, shaman |
| Temple | 2200 | +6 health per turn, +10% spell ward | 3 | 25 | paladin, cleric |
| Barrow-Hall | 1800 | +7% life steal; earns less | 4 | 35 | necromancer |

**At home** you can rest for free, temper gear in your own smithy, and look after:

- **The coffer**, where income gathers every day until you collect it. Raiders can take half.
- **The stash**, for gear and gold. Raiders never find it, and dying only costs you gold you carry.
- **The garrison**: post followers here to defend the place. They still count towards the number you
  can lead, and hired ones still want paying.

Your hold is drawn above its menu. Each improvement is a building of its own that changes at every level,
and the walls grow from a fence and gate to battlements with a portcullis.

![A castle with the First Fire burning on its roof](screenshots/hold.png)

**Improvements** go up to level three:

| | Each level gives |
|---|---|
| Walls & Ditch | +25 defence |
| Great Hall | +2 followers |
| Smithy | gear can be tempered two steps further, and cheaper |
| Physic Garden | free draughts every three days |
| Counting House | +50% hold income |
| Library | +5% experience, +3% power |

**Raids** come every couple of weeks and get stronger each time. Walls and garrison are weighed
against the raiders: hold them off and you keep the spoils, fail and you lose half the coffer and
perhaps some defenders. If you are at home, you fight them yourself, with the garrison beside you.
Good defences mean fewer get over the wall.

**Expeditions** send two or more followers out without you. Every traveller runs a risk, and
experienced ones run less.

| Expedition | Days | Brings back |
|---|---|---|
| Forage the countryside | 2 | draughts and gold |
| Scout the far lands | 3 | new places on your map |
| Raid a monster den | 4 | gold and magic gear |
| Seek a lost relic | 7 | epic or legendary gear |

## Armies

A lord has soldiers. At your hold, **Raise an army** lets you build dwellings and hire who lives in them: five kinds
from your people, one from your craft, and the kindred of the wild powers you won over. Halflings have archers, centaurs
and white wizards, elves have dryads and treants. Recruits arrive every week, and a dwelling can be improved, with
everyone from it. A **first-aid tent** mends your stacks in battle and saves some of the fallen. A **bolt-thrower**
does the opposite, to the others.

![Hiring dryads](screenshots/army.png)

**War hosts** (`X` on the map) gather near your hold, each stronger than the last. Choose who marches with you and who
guards the walls, and go and meet them. Your captains tell you what they think of your chances. A host left alone
comes to your gate, and if you and an army are at home you fight it under your own walls.

**On the field** up to eight stacks a side fight in turns, in order of speed, with their numbers under them on
a bar that shrinks as they fall. The field grows with your terminal: in a big window each stack is a small crowd. There
is time for a speech first. Spears stop a charge, archers need guarding, and every soldier can do something of their
own. You cast one of your own spells or skills each round, and your followers fight as a stack. Losing costs you the army,
some gold and most of your health, but not your life.

![Stag riders charge the cairn hounds, in a large window](screenshots/field.png)

## Rival lords

You are not the only one who was called. From level 9 four other lords share the map (`L`), each of a different craft,
and they do not wait for you. They look for a homeland, raise a hold (`M`), widen their borders in their own colours,
empty dungeons before you get there, scatter war hosts, and burn each other's walls down. Press `L` to see how everyone
stands.

![Rivals: their lands, and one of them on the road](screenshots/rivals.png)

Each decides for itself, by weighing everything on the map. A warrior goes for the biggest fight in reach and often
overrates the army behind them; a rogue strikes only where nobody is looking; a paladin builds first and keeps a truce to
the day; a mage would rather be left alone with a dungeon. If one is marching on your hold, you are told how strong they are and when they will arrive.

**On the road** you can ask for news, make a present, propose a truce, challenge them to single combat (nobody dies of
it, and the winner takes a prize), or give battle. What they have plundered, they carry, and you can win it.

**Sieges** work both ways. A wall with a gate stands across the field, with archers on it, and whoever is outside must
batter through (`Tab` finds the gate, Enter attacks it), fly over, or shoot across. If you are at home when a lord comes you can man the walls, pay them, or bar
the door and hope. If you are away, those you left behind manage by themselves; a sacked hold loses gold, a level of one of its
rooms, and some border land, but never the hold itself.

![Outside the walls](screenshots/siege.png)

**Take a lord's hold** and you choose: swear them to your service, for gold and soldiers every week, or turn them out
and keep the land, until somebody new comes up the road. With three oaths you are High Lord.

## Keys

| | |
|---|---|
| arrows, `hjkl`, `yubn` | move |
| `g` `m` `r` `B` | travel to a task or known place, world map, rest, build a hold |
| `i` `C` `p` `f` `e` `t` | pack, character, draughts and bandages, followers, companion, tasks |
| `x` `>` `<` `.` | dungeons: explore (stops beside chests), to the stairs down, to the way out, wait and search |
| `a` or `c`, then a direction | dungeons: shoot, or cast a skill, from afar. Enter picks the nearest foe. `c` also casts healing anywhere, between fights |
| `a` `1`-`6` `d` `i` `o` `v` `f` | fights: attack, skills or spells, defend, item, orders, study, flee |
| arrows, Enter, Tab, `c` `d` `w` `a` `v` | the field: point and act, next foe, spell, dig in, wait, let your captains fight, look closely |
| `L` | the lords of the land: how everyone stands, and go to meet them |
| `S` `Q` `?` | save, save and quit, help |

Saves live in `~/.wyrdhearth`; set `WYRDHEARTH_HOME` to move them. The game also saves by itself.

## Development

`prove -j8 t` runs the tests, which include a random player let loose on the real game.
`tools/balance.pl` and `tools/pacing.pl` show how hard fights are and how long levels take. `tools/worth.pl` checks the game's item ratings against simulated fights.

## Credits

The rival lords' way of thinking (give every place a value, let each ruler weigh it differently, and let some of them
misjudge it) was inspired by the kings of [Curse of War](https://github.com/a-nikolaev/curseofwar) by Alexey Nikolaev. The
code here is our own.


**Concept, direction and playtesting:** [Spike](https://github.com/michaellavery-grp), whose orc
warrior found the bugs that the tests did not.
**Vibe-coded by:** Claude (Anthropic), using [Claude Code](https://claude.com/claude-code), which
wrote the code, the tests and the words.

GPL v3. See [LICENSE](LICENSE).
