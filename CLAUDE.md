# CLAUDE.md

**Wyrdhearth** is an original single-player fantasy RPG for the terminal, in Perl with plain
`Curses` (not Curses::UI). Keep names, text and mechanics original.

## Running and testing

```bash
./launch_wyrdhearth.sh                      # needs 80 x 24
prove -j8 t                                 # everything, about 35 seconds
WYRD_SEED=500 WYRD_KEYS=8000 perl t/play_wild.t   # a longer random hunt
perl tools/balance.pl 120 [normal|open|warden|king]    # win % / health left % / rounds, by class and level
perl tools/worth.pl orc,warrior,7 [fights]  # item_score's worth of each bonus against simulated fights
perl tools/pacing.pl                        # fights, deaths and gold on the way to level 20
```

`t/play.pl` holds the random player; the `t/play_*.t` files each run one part of it so they can
run in parallel. It fails on any warning, crash, or text drawn off screen.

## Layout

- `lib/Wyrdhearth/Data.pm`: every table (races, classes, callings, monsters, items, events, holds). No logic.
- `Rules.pm`: characters, items, loot, followers, holds. `derive($hero)` computes all totals.
- `Battle.pm`: the fight engine, with `autoplay` for tests and tools. `Fight.pm`: its screen.
- `Realm.pm`: tables for guilds, the Founding, armies and war hosts. No logic.
- `Lands.pm`: same class as Game; guilds, the Founding, won land, dwellings, hosts, raids. `War.pm`: the army battle engine,
  no screen, with `autoplay` and `forecast`. `Field.pm`: its screen.
- `Lords.pm`: same class; the rival lords: their days, marches, sieges, talk, and the `L` screen. Their tables are `%LORD` in Realm.pm.
- `World.pm`: overworld and dungeon generation, paths, line of sight.
- `Game.pm`: title, creation, overworld, encounters, levels, death. `Places.pm`: same class; towns, dungeons, holds.
- `UI.pm`: widgets over five primitives, with `UI::Term` (Curses) and `UI::Fake` (tests).
- `Save.pm`: JSON saves and the Hall of the Fallen.

- `screenshots/`: images for the README, 100 x 30 (`field.png` is 178 x 44). Take them from the real game with invented heroes in a temporary
  `WYRDHEARTH_HOME`, never from anyone's saves. Retake them when a screen changes.

## Conventions and traps

- All game state is plain data in `$g->{S}`, saved as is. Put no objects or code refs in it.
- Screen text is ASCII only. Hold art is 22 wide, foe art 9 wide; tests check both.
- Death is an exception, `die { dead => cause }`, caught in `Game::play`. So is quitting.
- Never name a lexical `$a` or `$b` in a scope that calls `sort`.
- Hardcore saves carry `infight` during a battle, so killing the program is no escape.
- Ranged play: `%REACH` (weapons) and `far` (classes) in Data.pm; `shoot`, `cast`, `_volley` in Places.pm.
  In the wild there are no foes on the map, so `open => 1` lets ranged heroes start a fight early.
- Companions: `%PET` in Data.pm, `pet_*` in Rules.pm, `_pet` in Battle.pm, `companion` in Places.pm.
  Use `pet_up($h)` to ask whether one is present and able. Hardcore pets die; others are `down` until rest.
- Followers: `{ret}{n}` are fit to fight, optional `{ret}{hurt}` are wounded and sit out. Use `band_size` for
  caps and pay, `muster` for display, `party_rest` for any full rest. Field healing is `_whom` and `_mend`
  in Places.pm; classes marked `healer` can use skills on others.
- Skills of followers and pets: `%SKILL` and `@SKILL_AT` in Data.pm, `skill_*` in Rules.pm, effects in Battle.pm,
  screens `grow`, `learn` and `skills` in Game.pm. Only skills listed in `{on}` work: ask `skill_val`.
- Lasting spells: `%BOON` in Data.pm, `lasting`, `boon_cast`, `boon_tick` in Rules.pm; hours left in `{boon}`, applied by
  `derive`. `abilities` returns copies with the focus cost already scaled by level.
- Classes led by Wits or Spirit have "Spells", the others "Skills": ask `casts($h)`. Spells and shots do half harm to foes that
  are awake (`_volley`); in a fight they do full harm. That gap is intended.
- Two blades: `derive` gives `{twin}` and `{twel}` for the off hand, `_twin` in Battle.pm strikes with it.
- Dungeon floors: `{traps}` hidden, `{armed}` found but live, `{secret}` doors still drawn as `#`, `{chest}` lock, trap, rich;
  all keyed `"x,y"` and optional (old saves). Odds are `find_chance`, `tinker_chance`, `force_chance` in Rules.pm; play is
  `_notice`, `_disarm`, `_open` in Places.pm. Nothing placed on a floor may cut it in two (`t/world.t`).
- Forcing a chest: each failure costs 3% of health, makes noise (`_din`), and counts in `{chest}{"x,y"}{tries}`. The chest then
  jams for good, contents lost, with a chance of 20% times the tries so far. About 2 in 3 open at level 3, 4 in 5 at level 20.
  Rogues use picks: no jamming, retry freely.
- A menu covers the message log. If a choice can be repeated, show the result of the last one in the menu itself, as `_open` does.
- A rogue's `{gear}{off}` may hold an item whose slot is `weapon`. Never assume `$it->{slot}` is where it goes: ask `best_slot`.
  Every screen that shows an item uses `item_page` in Game.pm.
- The hold picture is `hold_view` in Places.pm from `%YARD`, `@WALLS` and `%GLINT` in Data.pm, drawn through the
  `scene` option of `menu`. `hall.json` holds both the fallen and the keepers (`hall` and `keepers` in Save.pm).
- Short skills (`self => [status, turns]`) are described by `self_text` in Rules.pm. Its `%w` needs words for every status
  any class uses: `might` was once left out, so two warrior skills showed "Might:  for 3 turns". `boon_text` has the same
  kind of table for `%BOON`. After adding wording like this, print it for all eight classes, not only the one asked about.
- The Founding: `{found}` = { biome, step (index into `@FOUND`), wild, kin, got, need, tries, charter, site, heart, done }. `land_due`
  holds a hero at level 14 until `{found}{done}`; `gain_xp` keeps the experience. Any test or tool that levels a hero past 14
  must set it. Chronicles from before get theirs from `found_check` and `tame_past` in `continue_game`.
- Guild: rank 0-4 in `{guild}`, trials in `_trial`, big tasks in `_commissions` (offers under `{board}{guild}`). The notice board
  has only culls and letters. A trial must not call the fight's `finish`, or necromancers raise the guild master.
- Won land: `{w}{tame}` is rows of 0 and 1 beside `{seen}`. It changes only how land is drawn and how often you meet trouble; the
  biome underneath stays, so culls and `biome_at` still work. Looks are `{land}` in `%HEART`: keep them unlike any biome's.
- Armies: home `{hold}{army}`, marching `{army}`, dwellings `{hold}{dw}{unit}{l, stock}`, engines `{hold}{tent}` and `{bolt}`,
  hosts are sites of type `X` with `{host}` and `{till}`. Followers fight as the stack `ret`. Never leave a stack at 0: delete it.
- Rival lords: `{lords}` (four seats, record described at the top of Lords.pm), `{lw}`, `{siege}`, `{news}`, all optional and
  made by `lords_daily` on the first day at level 9 or more. `lords_move` runs from `pass`, one step per 3 hours. `_wishes`
  lists what a lord could do with a value for each; `_lord_plan` picks; `_lord_there` does it. A new kind of goal needs a line in all
  three and in `_doing`. Battles nobody watches use `clash`, which is only arithmetic.
- Lords once crowded round the same few dungeons near the hero, far from home. What keeps them apart is in `_wishes`: `%taken`, `$picked`
  and the two distances in `$near`. If they look stuck, check what they want before blaming `bfs_path`.
- `pass` can run inside any menu, so nothing in it may open a window: put messages in `{news}`, and a lord at the gate in `{siege}`
  (a place, which may be 0: test with `defined`). `_turn` and `hold_menu` deal with both.
- Their land: `{w}{realm}`, rows of digits (seat plus one). A square is in `{tame}` or in `{realm}`, never both: use `tame` and `seize`.
- Their armies: `lord_host`, a host with `{lord}`. Such a host leads and casts (`@LEAD` in War.pm); a plain war host does not.
- Sieges: `walls` (you are inside) or `fwalls` (they are), 1-3. The wall is `{rock}` 3, the gate 4, and `{brick}` is what each still
  takes. Even odds, played by the captains, are at about .85 of the enemy's strength in the open, 1.0 against walls and .7 behind them.
- A lord's strength is held near the hero's by `lord_cap`. After changing it, play 200 days with nobody at the keys (see `t/lords.t`).
- The field has no message log, at the user's wish: losses, misses, fear and the rest appear on the squares (`word`, `cry` and `hit` events in
  `watch`), and the yellow part of a bar is what fell since the last order. A new thing that `War` says needs a `see` as well, or nobody
  will notice it. `g` still shows the whole story. `origin` sizes the squares to the terminal (80x24 up to about 180x44); `figures` fills them.
- Every `%SPRITE` has three forms: two lines of 5, one letter, three lines of 6 (`%BIG`). `t/field.t` checks them, and the screen at six sizes.
- War reports what happens through its `eye` callback, and Field draws it. `War` itself must stay free of any screen, because
  it is also played with nobody watching, by `forecast` and by the tests.
- Tests are not fully repeatable even with `srand`, because Perl's hash order changes on every run. Never let a test depend
  on average luck: give loops a generous limit and a way out. If one fails now and then, run that file ten times.
- This project is worked on from two computers (macOS, and Windows with WSL). `git fetch` and look before starting, and
  `git pull --ff-only`. Saves are separate on each machine and never go in the repo.
- After changing any number in fights or loot, run both tools and look at the curve.
- `item_score` decides every `^`/`=` mark, `E` and sell-all. A new bonus, or a change to how one works in `Battle.pm`, needs a matching term there; check with `tools/worth.pl`. Prices (`item_value`) use `%WORTH` and do not know the hero.
