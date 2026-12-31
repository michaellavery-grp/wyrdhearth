package Wyrdhearth::Game;
# Game flow: title, hero creation, the overworld, time, encounters, death.
# Places (towns, dungeons, holds) are in Places.pm; the fight screen is in Fight.pm.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use List::Util qw(max min first sum0);
use POSIX qw(ceil);
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules;
use Wyrdhearth::Battle;
use Wyrdhearth::World;
use Wyrdhearth::Save;
use Wyrdhearth::Fight;
use Wyrdhearth::Places;
use Wyrdhearth::Lands;
use Wyrdhearth::Lords;
our $VERSION = '1.0.0';

my %MOVE = (UP => [0, -1], DOWN => [0, 1], LEFT => [-1, 0], RIGHT => [1, 0], k => [0, -1], j => [0, 1], h => [-1, 0], l => [1, 0],
    y => [-1, -1], u => [1, -1], b => [-1, 1], n => [1, 1]);
our %SITE_LOOK = (T => ['O', 'yellow'], D => ['>', 'orange'], W => ['&', 'red'], K => ['&', 'purple'], '+' => ['+', 'ice'], '?' => ['?', 'pink'], H => ['H', 'lime'], C => ['C', 'lime'], X => ['X', 'red'], L => ['M', 'pink']);
our %ELCOL = (phys => 'white', fire => 'orange', frost => 'ice', storm => 'yellow', holy => 'yellow', shadow => 'purple', nature => 'lime', arcane => 'pink');

sub new ($class, %o) { bless { ui => $o{ui}, save => Wyrdhearth::Save->new($o{dir}), pause => $o{pause} // 1 }, $class }
sub h ($g) { $g->{S}{h} }
sub ui ($g) { $g->{ui} }

# ================================================================ title
my %FONT = (
    W => ['#   #', '#   #', '# # #', '## ##', '#   #'], Y => ['#   #', ' # # ', '  #  ', '  #  ', '  #  '], R => ['#### ', '#   #', '#### ', '#  # ', '#   #'],
    D => ['#### ', '#   #', '#   #', '#   #', '#### '], H => ['#   #', '#   #', '#####', '#   #', '#   #'], E => ['#####', '#    ', '###  ', '#    ', '#####'],
    A => [' ### ', '#   #', '#####', '#   #', '#   #'], T => ['#####', '  #  ', '  #  ', '  #  ', '  #  ']);
our $BLURB = 'Nine Hearths once held back the dark. Two are lost, six lie in the hands of things that should not hold a fire, and in the first of them sits the king who put it out.';
sub _fire ($g, $y0, $rows, $C) {    # a small heat simulation, drawn in ASCII
    my $f = $g->{fire} ||= [];
    my @ch = split //, ' .:*sS#%@';
    my @cl = qw(f1 f1 f2 f2 f3 f3 f4 f4 f5);
    $f->[$rows] = [map { chance(72) ? 7 + rand 2 : rand 5 } 0 .. $C - 1];
    for my $y (0 .. $rows - 1) {
        my $n = $f->[$y + 1] || [];
        $f->[$y] = [map { my $x = $_; my $v = (($n->[$x] || 0) * 2 + ($n->[max(0, $x - 1)] || 0) + ($n->[min($C - 1, $x + 1)] || 0)) / 4 - rand(5.4 / $rows * 1.35); $v < 0 ? 0 : $v } 0 .. $C - 1];
    }
    for my $y (0 .. $rows - 1) {
        my ($run, $rc, $rx) = ('', '', 0);
        for my $x (0 .. $C - 1) {
            my $v = min(8, int $f->[$y][$x]);
            if ($cl[$v] ne $rc) { $g->ui->put($y0 + $y, $rx, $run, $rc, $rc eq 'f5') if length $run; ($run, $rc, $rx) = ('', $cl[$v], $x) }
            $run .= $ch[$v];
        }
        $g->ui->put($y0 + $y, $rx, $run, $rc, 0);
    }
}
sub title ($g) {
    my $ui = $g->ui;
    my @m = (['New hero', 'n'], ['Continue a chronicle', 'c'], ['How to play', 'h'], ['Keepers of the Flame', 'k'], ['Hall of the Fallen', 'f'], ['Quit', 'q']);
    my $cur = $g->{save}->list ? 1 : 0;
    while (1) {
        my ($R, $C) = $ui->size;
        $ui->clear;
        if ($R < 24 || $C < 80) { $ui->put(0, 0, 'Wyrdhearth needs a terminal of 80 x 24.'); $ui->put(1, 0, "This one is $C x $R. Enlarge it, or Q quits.") }
        else {
            my $rows = max(4, $R - 20);
            my $top = $R > 30 ? 2 : 1;
            $g->_fire($R - $rows - 1, $rows, $C);
            my $x = int(($C - 69) / 2);
            my @lc = qw(f5 f4 f4 f3 f2);
            my $i = 0;
            for my $ch (split //, 'WYRDHEARTH') { $ui->put($top + $_, $x + 7 * $i, $FONT{$ch}[$_], $lc[$_], 1) for 0 .. 4; $i++ }
            my $sub = 'Roll a hero. Win a banner. Raise a roof. Put the fire back.';
            $ui->put($top + 6, int(($C - length $sub) / 2), $sub, 'tan');
            my $y = $top + 8;
            for (0 .. $#m) { $ui->put($y + $_, $x + 1, sprintf(' %-22s', $m[$_][0]), $_ == $cur ? 'yellow' : 'white', $_ == $cur ? 3 : 0) }
            my @how = ('Explore on foot; bump into things. Danger grows', 'with distance from home. Rest in towns.', 'Level 8-10: magic garb, a relic, and followers',
                'called by your race and class. Win a land of your', 'own, build a hold at 15, and lead an army. Six', 'Embers open the way to the Unlit King.');
            $ui->put($y + $_, $x + 25, substr($how[$_], 0, $C - $x - 25), 'grey') for 0 .. $#how;
            my $foot = "arrows + Enter, or a letter   v$VERSION";
            $ui->put($R - 1, int(($C - length $foot) / 2), $foot, 'grey');
        }
        $ui->flush;
        my $k = $ui->key(90);
        next if $k eq '' || $k eq 'RESIZE';
        my $go = $k eq 'ENTER' ? $m[$cur][1] : '';
        if ($k eq 'UP') { $cur = ($cur - 1) % @m } elsif ($k eq 'DOWN') { $cur = ($cur + 1) % @m }
        elsif (my $hit = first { $_->[1] eq lc $k } @m) { $go = $hit->[1] }
        next if $go ne 'q' && ($R < 24 || $C < 80);
        return if $go eq 'q';
        if ($go eq 'n') { $g->play if $g->create } elsif ($go eq 'c') { $g->play if $g->continue_game }
        elsif ($go eq 'h') { $g->help } elsif ($go eq 'f') { $g->hall } elsif ($go eq 'k') { $g->keepers }
    }
}
sub help ($g) {
    $g->ui->say('How to play', [
        $BLURB, '',
        ['THE GOAL', 'yellow'], 'Grow strong, defeat the six Wardens in their lairs (&), take the Ember each one guards, then walk into the First Hearth and end the Unlit King.', '',
        ['MOVING', 'yellow'], 'Arrows or h j k l, and y u b n for diagonals. Walk onto a town (O), dungeon (>), wayshrine (+) or curiosity (?) to enter it.',
        'g  travel to a known place    m  world map', 'i  pack and gear              C  character', 'p  draughts and bandages      f  followers and orders', 'r  rest (camp kit helps)      t  tasks',
        'c  heal, or a lasting spell   e  your companion', 'L  lords of the land', '?  this help', 'B  build a hold (level 15)', 'S  save                       Q  save and quit', '',
        ['TASKS', 'yellow'], 'Notice boards in towns offer work. g lists your tasks first and takes you to each one; so does Enter in the task list (t). To cull foes, go to their region and choose the task again to hunt. The map (m) names every region and marks tasks with !.', '',
        ['DANGER', 'yellow'], 'The panel shows the level of the land you stand in. Two or more above your own is a bad idea. Nights are worse. Roads are safer. Foes match the level shown, give or take one, so easy land stays easy. Travelling with g keeps to safer paths: nothing much above your own level finds you there.', '',
        ['FIGHTING', 'yellow'], 'a attack, 1-6 or c for skills, d defend (halves blows, gathers focus), i items, o follower orders, f flee. Left and right choose a target. Every kind of foe has a weakness: the dead hate holy fire, beasts fear flame.', '',
        ['SHOOTING AND CASTING', 'yellow'], 'Underground you can strike from afar. a then a direction shoots a bow, looses a bolt from a staff or wand, or throws a dagger (short range). c casts a spell or skill, then asks for a direction. Enter instead of a direction picks the nearest foe. A sleeping target takes more harm; a wounded one comes running. In the open, archers and casters often strike before every foe has reached them.', '',
        ['LASTING SPELLS', 'yellow'], 'Mages, clerics, shamans and necromancers have spells that hold for 12 or 24 hours, such as Mage Armour. Cast them with c before trouble starts. The panel counts down the hours. Attacks from afar are at full strength only against foes that have not noticed you, and half strength after that.', '',
        ['DUNGEONS', 'yellow'], 'A small letter is a lone foe; a CAPITAL is a pack. The panel lists who is in sight, how many, and how the fight looks: easy, fair, risky, hard or DEADLY. x explores by itself, goes to meet anything awake, and stops beside chests; . waits and searches again. > walks to the stairs once seen. $ is a chest: step onto it, or press Enter beside it. ~ is a fountain, ^ a trap, + a door, B the hoard, guarded by the master (&). < leads back out.', '',
        ['TRAPS, LOCKS AND SECRETS', 'yellow'], 'Some chests are locked, some are trapped, and some rooms are behind secret doors. Rogues find traps before they step on them, disarm them, and pick locks. Anyone else can force a lock or leave it. Force is loud, each failure hurts, and too many jam the chest for good. Elves see most secret doors and dwarves feel the hollow behind them; rogues find many, others few.', '',
        ['TWO BLADES', 'yellow'], 'From level 3 a rogue can wield a dagger, dirk or shortsword in the off hand. It strikes after each attack, and after each skill aimed at one foe.', '',
        ['COMPANIONS', 'yellow'], 'From level 3 a ranger can tame a wild animal and a mage can call a familiar: press e. Anyone else can buy a dog, cat or hawk in towns or from traders. Each kind has its own talent, and grows with you. Knocked out, it stays out of fights until healed. In a hardcore chronicle it can die.', '',
        ['SKILLS OF OTHERS', 'yellow'], 'Followers and companions gain levels by winning battles with you. Each level, up to 10, they learn a skill or improve one. The first of each kind come first; more open at levels 4, 5, 7 and 8. Only two can be in use at a time, three from level 7: choose them with f or e, or pick a whole defensive or aggressive set.', '',
        ['HEALING OTHERS', 'yellow'], 'Most followers who fall are only wounded. They stay with you but sit out fights until healed. A night of rest heals everyone. In the wild or underground, press p: a bandage kit helps a companion or two followers, and a draught can be given to either. Paladins, clerics and shamans can also heal others with c.', '',
        ['GROWING', 'yellow'], 'Each level raises one attribute of your choice. At 8 you receive magic garb. At 9 you are called: a captain gets guards, a prophet gets cultists, a necromancer gets the necromancer\'s usual. At 10 your relic weapon finds you. From 9 to 14 you win a land of your own, and at 15 you raise a hold in it.', '',
        ['THE FOUNDING', 'yellow'], 'Your people and craft decide what country your land lies in. g leads you there. Your guild gives you the charter. Search for the place (C), then make peace with three great wild powers or fight them, drive out what preys on the land, raise its heart, and face the one who says it is theirs. Each step has a level. Nobody passes level 14 before the last; experience you earn meanwhile is kept. Powers you win over send their kindred to your army.', '',
        ['GUILDS', 'yellow'], 'Every craft has a guild with a hall in every town. At levels 5, 10, 15 and 20 you can stand trial there for a higher rank: one fight, alone, against the master. Nobody dies of it. Each rank gives +2% power and +5 health.', '',
        ['WON LAND', 'yellow'], 'The map changes where you have won: around your land as the Founding goes on, around your hold as it grows, and wherever you clear a dungeon, beat a Warden or break a war host. You meet far less trouble on tamed ground.', '',
        ['ARMIES', 'yellow'], 'At your hold, build dwellings and hire soldiers of your own people and craft. New ones come every week, and a dwelling can be improved, with everyone from it. A first-aid tent mends stacks in battle and saves some of the fallen. Choose who marches with you, and go and meet the war hosts (X on the map) before they come to your gate.', '',
        ['RIVAL LORDS', 'yellow'], 'From level 9 four other lords roam the map (L), plunder dungeons, claim land in their own colours and raise holds (M). Press L to see how everyone stands, what they are up to, and to ride to them. On the road you can talk, trade news, make a truce, duel, or give battle. Each wants different things. A lord who neither likes nor fears you will march on your hold: you get a warning, and time to meet them, man the walls, or pay.', '',
        ['SIEGES', 'yellow'], 'Lay siege to a lord\'s hold with an army. The wall and gate must be battered down (point at them, Enter) unless you have flyers. Take a hold, and you can swear its lord to your service, for gold and soldiers every week, or turn them out and keep the land. Your own walls protect you in the same way: improve them.', '',
        ['ON THE FIELD', 'yellow'], 'Each stack moves and strikes in order of speed. Move the brackets and press Enter: an empty square to go there, a foe to strike or shoot. Tab finds the next foe in reach, c casts your own spell once a round, d digs in, w waits, a lets your captains fight. Guard your archers; strike theirs.', '',
       
        ['DYING', 'yellow'], 'In an ordinary chronicle you wake in town, poorer. In a HARDCORE chronicle you die, the save is erased, and your name is carved in the Hall of the Fallen.'], w => 74);
}
sub hall ($g) {
    my $l = $g->{save}->hall;
    return $g->ui->say('Hall of the Fallen', 'The stone is blank. It is patient.') unless @$l;
    $g->ui->menu(title => 'Hall of the Fallen', items => [map { my $e = $_; {
        t => sprintf('%5d  %-18s level %-2d %s', $e->{score}, $e->{name}, $e->{lvl}, $e->{won} ? '*' : ''), c => $e->{won} ? 'yellow' : 'white',
        d => [[$e->{name}, 'yellow'], "$RACE{$e->{race}}{n} $CLASS{$e->{cls}}{n}, level $e->{lvl}", $e->{title} || (), '', $e->{fate}, "Day $e->{day}. $e->{kills} foes slain.", ($e->{hard} ? ['Hardcore', 'red'] : ())] } } @$l]);
}
sub keepers ($g) {    # those who finished the story
    my $l = $g->{save}->keepers;
    return $g->ui->say('Keepers of the Flame', 'Nobody has rekindled the First Hearth yet. The page is ready, and somebody has sharpened a pen.') unless @$l;
    $g->ui->menu(title => 'Keepers of the Flame', items => [map { my $e = $_; {
        t => sprintf('%5d  %-18s day %d', $e->{score}, $e->{name}, $e->{day}), c => $e->{hard} ? 'orange' : 'yellow',
        d => [['       )', 'f4'], ['      ( )', 'f3'], ['     (_*_)', 'f2'], '', [$e->{name}, 'yellow'], "$RACE{$e->{race}}{n} $CLASS{$e->{cls}}{n}, level $e->{lvl}", ($e->{title} ? [$e->{title}, 'orange'] : ()), '', $e->{fate}, "$e->{kills} foes slain" . (defined $e->{deaths} ? ", fallen $e->{deaths} times." : '.'),
            ($e->{hold} ? "The fire burns at $e->{hold}." : ()), ($e->{pet} ? "With $e->{pet}." : ()), ($e->{hard} ? ['Hardcore: never fell once.', 'red'] : ())] } } @$l]);
}
sub continue_game ($g) {
    while (1) {
        my @l = $g->{save}->list;
        if (!@l) { $g->ui->say('Chronicles', 'There are no chronicles yet. Roll a new hero.'); return 0 }
        $g->ui->clear;
        my ($i, $k) = $g->ui->menu(title => 'Continue a chronicle', keys => 'X', help => 'Enter opens, X erases, Esc goes back', items => [map { my $h = $_->[1]{h}; {
            t => sprintf('%-18s level %-2d %s', $h->{name}, $h->{lvl}, $h->{hard} ? 'hardcore' : ''), c => $h->{hard} ? 'red' : 'white',
            d => [[$h->{name}, 'yellow'], "$RACE{$h->{race}}{n} $CLASS{$h->{cls}}{n}", ($h->{ret} ? (calling($h))[0] : ()), "Day $_->[1]{day}, $h->{gold} gold",
                scalar(keys %{ $h->{embers} }) . ' of 6 Embers', ($h->{hold} ? hold_name($h->{hold}) : ())] } } @l]);
        return 0 unless defined $i;
        if ($k eq 'X') { $g->{save}->remove($l[$i][1]) if $g->ui->confirm('Erase', "Erase the chronicle of $l[$i][1]{h}{name} for good?"); next }
        $g->{S} = $l[$i][1];
        skill_tidy($g->h);
        my $left = delete $g->{S}{infight};
        if ($left && $left eq 'field') {
            my $a = $g->h->{army} || {};
            for (keys %$a) { $a->{$_} = int($a->{$_} / 2); delete $a->{$_} unless $a->{$_} }
            $g->ui->say('You remember running', 'You left the field in the middle of a battle. So did half of your army, in every direction.');
            $g->store;
        }
        elsif ($left) {
            my $h = $g->h;
            $h->{hp} = max(1, int($h->{hp} * .25)); $h->{gold} = int($h->{gold} * .75);
            $g->{S}{dun} = undef;
            $g->ui->say('You remember running', 'You left in the middle of a fight. You got away, barely, and not with everything.');
            $g->store;
        }
        $g->tame_past;
        $g->found_check;
        return 1;
    }
}

# ================================================================ hero creation
sub create ($g) {
    my $ui = $g->ui;
    my ($race, $cls, $attr);
    my $step = 0;
    my %cur = (0, 0, 1, 0);
    while ($step < 3) {
        $ui->clear;
        if ($step == 0) {
            my ($i) = $ui->menu(title => 'Choose your people', cur => $cur{0}, items => [map { my $r = $RACE{$_}; { t => $r->{n}, d => [[$r->{n}, 'yellow'], $r->{d}, '',
                [join(', ', map { sprintf '%s %+d', $ATTR_NAME{$_}, $r->{mod}{$_} } grep { $r->{mod}{$_} } @ATTR), 'lime'], [$r->{perk}, 'ice']] } } @RACES]);
            return 0 unless defined $i;
            $race = $RACES[$i]; $cur{0} = $i; $step = 1;
        } elsif ($step == 1) {
            my ($i) = $ui->menu(title => "Choose your craft, $RACE{$race}{n}", cur => $cur{1}, items => [map { my $k = $_; my $c = $CLASS{$k}; my ($t, undef, $m) = @{ $CALLING{$race}{$k} };
                { t => $c->{n}, d => [[$c->{n}, 'yellow'], $c->{d}, '', ["Lives by $ATTR_NAME{$c->{key}}", 'lime'], 'Health ' . $c->{hp} . ' +' . $c->{hpl} . '/level, wears ' . ($WT[ $c->{arm} ][0]) . ($c->{shield} ? ' and shield' : ''),
                    "Weapons: @{$c->{weap}}", '', ["Destiny: $t", 'orange'], "Followers: $m", "Favoured hold: $HOLD{$c->{hold}}{n}"] } } @CLASSES]);
            if (!defined $i) { $step = 0; next }
            $cls = $CLASSES[$i]; $cur{1} = $i; $step = 2;
        } else {
            $attr = $g->_roll_screen($race, $cls);
            $step = $attr ? 3 : 1;
        }
    }
    $ui->clear;
    my $name;
    until (defined $name && length $name) { $name = $ui->prompt('Your name', 'What will they carve on the stone, or sing in the hall?', $name // rnd_name()); return 0 unless defined $name }
    $ui->clear;
    my ($m) = $ui->menu(title => 'How shall fate treat you?', items => [
        { t => 'Ordinary chronicle', d => [['Ordinary', 'yellow'], 'Fall in battle and you wake in the last town, missing some gold and some pride.'] },
        { t => 'HARDCORE', c => 'red', d => [['Hardcore', 'red'], 'One life. When you die the save is erased and your name goes to the Hall of the Fallen. The game saves itself as you go; there is no turning back.'] }]);
    return 0 unless defined $m;
    my $seed = $ui->prompt('World seed', 'Leave this empty for a world nobody has ever seen, or type a word to share a world with a friend.', '');
    return 0 unless defined $seed;
    if (length $seed) { my $n = 5381; $n = ($n * 33 + ord) % 4294967296 for split //, lc $seed; $seed = $n } else { $seed = reseed() }
    $ui->clear; $ui->put(2, 4, 'Raising mountains, drowning islands, lighting windows...', 'tan'); $ui->flush;
    my $w = new_world($seed);
    $g->{S} = { h => new_hero(name => $name, race => $race, cls => $cls, attr => $attr, hard => $m), w => $w, x => $w->{start}[0], y => $w->{start}[1], day => 1, hour => 8,
        id => sprintf('%08x', int rand 2**32), log => [], quests => [], shop => {}, board => {}, home => $w->{at}{"$w->{start}[0],$w->{start}[1]"}, calm => 6, ms => {}, dun => undef };
    reveal_around($w, @{ $w->{start} }, 6);
    my $town = $w->{sites}[ $g->{S}{home} ];
    $ui->clear;
    $ui->say('The night before', [$BLURB, '', "In $town->{n} the lamps have been burning lower each winter. Last night the last of them went out. By morning you had packed.", '',
        'You carry your ' . lc(item_name($g->h->{gear}{weapon})) . ', three red draughts, a shard of hearthstone that knows the way home, and no plan.', '',
        ['The notice board in town has work. ? shows help.', 'yellow']]);
    $g->log("You stand at the gate of $town->{n}. The road is that way. All of it.");
    $g->store;
    return 1;
}
sub _quality ($t) { $t >= 84 ? ['Legend in waiting', 'orange'] : $t >= 78 ? ['Heroic', 'purple'] : $t >= 73 ? ['Gifted', 'yellow'] : $t >= 68 ? ['Capable', 'lime'] : $t >= 62 ? ['Ordinary', 'white'] : ['Endearing', 'grey'] }
sub _roll_screen ($g, $race, $cls) {    # returns the raw rolls, or undef to go back
    my $ui = $g->ui;
    my ($a, $keep, $sw, $rolls) = (roll_attrs(), undef, undef, 1);
    my $key = $CLASS{$cls}{key};
    my $sel = 0;
    while (1) {
        my ($R, $C) = $ui->size;
        $ui->clear;
        my ($y, $x) = (max(0, int(($R - 20) / 2)), int(($C - 70) / 2));
        $ui->box($y, $x, 20, 70, "$RACE{$race}{n} $CLASS{$cls}{n}: roll your attributes");
        $ui->put($y + 2, $x + 4, sprintf('%-10s %5s %5s %6s %6s  %5s', '', 'Dice', 'Race', 'Total', 'Bonus', 'Aside'), 'grey');
        my $t = 0;
        for my $i (0 .. $#ATTR) {
            my $k = $ATTR[$i];
            my $m = $RACE{$race}{mod}{$k} || 0;
            my $v = $a->{$k} + $m; $t += $a->{$k};
            $ui->put($y + 3 + $i, $x + 3, sprintf('%s%-10s %5d %5s %6d %+6d  %5s %s', defined $sw && $sw == $i ? '*' : ' ', $ATTR_NAME{$k}, $a->{$k}, $m ? sprintf('%+d', $m) : '', $v, mod($v), $keep ? $keep->{$k} : '-',
                $k eq $key ? '<- your craft' : $k eq 'vig' ? '   health' : $k eq 'pre' ? '   followers' : ''), $k eq $key ? 'yellow' : $v >= 16 ? 'lime' : $v < 9 ? 'red' : 'white', $sel == $i ? 2 : 0);
        }
        my $q = _quality($t);
        $ui->put($y + 10, $x + 4, "Dice total $t", 'white', 1);
        $ui->put($y + 10, $x + 20, $q->[0], $q->[1], 1);
        $ui->put($y + 10, $x + 46, "Roll number $rolls", 'grey');
        $ui->put($y + 11, $x + 4, $keep ? 'Set aside: a whole roll of six, total ' . sum0(values %$keep) . '. R never touches it.' : 'Nothing set aside. You can keep one whole roll of six.', 'tan');
        my @h = (['R', 'roll again, as often as you like'], ['K', $keep ? 'trade places: this whole roll and the one set aside' : 'keep this whole roll safe and roll another'], ['S', 'move numbers: S on one attribute, then S on another'], ['Enter', 'accept'], ['Esc', 'back']);
        for (0 .. $#h) { $ui->put($y + 13 + $_, $x + 4, $h[$_][0], 'yellow', 1); $ui->put($y + 13 + $_, $x + 11, $h[$_][1]) }
        $ui->flush;
        my $k = $ui->key;
        if ($k eq 'UP') { $sel = ($sel - 1) % 6 } elsif ($k eq 'DOWN') { $sel = ($sel + 1) % 6 }
        elsif (lc $k eq 'r' || $k eq ' ') { $a = roll_attrs(); $rolls++; $sw = undef }
        elsif (lc $k eq 'k') { if ($keep) { ($a, $keep) = ($keep, $a) } else { $keep = $a; $a = roll_attrs(); $rolls++ } $sw = undef }
        elsif (lc $k eq 's') { if (defined $sw) { @$a{ @ATTR[$sw, $sel] } = @$a{ @ATTR[$sel, $sw] }; $sw = undef } else { $sw = $sel } }
        elsif ($k eq 'ENTER') { return $a } elsif ($k eq 'ESC') { return undef }
    }
}

# ================================================================ the main loop
sub log ($g, $t, $c = 'white') { my $l = $g->{S}{log}; push @$l, [$t, $c]; splice @$l, 0, @$l - 60 if @$l > 60 }
sub store ($g) { return if $g->{S}{dead}; $g->{save}->save($g->{S}) }
sub night ($g) { my $h = $g->{S}{hour}; $h < 6 || $h >= 20 }
sub play ($g) {
    delete $g->{S}{$_} for qw(game format);
    while (1) {
        my $r = eval { $g->_turn while 1; 1 };
        my $e = $@;
        if (ref $e eq 'HASH' && $e->{quit}) { $g->store; return }
        if (ref $e eq 'HASH' && $e->{dead}) { return if $g->_death($e->{dead}); next }
        if (ref $e eq 'HASH' && $e->{hangup}) { $g->store unless $g->{fighting}; die $e }
        die $e;
    }
}
sub _turn ($g) {
    my $S = $g->{S};
    return $g->dungeon_turn if $S->{dun};
    $g->draw;
    if (@{ $S->{news} || [] }) { my $n = shift @{ $S->{news} }; $g->ui->say($n->[0], [@$n[1 .. $#$n]]); return }
    return $g->siege_due if defined $S->{siege};
    my $k = $g->ui->key;
    my $mv = $MOVE{$k};
    if ($mv) { $g->step(@$mv); return }
    if ($k eq 'ENTER' || $k eq ' ') { my $s = site_at($S->{w}, $S->{x}, $S->{y}); $s ? $g->visit($s) : $g->log('Nothing here but weather.', 'grey') }
    elsif ($k eq 'g') { $g->travel } elsif ($k eq 'm') { $g->world_map } elsif ($k eq 'r') { $g->camp }
    elsif ($k eq 'B') { $g->build_hold }
    else { $g->common_key($k) }
}
sub common_key ($g, $k) {    # keys that work in the wild and underground
    if ($k eq 'i') { $g->inventory } elsif ($k eq 'C') { $g->sheet } elsif ($k eq 'c') { $g->cast } elsif ($k eq 'a') { $g->shoot } elsif ($k eq 'e') { $g->companion } elsif ($k eq 'p') { $g->use_item } elsif ($k eq 'f') { $g->followers }
    elsif ($k eq 't') { $g->tasks } elsif ($k eq 'L') { $g->lords_screen } elsif ($k eq '?') { $g->help }
    elsif ($k eq 'S') { $g->store; $g->log('Your chronicle is saved.', 'lime') }
    elsif ($k eq 'Q') { die { quit => 1 } if $g->ui->confirm('Leave', 'Save and return to the title?') }
}
sub draw ($g) {    # the overworld
    my ($S, $ui, $w) = ($g->{S}, $g->ui, $g->{S}{w});
    my ($R, $C) = $ui->size;
    $ui->clear;
    my ($vw, $vh) = ($C - 29, $R - 6);
    my ($ox, $oy) = (clamp($S->{x} - int($vw / 2), min(0, $W - $vw), max(0, $W - $vw)), clamp($S->{y} - int($vh / 2), min(0, $H - $vh), max(0, $H - $vh)));
    $ox = -int(($vw - $W) / 2) if $vw > $W;
    $oy = -int(($vh - $H) / 2) if $vh > $H;
    my $night = $g->night;
    my $own = $w->{tame} && $HEART{ (homeland($g->h))[1] }{land};
    for my $r (0 .. $vh - 1) {
        my $y = $oy + $r;
        next if $y < 0 || $y >= $H;
        my ($run, $rc, $rx) = ('', '', 0);
        for my $c (0 .. $vw - 1) {
            my $x = $ox + $c;
            my ($ch, $col) = (' ', 'dim');
            if (known_at($w, $x, $y)) {
                my $B = $BIOME{ biome_at($w, $x, $y) };
                $ch = substr $B->{g}, ($x * 7 + $y * 13 + (($x * $y) % 5)) % length $B->{g}, 1;
                if ($own && $B->{c} ne '=' && tamed_at($w, $x, $y)) { $ch = substr $own->[0], ($x * 3 + $y * 5) % length $own->[0], 1; $B = { col => $own->[1] } }
                elsif ($B->{c} ne '=' && (my $o = realm_at($w, $x, $y))) { my $l = $S->{lords}[ $o - 1 ]; my $t = $HEART{ $HOMELAND{ $l->{race} }{ $l->{cls} }[1] }{land}[0]; $ch = substr $t, ($x * 3 + $y * 5) % length $t, 1; $B = { col => $l->{col} } }
                $col = $night && (($x - $S->{x}) / 1.8)**2 + ($y - $S->{y})**2 > 14 ? 'night' : $B->{col};
            }
            if ($col ne $rc) { $ui->put($r, $rx, $run, $rc) if length $run; ($run, $rc, $rx) = ('', $col, $c) }
            $run .= $ch;
        }
        $ui->put($r, $rx, $run, $rc) if length $run;
    }
    for my $s (@{ $w->{sites} }) {
        my ($r, $c) = ($s->{y} - $oy, $s->{x} - $ox);
        next if !$s->{known} || $r < 0 || $c < 0 || $r >= $vh || $c >= $vw;
        my $l = $SITE_LOOK{ $s->{t} };
        $l = ['H', 'f4'] if $s->{t} eq 'H' && $g->h->{won};    # the First Fire can be seen from afar
        $ui->put($r, $c, $l->[0], $s->{done} ? 'grey' : $s->{col} || $l->[1], 1);
    }
    for my $l (grep { $g->lord_seen($_) && !lord_home($_) } $g->lords) {
        my ($r, $c) = ($l->{y} - $oy, $l->{x} - $ox);
        $ui->put($r, $c, 'L', $l->{col}, 3) if $r >= 0 && $c >= 0 && $r < $vh && $c < $vw;
    }
    $ui->put($S->{y} - $oy, $S->{x} - $ox, '@', 'white', 3);
    my $b = $BIOME{ biome_at($w, $S->{x}, $S->{y}) };
    my $s = site_at($w, $S->{x}, $S->{y});
    my $dl = danger_at($w, $S->{x}, $S->{y});
    my $gap = $dl - $g->h->{lvl};
    my $rl = realm_at($w, @$S{qw(x y)});
    $g->panel($C - 28, $R, [$s ? $s->{n} : tamed_at($w, @$S{qw(x y)}) ? "Tamed: $b->{n}" : $rl ? "Land of $S->{lords}[$rl - 1]{short}" : $b->{n}, $rl && !$s ? $S->{lords}[$rl - 1]{col} : 'yellow'], [sprintf('Land level %d: %s', $dl, $gap >= 4 ? 'DEADLY' : $gap >= 2 ? 'dangerous' : $gap >= 0 ? 'even' : 'easy'), $gap >= 4 ? 'red' : $gap >= 2 ? 'orange' : 'lime']);
    $g->draw_log($R - 6, $C, 5);
    $ui->flush;
}
sub draw_log ($g, $y, $C, $n) {
    my $ui = $g->ui;
    $ui->put($y, 0, '-' x ($C - 29), 'grey');
    my @l = map { my ($t, $c) = @$_; my @w = $ui->wrap($t, $C - 31); map { [$_, $c] } @w } @{ $g->{S}{log} }[max(0, @{ $g->{S}{log} } - $n) .. $#{ $g->{S}{log} }];
    @l = @l[-$n .. -1] if @l > $n;
    $ui->put($y + 1 + $_, 1, $l[$_][0], $l[$_][1]) for 0 .. $#l;
}
sub panel ($g, $x, $R, @place) {
    my ($S, $ui, $h) = ($g->{S}, $g->ui, $g->h);
    my $d = derive($h);
    $ui->put($_, $x - 1, '|', 'grey') for 0 .. $R - 1;
    my $y = 0;
    my $line = sub ($t, $c = 'white', $f = 0) { $ui->put($y, $x + 1, substr($t, 0, 26), $c, $f) if $y < $R - 1; $y++ };
    $line->($h->{name}, 'yellow', 1);
    $line->("$RACE{$h->{race}}{n} $CLASS{$h->{cls}}{n} $h->{lvl}");
    $line->((calling($h))[0], 'orange') if $h->{ret};
    $ui->bar($y++, $x + 1, 26, $h->{hp}, $d->{hp}, $h->{hp} < $d->{hp} * .3 ? 'red' : 'lime', "Health $h->{hp}/$d->{hp}");
    $ui->bar($y++, $x + 1, 26, $h->{fp}, $d->{fp}, 'ice', "Focus $h->{fp}/$d->{fp}");
    $h->{lvl} < $MAX_LEVEL ? $ui->bar($y++, $x + 1, 26, $h->{xp}, xp_need($h->{lvl}), 'tan', "Exp $h->{xp}/" . xp_need($h->{lvl})) : $line->('Exp: at the summit', 'tan');
    $line->("Guild: trial awaits", 'yellow') if guild_due($h) && !$S->{dun};
    $line->('Win your land to pass 14', 'orange') if land_due($h) && $h->{xp} >= xp_need($h->{lvl});
    $line->(sprintf('Power %d  Armour %d', $d->{power}, $d->{arm}));
    $line->("Gold $h->{gold}" . ($h->{bless} > 0 ? '  Blessed' : ''), 'yellow');
    $line->("$BOON{$_}{n} $h->{boon}{$_}h", $h->{boon}{$_} <= 3 ? 'orange' : 'ice') for sort keys %{ $h->{boon} || {} };
    if ($h->{ret}) {
        my (undef, $o, $m) = calling($h);
        my $u = muster($h);
        $line->(plural($u->{with}, $o, $m) . " ($u->{all}/$u->{cap})", 'orange');
        my @far = (($u->{home} ? "$u->{home} home" : ()), ($u->{out} ? "$u->{out} away" : ()), ($u->{back} ? "$u->{back} returned" : ()));
        my $hurt = "$u->{hurt} wounded";
        if ($u->{hurt} && length(join ', ', $hurt, @far) <= 24) { unshift @far, $hurt } elsif ($u->{hurt}) { $line->("  $hurt", 'red') }
        $line->('  ' . join(', ', @far), $far[0] eq $hurt ? 'red' : $u->{back} ? 'yellow' : 'orange') if @far;
    }
    if (my $p = $h->{pet}) { $line->("$p->{n}: " . ($p->{down} ? 'down, needs care' : $p->{stay} ? 'staying back' : "$PET{$p->{k}}{n} $p->{hp}/" . pet_max($h)), $p->{down} ? 'red' : 'tan') }
    $line->('Army ' . army_size($h->{army}) . ', strength ' . army_strength($h, $h->{army}), 'lime') if army_size($h->{army});
    my $e = keys %{ $h->{embers} };
    $line->("Embers $e/6  " . '*' x $e, 'red') if $e || $h->{lvl} >= 8;
    $line->('HARDCORE', 'red', 1) if $h->{hard};
    $line->("$_->{short} marches: " . plural(ceil(@{ $_->{goal}{path} } * $Wyrdhearth::Game::STRIDE / 24), 'day'), 'red', 1) for grep { $_->{goal} && $_->{goal}{k} eq 'hero' } $g->lords;
    $y++;
    $line->(@$_) for @place;
    $line->(sprintf('Day %d, %02d:00 %s', @$S{qw(day hour)}, $g->night ? '(night)' : ''), $g->night ? 'night' : 'white');
    $y++;
    my @sight = $S->{dun} ? @{ $g->{sight} || [] } : ();
    if (@sight) {
        $line->('In sight:', 'grey');
        for (@sight[0 .. min(2, $#sight)]) { $line->($_->[0], $_->[2]); $line->("  $_->[1]", $_->[2]) }
        $y++;
    }
    $line->('Land: ' . $g->found_short, 'yellow') if $g->found_on && !@sight;
    my $q = @sight ? 9 : 0;    # while foes are in sight they matter more than tasks
    for (@{ $S->{quests} }) { last if ++$q > 3; $line->(($g->task_done($_) ? '* ' : '- ') . $g->task_short($_), $g->task_done($_) ? 'lime' : 'tan') }
    $y++ if $q && !@sight;
    if ($y < $R - 6) {
        $line->($_, 'grey') for $S->{dun} ? ('a shoot     c cast', 'x explore   > stairs', 'i pack      C character', 'p draught   f followers', 'Enter use   ? help') : ('g travel    m map', 'i pack      C character', 'p draught   f followers', 'r rest      t tasks', 'L lords     ? help', 'Q save, quit');
    }
}

# ================================================================ travelling
sub step ($g, $dx, $dy) {    # returns true if something happened that should stop a long walk
    my ($S, $w, $h) = ($g->{S}, $g->{S}{w}, $g->h);
    my ($x, $y) = ($S->{x} + $dx, $S->{y} + $dy);
    my $bk = biome_at($w, $x, $y);
    if ($bk eq 'sea') { $g->log('The Cold Sea. You brought no boat.', 'grey') if !@{ $S->{log} } || $S->{log}[-1][0] !~ /Cold Sea/; return 1 }
    my $was = biome_at($w, @$S{qw(x y)});
    @$S{qw(x y)} = ($x, $y);
    my $d = derive($h);
    my $B = $BIOME{$bk};
    $g->log("You enter " . ($B->{n} =~ /^The/ ? lcfirst $B->{n} : "the $B->{n}") . '.', 'grey') if $was ne $bk && $bk ne 'road' && $was ne 'road';
    my @new = reveal_around($w, $x, $y, max(2, $d->{sight} - 1 - ($g->night ? 2 : 0) + ($bk eq 'mountain' ? 2 : 0)));
    for (@new) { $g->log(ucfirst(site_word($_)) . " sighted: $_->{n}" . ($_->{t} =~ /[DWK]/ ? " (level $_->{lv})." : '.'), $_->{t} eq 'T' ? 'yellow' : 'pink') }
    my $hours = $h->{cls} eq 'ranger' ? min(2, $B->{h}) : $B->{h};
    $g->pass($hours, .025);
    my $s = site_at($w, $x, $y);
    if ($s) { $s->{known} = 1; $g->draw; $g->visit($s) unless $s->{done} && $s->{t} ne 'H'; return 1 }
    if (my $l = $g->lord_at($x, $y)) { $g->draw; $g->meet($l); return 1 }
    if (my $l = first { max(abs($_->{x} - $x), abs($_->{y} - $y)) < 2 && $_->{regard} <= -30 && $g->at_war($_) && ($_->{met} // -9) < $S->{day} - 2 && !lord_home($_) } $g->lords) { $g->draw; $g->meet($l, 1); return 1 }
    if ($S->{calm} > 0) { $S->{calm}--; return scalar @new }
    if (chance($B->{enc} * ($g->night ? 1.4 : 1) * (tamed_at($w, $x, $y) ? .3 : realm_at($w, $x, $y) ? .6 : 1))) { $S->{calm} = 3; $g->encounter($bk); return 1 }
    return scalar @new;
}
# Time passes: healing by the hour, and once a day everything that happens daily.
sub pass ($g, $hours, $heal = .025) {
    my ($S, $h) = ($g->{S}, $g->h);
    my $d = derive($h);
    $h->{hp} = min($d->{hp}, $h->{hp} + ceil($d->{hp} * $heal * $hours + $d->{regen} * .3 * $hours));
    $h->{fp} = min($d->{fp}, $h->{fp} + ceil($d->{fp} * $heal * 2 * $hours));
    if (my $p = $h->{pet}) { $p->{hp} = min(pet_max($h), $p->{hp} + ceil(pet_max($h) * $heal * $hours)) unless $p->{down}; }
    party_rest($h) if $hours >= 6;
    $g->log("Your $_ fades.", 'orange') for boon_tick($h, $hours);
    $S->{hour} += $hours;
    while ($S->{hour} >= 24) { $S->{hour} -= 24; $S->{day}++; $g->daily }
    $g->lords_move($hours);
}
sub daily ($g) {
    my ($S, $h) = ($g->{S}, $g->h);
    $h->{bless}-- if $h->{bless} > 0;
    if ($h->{ret}) {
        my (undef, $one, $many) = calling($h);
        if ((my $w = wages($h)) > 0) {
            if ($h->{gold} >= $w) { $h->{gold} -= $w; $g->log("You pay your $many $w gold.", 'grey') if $S->{day} % 5 == 0 }
            elsif (band_size($h) > 0) { $h->{gold} = 0; $h->{ret}{ $h->{ret}{n} > 0 ? 'n' : 'hurt' }--; $g->log("There is no pay. One $one leaves in the night.", 'red') }
        }
        if ($CLASS{ $h->{cls} }{join} eq 'drift' && chance(30 + 5 * mod(derive($h)->{pre})) && join_retinue($h)) { $g->log("A new $one has found you.", 'orange') }
    }
    $g->hold_daily if $h->{hold};
    $g->lords_daily;
    if ($S->{day} % 15 == 0 && (my $s = add_rift($S->{w}, $h->{lvl}))) { $s->{known} = 1; $g->log("The ground opens far away: $s->{n} (level $s->{lv}).", 'pink') }
    $g->store if $S->{day} % 3 == 0;
}
our %NEAR = ('+' => 15, D => 10, '?' => 5);    # farther ones are left off the short travel list
sub steps_to ($g, $s) { max(abs($s->{x} - $g->{S}{x}), abs($s->{y} - $g->{S}{y})) }
sub travel ($g, $all = 0) {
    my ($S, $w, $h) = ($g->{S}, $g->{S}{w}, $g->h);
    my @l = sort { $g->steps_to($a) <=> $g->steps_to($b) } grep { $_->{known} && !($_->{done} && $_->{t} ne 'H') && $g->steps_to($_) } @{ $w->{sites} };
    my @near = $all ? @l : grep { $g->steps_to($_) <= ($NEAR{ $_->{t} } // 999) } @l;
    my (@rows, @go);
    if (!$all && (my $a = $g->found_aim)) {
        push @rows, { c => 'yellow', t => sprintf('C %-26s %s', substr('Your land: ' . $g->found_short, 0, 26), $a->{hunt} ? 'search' : $a->{steps} ? sprintf('%3d steps', $a->{steps}) : 'here'), d => [[ucfirst((homeland($h))[3]), 'yellow'], @{ $a->{d} }] };
        push @go, sub { $g->found_go };
    }
    if (!$all) {
        my @t = sort { $a->[1]{steps} <=> $b->[1]{steps} } map { [$_, $g->task_aim($_)] } @{ $S->{quests} };
        for (@t) {
            my ($q, $a) = @$_;
            push @rows, { c => $g->task_done($q) ? 'lime' : 'white', t => sprintf('%s %-26s %s', $g->task_done($q) ? '*' : '!', substr($g->task_short($q), 0, 26), $a->{hunt} ? 'hunt here' : $a->{steps} ? sprintf('%3d steps', $a->{steps}) : 'here'), d => [[$q->{t}, 'yellow'], @{ $a->{d} }] };
            push @go, sub { $g->go_task($q) };
        }
    }
    for my $l ($all ? () : grep { $g->lord_seen($_) && !lord_home($_) } $g->lords) {
        push @rows, { c => $l->{col}, t => sprintf('L %-26s %3d steps', substr($l->{name}, 0, 26), max(abs($l->{x} - $S->{x}), abs($l->{y} - $S->{y}))), d => [$g->lord_card($l, 1), $g->_doing($l)] };
        push @go, sub { $g->chase($l) };
    }
    for my $s (@near) {
        push @rows, { c => $s->{col} || $SITE_LOOK{ $s->{t} }[1], t => sprintf('%s %-26s %3d steps', $SITE_LOOK{ $s->{t} }[0], substr($s->{n}, 0, 26), $g->steps_to($s)), d => [[$s->{n}, 'yellow'], $s->{t} eq 'L' ? $g->lord_card($S->{lords}[ $s->{lord} ]) : ucfirst site_word($s), ($s->{t} =~ /[DWK?]/ ? "Level $s->{lv}" : ()), ($s->{host} ? ('Strength ' . host_strength($s->{host}) . ', yours ' . army_strength($h, $h->{army}), host_lines($s->{host}), "They march on day $s->{till}.") : ()),
            'Land level ' . danger_at($w, $s->{x}, $s->{y}), ($s->{floors} ? "$s->{floors} floors" : ())] };
        push @go, sub { $g->journey_to($s->{x}, $s->{y}, $s->{n}) };
    }
    if (my $n = @l - @near) {
        push @rows, { c => 'grey', t => "  Everywhere else you know ($n)", d => ['Wayshrines, dungeons and curiosities farther off.'] };
        push @go, sub { $g->travel(1) };
    }
    return $g->log('You know of nowhere to go. Look around first.', 'grey') unless @rows;
    my ($i) = $g->ui->menu(title => "Travel to   Health $h->{hp}/" . derive($h)->{hp}, nonum => 1, help => 'Enter to set out; you stop if anything happens', items => \@rows);
    return unless defined $i;
    $g->draw if $all || $i == $#rows;
    $go[$i]->();
}
sub journey_to ($g, $tx, $ty, $name) {    # true on arrival
    my ($S, $w) = ($g->{S}, $g->{S}{w});
    my $goal = sub ($x, $y) { $x == $tx && $y == $ty };
    my $open = sub ($x, $y) { known_at($w, $x, $y) && tile($w, $x, $y) ne '~' && !($w->{at}{"$x,$y"} && !site_at($w, $x, $y)->{done}) };
    my $p = bfs_path($S->{x}, $S->{y}, $goal, $open, $W, $H) || bfs_path($S->{x}, $S->{y}, $goal, sub ($x, $y) { tile($w, $x, $y) ne '~' && !site_at($w, $x, $y) }, $W, $H);
    if (!$p) { $g->log("You cannot see a way to $name.", 'grey'); return 0 }
    local $g->{journey} = 1;
    for my $c (@$p) {
        my $stop = $g->step($c->[0] - $S->{x}, $c->[1] - $S->{y});
        return 0 if $S->{dun} || $S->{x} != $c->[0] || $S->{y} != $c->[1];
        return $c == $p->[-1] if $stop;
        if ($g->{pause}) { $g->draw; if ($g->ui->key(18) ne '') { $g->log('You stop.', 'grey'); return 0 } }
    }
    return 1;
}
# Where a task sends you next: { x, y, n => name, steps, d => lines, hunt => already in the region }
sub task_aim ($g, $q) {
    my ($S, $w) = ($g->{S}, $g->{S}{w});
    if ($q->{k} eq 'slay' && !$g->task_done($q)) {
        my ($b, $n) = ($q->{biome}, $BIOME{ $q->{biome} }{n});
        my $here = danger_at($w, @$S{qw(x y)});
        return { x => $S->{x}, y => $S->{y}, n => $n, steps => 0, hunt => 1, d => ["You are in $n.", "Land level $here", '', 'Track something down. It takes a few hours, and it may not be alone.'] } if biome_at($w, @$S{qw(x y)}) eq $b;
        my $r = nearest_regions($w, @$S{qw(x y)}, $g->h->{lvl})->{$b} or return { steps => 999, n => $n, d => ["You know no way to $n."] };
        return { %$r, n => $n, d => ["The nearest $n worth hunting in.", "Land level $r->{lv}", '', 'Once there, choose this again to hunt.'] };
    }
    my $pay = $g->task_done($q);
    my $s = $pay ? nearest_town($w, @$S{qw(x y)}) : $w->{sites}[ $q->{site} ];
    return { x => $s->{x}, y => $s->{y}, n => $s->{n}, steps => $g->steps_to($s), d => $pay ? [['Done!', 'lime'], "$s->{n} is the nearest notice board."] : [ucfirst(site_word($s)) . " $s->{n}", 'Land level ' . danger_at($w, $s->{x}, $s->{y})] };
}
sub go_task ($g, $q) {
    return $g->log('First find your way out of here.', 'grey') if $g->{S}{dun};
    my $a = $g->task_aim($q);
    return $g->hunt($q->{biome}) if $a->{hunt};
    return $g->log("You know no way to $a->{n}.", 'grey') unless defined $a->{x};
    return $g->log("You are at $a->{n}. Enter goes in.", 'grey') unless $a->{steps};
    my $there = $g->journey_to($a->{x}, $a->{y}, $a->{n});
    $g->log("This is $a->{n}. Press g and choose the task again to hunt.", 'tan') if $there && $g->task_aim($q)->{hunt};
}
sub hunt ($g, $b) {    # look for trouble instead of waiting for it
    my ($S, $h) = ($g->{S}, $g->h);
    my $lv = danger_at($S->{w}, @$S{qw(x y)});
    return if $lv >= $h->{lvl} + 3 && !$g->ui->confirm('Hunt', "This is level $lv country and you are level $h->{lvl}. Hunt here all the same?");
    $g->pass(3 + int rand 4);
    $g->log(pick('Tracks, and fresh ones.', 'Something has been eating here. Messily.', 'You follow the silence to its source.', 'You leave the path and go looking.'), 'grey');
    $S->{calm} = 3;
    $g->draw;
    $g->fight($g->foes($b), open => 1);
}
sub world_map ($g) {
    my ($S, $ui, $w) = ($g->{S}, $g->ui, $g->{S}{w});
    my @aim = grep { defined $_->{x} } map { $g->task_aim($_) } grep { !$g->task_done($_) } @{ $S->{quests} };
    my %cull = map { $_->{biome} => 1 } grep { $_->{k} eq 'slay' && !$g->task_done($_) } @{ $S->{quests} };
    while (1) {
        my ($R, $C) = $ui->size;
        my ($fx, $fy) = (ceil($W / $C), ceil($H / ($R - 4)));
        $ui->clear;
        my $x0 = int(($C - $W / $fx) / 2);
        for my $r (0 .. int(($H - 1) / $fy)) { for my $c (0 .. int(($W - 1) / $fx)) {
            my ($x, $y) = ($c * $fx, $r * $fy);
            next unless known_at($w, $x, $y);
            my $B = $BIOME{ biome_at($w, $x, $y) };
            my $own = $B->{c} ne '=' && tamed_at($w, $x, $y) ? $HEART{ (homeland($g->h))[1] }{land} : undef;
            if (!$own && $B->{c} ne '=' && (my $o = realm_at($w, $x, $y))) { my $l = $S->{lords}[ $o - 1 ]; $own = [substr($HEART{ $HOMELAND{ $l->{race} }{ $l->{cls} }[1] }{land}[0], 0, 1), $l->{col}] }
            $ui->put($r + 1, $x0 + $c, $own ? substr($own->[0], 0, 1) : substr($B->{g}, 0, 1), $own ? $own->[1] : $B->{col}, $own ? 1 : 0);
        } }
        for my $s (sort { ($a->{t} =~ /[TWKHCXL]/ ? 1 : 0) <=> ($b->{t} =~ /[TWKHCXL]/ ? 1 : 0) } grep { $_->{known} } @{ $w->{sites} }) {
            my ($r, $c) = (int($s->{y} / $fy) + 1, $x0 + int($s->{x} / $fx));
            $ui->put($r, $c, $SITE_LOOK{ $s->{t} }[0], $s->{done} ? 'grey' : $s->{t} eq 'H' && $g->h->{won} ? 'f4' : $s->{col} || $SITE_LOOK{ $s->{t} }[1], 1);
            $ui->put($r, $c + 2, substr($s->{n}, 0, max(0, $C - $c - 3)), $s->{col} || 'yellow') if $s->{t} =~ /[THCL]/ && $c + 3 < $C;
        }
        for my $l (grep { $g->lord_seen($_) && !lord_home($_) } $g->lords) { $ui->put(int($l->{y} / $fy) + 1, $x0 + int($l->{x} / $fx), 'L', $l->{col}, 3) }
        for my $a (@aim) { $ui->put(int($a->{y} / $fy) + 1, $x0 + int($a->{x} / $fx), '!', 'white', 3) }
        $ui->put(int($S->{y} / $fy) + 1, $x0 + int($S->{x} / $fx), '@', 'white', 3);
        my ($ky, $kx) = ($R - 3, 1);
        for my $b (@BIOMES) {    # the name of every region
            my $t = substr($BIOME{$b}{g}, 0, 1) . ' ' . $BIOME{$b}{n} . ($cull{$b} ? '!' : '');
            if ($kx + length $t >= $C) { $ky++; $kx = 1 }
            $ui->put($ky, $kx, $t, $BIOME{$b}{col}, $cull{$b} ? 1 : 0);
            $kx += length($t) + 2;
        }
        $ui->put(0, 1, 'The known world', 'yellow', 1);
        $ui->put(0, 20, substr("O town > dungeon & lair + shrine ? odd X host L lord M hold", 0, $C - 21), 'grey');
        $ui->put($R - 1, 1, "Seed $w->{seed}. Any key to go back.", 'grey');
        $ui->flush;
        last if $ui->key ne 'RESIZE';
    }
}
sub camp ($g) {
    my ($S, $h) = ($g->{S}, $g->h);
    my $kit = $h->{con}{camp} || 0;
    return unless $g->ui->confirm('Rest', $kit ? "Make camp for 8 hours? You have " . plural($kit, 'camp kit') . '. A proper camp heals well and is hard to surprise.' : 'You have no camp kit. Sleep rough for 8 hours? You will heal a little, badly, and something may find you.');
    add_con($h, 'camp', -1) if $kit;
    my $guard = pet_up($h) && $PET{ $h->{pet}{k} }{watch} ? .4 : 1;
    if (chance(($kit ? 12 : 32) * $guard)) { $g->pass(4, $kit ? .08 : .04); $g->log('You wake to breathing that is not yours.', 'red'); return $g->fight($g->foes(biome_at($S->{w}, @$S{qw(x y)}))) }
    $g->pass(8, $kit ? .1 : .045);
    $g->log($kit ? pick('Stew, stars, sleep.', 'The fire talks all night and says nothing alarming.', 'You dream of a warm room, and wake determined.') : 'You sleep badly under a wet hedge.', 'lime');
}

# ================================================================ encounters
# How strong the wild is here: what the panel and the map say, however strong you are. On a journey (g)
# you keep to the safer paths, so harder ground sends nothing much above your own level.
sub land_level ($g) {
    my $l = danger_at($g->{S}{w}, @{ $g->{S} }{qw(x y)});
    my $me = $g->h->{lvl};
    return $g->{journey} ? min($l, $me + 1) : $l;
}
sub foes ($g, $biome) {
    my ($S, $h) = ($g->{S}, $g->h);
    my $l = $g->land_level;
    $biome = pick('meadow', 'hills', 'forest') if $biome eq 'road';
    $l = max(1, $l + int(rand 3) - 1) if $l > 1 && !$g->{journey};
    return Wyrdhearth::Battle::random_foes($biome, $l, Wyrdhearth::Battle::group_size($h, $l));
}
sub encounter ($g, $biome) {
    my ($h, $S) = ($g->h, $g->{S});
    my $r = weighted({ fight => 58, event => 26, find => 9, merchant => 7 });
    $g->draw;
    if ($r eq 'event') {
        my @e = grep { ($_->{b} eq '' || $_->{b} eq $biome) } @EVENTS;
        my @mine = grep { $_->{b} } @e;
        my @new = grep { !$S->{ev}{ $_->{t} } } @mine && chance(55) ? @mine : @e;
        my $e = pick(@new ? @new : @e);
        $S->{ev} = {} unless @new;
        $S->{ev}{ $e->{t} } = 1;
        return $g->event($e);
    }
    if ($r eq 'merchant') {
        my $m = pick('A pedlar with a pack taller than himself', 'A woman leading a very laden goat', 'A goblin with a tray round his neck', 'A masked trader who speaks only in prices');
        $g->ui->say('On the road', "$m offers to trade.");
        my $stock = shop_stock($h, $h->{lvl} + 1);
        my $beast = buys_pets($h) ? roll_pet('shop') : '';
        while ($beast) {
            my ($i) = $g->ui->menu(title => 'Wandering trader', items => [{ t => 'See the goods' }, { t => "Look at the $PET{$beast}{n}" }, { t => 'Move on' }]);
            return if !defined $i || $i == 2;
            if ($i == 1) { $beast = '' if $g->animals([$beast], 1.1); next }
            last;
        }
        return $g->market({ n => 'Wandering trader', lv => max($h->{lvl}, 1) }, $stock, 1.15);
    }
    if ($r eq 'find') {
        my $gold = int((6 + 4 * danger_at($S->{w}, @$S{qw(x y)})) * (.6 + rand) * (1 + derive($h)->{gold} / 100));
        if (chance(45)) { my $c = weighted({ heal1 => 4, camp => 3, focus => 2, salve => 1, bomb => 2, (has_party($h) ? (band => 2) : ()) }); add_con($h, $c); return $g->log(pick('In an abandoned pack: ', 'Under a milestone: ', 'Hanging from a branch: ') . "$CONSUM{$c}[0].", 'lime') }
        $h->{gold} += $gold;
        return $g->log(pick('A dead courier has no more use for ', 'A magpie\'s nest holds ', 'Beneath a loose stone: ') . "$gold gold.", 'yellow');
    }
    $g->fight($g->foes($biome), open => 1);
}
sub event ($g, $e) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my ($i) = $ui->menu(title => pick('By the wayside', 'A strange meeting', 'Something in the road'), text => $e->{t}, must => 1, items => [map {
        my ($l, $a, $dc) = @$_;
        my $m = $a ? mod(derive($h)->{$a}) + int($h->{lvl} / 4) + ($h->{race} eq 'halfling' ? 2 : 0) : 0;
        { t => $a ? sprintf('%s  [%s, %d%%]', $l, $ATTR_NAME{$a}, clamp((10 - $dc + $m) * 5, 5, 95)) : $l } } @{ $e->{c} }]);
    my ($l, $a, $dc, $win, $lose) = @{ $e->{c}[$i] };
    my ($ok, $roll, $m, $need) = $a ? check($h, $a, $dc) : (1);
    my $o = $ok ? $win : $lose || $win;
    my ($text, %x) = @$o;
    my @l = ([$text, 'white'], '');
    push @l, [sprintf('%s: rolled %d %+d against %d. %s', $ATTR_NAME{$a}, $roll, $m, $need, $ok ? 'Success.' : 'Failure.'), $ok ? 'lime' : 'red'] if $a;
    my $lv = max($g->land_level, int($h->{lvl} * .7));
    if ($x{gold}) { my $n = int($x{gold} * (1 + $lv * .6)); $n = -min($h->{gold}, -$n) if $n < 0; $h->{gold} += $n; push @l, [($n < 0 ? 'You lose ' : 'You gain ') . abs($n) . ' gold.', 'yellow'] if $n }
    my $d = derive($h);
    if ($x{hp}) { my $n = int($d->{hp} * $x{hp}); $h->{hp} = clamp($h->{hp} + $n, 1, $d->{hp}); push @l, $n > 0 ? ['You feel restored.', 'lime'] : ['You are hurt.', 'red'] }
    $h->{fp} = clamp($h->{fp} + int($d->{fp} * $x{fp}), 0, $d->{fp}) if $x{fp};
    if ($x{con}) { add_con($h, $x{con}); push @l, ["You receive: $CONSUM{$x{con}}[0].", 'lime'] }
    if ($x{attr}) { my $k = "attr_$x{attr}"; if (($S->{ms}{$k} || 0) < 2) { $S->{ms}{$k}++; raise_attr($h, $x{attr}); push @l, ["$ATTR_NAME{$x{attr}} +1, for good.", 'orange'] } else { $x{bless} = 1 } }
    if ($x{bless}) { $h->{bless} = max($h->{bless}, 0) + 3; push @l, ['You are blessed for a while (+8% power, +3% dodge).', 'ice'] }
    if ($x{reveal}) { my $s = $g->reveal_site; push @l, [$s ? 'You learn of ' . site_word($s) . " $s->{n}." : 'You already know everything they know.', 'pink'] }
    if ($x{follower}) { if (join_retinue($h)) { push @l, ['A new follower joins you.', 'orange'] } else { my $n = 12 * $lv; $h->{gold} += $n; push @l, ["He presses his old pay on you: $n gold.", 'yellow'] } }
    $ui->say('What happened', \@l);
    $g->log($l[0][0], 'tan');
    $g->pass($x{hours}, 0) if $x{hours};
    $g->loot(make_item($lv, max($x{item}, roll_rarity($lv)), hero => $h)) if $x{item};
    if ($x{xp}) { $g->xp(int(xp_need($h->{lvl}) * $x{xp} * ($x{xp} > 0 ? .8 : 1))) }
    $g->fight(Wyrdhearth::Battle::random_foes(do { my $b = biome_at($S->{w}, @$S{qw(x y)}); $b eq 'road' ? 'meadow' : $b }, $g->land_level, $x{fight})) if $x{fight};
}
sub reveal_site ($g) {    # the nearest unknown place becomes known
    my ($S) = $g->{S};
    my ($s) = sort { max(abs($a->{x} - $S->{x}), abs($a->{y} - $S->{y})) <=> max(abs($b->{x} - $S->{x}), abs($b->{y} - $S->{y})) } grep { !$_->{known} && !$_->{done} && $_->{t} ne 'K' } @{ $S->{w}{sites} };
    return undef unless $s;
    reveal_around($S->{w}, $s->{x}, $s->{y}, 2);
    return $s;
}

# ================================================================ rewards and growth
sub xp ($g, $n) {
    my $h = $g->h;
    my $was = $h->{lvl};
    my $up = gain_xp($h, $n) or return;
    $g->level_up($_) for $was + 1 .. $was + $up;
}
sub level_up ($g, $l) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $c = $CLASS{ $h->{cls} };
    my ($i) = $ui->menu(title => "Level $l!", must => 1, text => 'You are stronger than you were. Choose an attribute to raise.', cur => (first { $ATTR[$_] eq $c->{key} } 0 .. 5),
        items => [map { my $k = $_; { t => sprintf('%-10s %2d -> %2d', $ATTR_NAME{$k}, $h->{attr}{$k}, $h->{attr}{$k} + 1), c => $k eq $c->{key} ? 'yellow' : 'white',
            d => [{ mig => 'Damage for warriors and paladins.', agi => 'Damage for rangers and rogues. Dodge, criticals and flight for all.', vig => 'More health at every level.', wit => 'Power for mages and necromancers. Focus.', spi => 'Power for clerics and shamans. Focus.', pre => 'More followers, better prices, silver tongue.' }->{$k}, '', 'Every second point adds +1 to its bonus.'] } } @ATTR]);
    raise_attr($h, $ATTR[$i]);
    my $d = derive($h);
    @$h{qw(hp fp)} = @$d{qw(hp fp)};
    pet_rest($h);
    $g->log("You reach level $l.", 'yellow');
    for my $a (grep { $_->[0] == $l } @{ $c->{ab} }) { $ui->say(casts($h) ? 'A new spell' : 'A new skill', [[$a->[1], 'yellow'], $a->[5], "Costs $a->[2] focus."]); $g->log("You learn $a->[1].", 'ice') }
    if ($l == 3 && $h->{cls} eq 'rogue') {
        $ui->say('Two blades', ['You have been practising with the other hand. Nobody saw. That was rather the point.', '', ['You can now wield a dagger, dirk or shortsword in your off hand.', 'yellow'], 'It strikes after every attack and every skill aimed at one foe. Open your pack (i) and choose a blade.']);
        $g->log('You can now fight with two blades.', 'yellow');
    }
    if (grep { $l == $_ } @GUILD_AT[1 .. $#GUILD_AT]) { $ui->say('A letter from your guild', ["$GUILD{ $h->{cls} }[0] has been watching. There is a trial open to you, for the rank of " . $GUILD{ $h->{cls} }[1][ guild_rank($h) + 1 ] . '.', '', ['The guild has a hall in every town.', 'yellow']]) if guild_due($h) }
    $g->milestone($_) for grep { $l >= $_ && !$S->{ms}{$_} } $PET_LEVEL, $GARB_LEVEL, $CALLING_LEVEL, $RELIC_LEVEL, $HOLD_LEVEL;
    $ui->say('The summit', 'You have reached level 20. There is nobody left to learn from, and one thing left to do.') if $l == $MAX_LEVEL;
    $g->store;
}
sub milestone ($g, $m) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    $S->{ms}{$m} = 1;
    if ($m == $PET_LEVEL) {
        if (buys_pets($h)) { $g->log('You are earning enough to feed two. Towns and traders sell animals.', 'tan') unless $h->{pet}; return }
        $ui->say('A new skill', $h->{cls} eq 'ranger' ? [['Tame Animal', 'yellow'], 'You have learned to sit still long enough for something wild to forgive you for being a person.', '', 'Press e in the wild, whenever you have no companion. And as it happens, something has been following you since this morning...']
            : [['Find Familiar', 'yellow'], 'A circle, a candle, and an open invitation. Something small and clever always answers.', '', 'Press e in the wild, whenever you have no companion. The candle is already lit, though you did not light it...']);
        $g->offer_pet(roll_pet($h->{cls})) unless $h->{pet};
    } elsif ($m == $GARB_LEVEL) {
        my $it = make_garb($h);
        $ui->say('A gift without a giver', [{ map { $_ => 1 } qw(warrior paladin) }->{ $h->{cls} } ? 'You wake to find armour standing at the foot of your bed, as if someone were in it. Nobody is.' : 'You wake to find a garment folded on your chest. It is warm, and exactly your size.', '',
            [$it->{n}, 'purple'], item_lines($it)]);
        $g->loot($it, 1);
    } elsif ($m == $CALLING_LEVEL) {
        my ($t, $one, $many, $how) = calling($h);
        $h->{ret} = { n => 3, xp => 0 };
        $h->{ret}{n} = min(4, calling_cap($h));
        my $st = $STYLE{ $CLASS{ $h->{cls} }{style} };
        $ui->say('The Calling', [$how, '', ["You are now $t.", 'orange'], plural($h->{ret}{n}, $one, $many) . ' will follow you into battle. ' . $st->{d}, '',
            { hire => 'More can be hired in towns. They expect daily pay.', drift => 'More will find you as word spreads. They ask no pay.', raise => 'More may rise from those you defeat. They ask no pay, or anything else.' }->{ $CLASS{ $h->{cls} }{join} },
            'They grow more skilled with every battle. Press f to give orders.']);
        $g->log("You are now $t.", 'orange');
        $g->found_check;
    } elsif ($m == $RELIC_LEVEL) {
        my $it = make_relic($h);
        $ui->say('Your relic finds you', ['It is standing upright in the path ahead, as though it had been waiting and was too polite to mention it.', '', [$it->{n}, 'orange'], item_lines($it)]);
        $g->loot($it, 1);
    } elsif ($m == $HOLD_LEVEL) {
        my $k = $HOLD{ $CLASS{ $h->{cls} }{hold} };
        $ui->say('A place of your own', ['A clerk catches up with you, out of breath. The realm would like you to stop sleeping in its hedges. The deed already has the name of your land on it, in your own handwriting.', '',
            ['Go to ' . (homeland($h))[3] . ' (g) and raise a manor, mage tower, castle, lodge, temple or barrow there.', 'yellow'], "Those of your craft favour the $k->{n}, and get it for less.", '',
            'A hold earns gold every day and has a bed and a stash for gear and gold. Followers can guard it or go on expeditions. You can add walls, a great hall, a smithy, a garden, a counting house and a library, three levels each. And a lord of the land can raise an army.']);
        $g->log('You may now raise a hold in ' . (homeland($h))[3] . '.', 'yellow');
    }
}
sub loot ($g, $it, $quiet = 0) {
    my $h = $g->h;
    my $better = is_upgrade($h, $it);
    if (@{ $h->{pack} } >= 40) {
        my $i = (sort { item_value($h->{pack}[$a]) <=> item_value($h->{pack}[$b]) } 0 .. $#{ $h->{pack} })[0];
        my $x = splice @{ $h->{pack} }, $i, 1;
        $g->log('Your pack is full. You leave behind ' . item_name($x) . '.', 'grey');
    }
    push @{ $h->{pack} }, $it;
    $g->log('Found: ' . item_name($it) . ($better ? ' (better than yours)' : ''), $RARITY[ $it->{r} ][1]);
    return if $quiet && !$better;
    if ($better) {
        my ($i) = $g->ui->menu(title => 'You found something better', text => '', items => [
            { t => $it->{slot} eq 'weapon' ? 'Wield it now' : 'Wear it now', d => [$g->item_page($it)] }, { t => 'Put it in the pack' }]);
        equip($h, $#{ $h->{pack} }) if defined $i && $i == 0;
    }
}
# Runs a battle and hands out rewards. Dies with { dead => cause } if the hero falls.
sub fight ($g, $foes, %o) {
    my ($h, $S) = ($g->h, $g->{S});
    $g->{fighting} = 1;
    if ($h->{hard}) { $S->{infight} = 1; $g->store }    # leaving mid-fight is remembered
    my $bt = Wyrdhearth::Fight::run($g, $foes, %o);
    $g->{fighting} = 0;
    delete $S->{infight};
    return $g->_spoils($bt, $foes);
}
sub _spoils ($g, $bt, $foes) {    # settle a finished fight
    my ($h, $S) = ($g->h, $g->{S});
    my $r = $bt->finish;
    my $end = $bt->over;
    my (undef, $one, $many) = calling($h);
    $g->log(plural($r->{lost}, $one, $many) . ' fell.', 'red') if $r->{lost};
    $g->log(plural($r->{hurt}, $one, $many) . ' wounded.', 'orange') if $r->{hurt};
    $g->log("$r->{upby}: " . plural($r->{up}, $one, $many) . ' back up already.', 'lime') if $r->{up};
    if ($r->{petlost}) { $g->log("$r->{petlost} is dead.", 'red'); $g->ui->say('Goodbye', "$r->{petlost} does not get up. You carry the small weight of it to somewhere quiet, and take longer over the stones than you need to.") if $end ne 'dead' }
    $g->log("$r->{petdown} is down, and needs a bandage, a draught or a night of rest.", 'red') if $r->{petdown};
    die { dead => 'slain by ' . ($bt->{killer} || 'misfortune') } if $end eq 'dead';
    if ($end eq 'fled') { $g->log('You escape.', 'grey'); return 'fled' }
    my $n = @$foes;
    my $bk = $S->{dun} ? '' : biome_at($S->{w}, @$S{qw(x y)});
    my @cull = grep { $_->{k} eq 'slay' && $bk eq $_->{biome} && $_->{got} < $_->{need} } @{ $S->{quests} };
    $_->{got} = min($_->{need}, $_->{got} + $n) for @cull;
    my $f = $g->found_on;
    if ($f && $FOUND[ $f->{step} ][1] eq 'settle' && $bk eq $f->{biome} && $h->{lvl} >= $FOUND[ $f->{step} ][0]) { $f->{got} = min($f->{need}, $f->{got} + $n) } else { $f = undef }
    my $got = Wyrdhearth::Battle::haul($h, $foes);
    $g->log("Victory: +$r->{xp} experience, +$r->{gold} gold." . ($r->{raised} ? ' ' . plural($r->{raised}, $one, $many) . ' rise to serve.' : ''), 'lime');
    my @l = (["+$r->{xp} experience", 'white'], ["+$r->{gold} gold", 'yellow']);
    push @l, [plural($r->{raised}, $one, $many) . ' rise to serve', 'orange'] if $r->{raised};
    push @l, [plural($r->{lost}, $one, $many) . ' fell', 'red'] if $r->{lost};
    push @l, [plural($r->{hurt}, $one, $many) . ' wounded', 'orange'] if $r->{hurt};
    for (@{ $got->{shiny} }) { $h->{gold} += $_->[1]; push @l, [ucfirst "$_->[0], worth $_->[1] gold", 'yellow']; $g->log("Found: $_->[0], worth $_->[1] gold.", 'yellow') }
    for (@{ $got->{brews} }) { add_con($h, $_); push @l, [$CONSUM{$_}[0], 'lime']; $g->log("Found: $CONSUM{$_}[0].", 'lime') }
    push @l, [item_name($_) . (is_upgrade($h, $_) ? ' (better than yours)' : ''), $RARITY[ $_->{r} ][1]] for @{ $got->{items} };
    if ($bt->{pet} && pet_up($h)) { my $was = $S->{log}[-1]; $g->_fetch; push @l, $S->{log}[-1] if $S->{log}[-1] != $was }
    push @l, [($g->task_done($_) ? 'Task done: ' : 'Task: ') . $g->task_short($_), $g->task_done($_) ? 'lime' : 'tan'] for @cull;
    push @l, ['Your land: driven out ' . "$f->{got} of $f->{need}", 'yellow'] if $f;
    $g->ui->say('Victory!', \@l, w => 52) if $bt->{tell};
    $g->loot($_) for @{ $got->{items} };
    $g->xp($r->{xp});
    $g->grow($_) for qw(ret pet);
    if ($f && $f->{got} >= $f->{need}) {
        $g->ui->say('Quieter', 'You stop at the edge of ' . (homeland($h))[3] . ' and listen. Birds. Somebody sawing. Nothing at all is screaming. It is a beginning.');
        $g->_found_next(.2);
    }
    return 'won';
}
sub _record ($g, $fate, %more) {
    my ($h, $S) = ($g->h, $g->{S});
    $g->{save}->record({ (map { $_ => $h->{$_} } qw(name race cls lvl kills hard won)), title => $h->{ret} ? (calling($h))[0] : '', fate => $fate, day => $S->{day}, score => score($h, $S->{day}), %more });
}
sub _death ($g, $cause) {    # returns true if the chronicle is over
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    $g->{fighting} = 0;
    $ui->clear;
    if ($h->{hard}) {
        $S->{dead} = 1;
        $g->{save}->remove($S);
        $g->_record(ucfirst "$cause.");
        my ($R, $C) = $ui->size;
        my @c = map { my $t = substr $_, 0, 27; my $l = int((27 - length $t) / 2); ' ' x $l . $t . ' ' x (27 - $l - length $t) } 'HERE LIES', '', $h->{name}, "$RACE{$h->{race}}{n} $CLASS{$h->{cls}}{n}", "of level $h->{lvl}", '', map { $_ // '' } ($ui->wrap(ucfirst $cause, 25))[0 .. 1];
        my @a = ('        _______________', '     .-\'               \'-.', '   .\'                     \'.', (map { "  | $_|" } @c), '  |                            |', '..|..,,..."\'..,,..."\'...,,.....|..');
        my ($y, $x) = (max(0, int(($R - @a - 4) / 2)), int(($C - 36) / 2));
        $ui->put($y + $_, $x, $a[$_], 'grey') for 0 .. $#a;
        $ui->put($y + @a + 1, $x + 2, "Day $S->{day}. $h->{kills} foes slain. Score " . score($h, $S->{day}) . '.', 'tan');
        $ui->put($y + @a + 2, $x + 2, 'The chronicle is ended. Press Enter.', 'red');
        $ui->flush;
        my $k = ''; $k = $ui->key until $k =~ /^(?:ENTER|ESC| )$/;
        return 1;
    }
    my $lost = int($h->{gold} * .25);
    $h->{gold} -= $lost;
    $h->{deaths}++;
    $h->{xp} = max(0, $h->{xp} - int(xp_need($h->{lvl}) * .15)) if $h->{lvl} < $MAX_LEVEL;
    $S->{dun} = undef;
    my $t = $S->{w}{sites}[ $S->{home} ];
    @$S{qw(x y)} = @$t{qw(x y)};
    my $d = derive($h);
    $h->{hp} = max(1, int($d->{hp} * .6)); $h->{fp} = int($d->{fp} * .6);
    $S->{calm} = 5;
    $ui->say('Darkness, then a ceiling', ["You were $cause.", '', "A carter found you and brought you to $t->{n}. You are missing two days, $lost gold, and an argument about whether you snore."]);
    $g->log("You wake in $t->{n}, sore and $lost gold poorer.", 'red');
    $g->pass(48, 0);
    $g->store;
    return 0;
}
sub victory ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    $h->{won} = 1;
    my (undef, undef, $many) = calling($h);
    $g->ui->say('The First Hearth', ['The Unlit King comes apart like burned paper. Beneath the ash of him there is a hearth, cold, and very small. You had expected it to be larger.', '',
        'You set the six Embers in it, one by one. Nothing happens. Then you remember, and breathe.', '', ['It catches.', 'orange'], '',
        "Behind you your $many have gone very quiet. Far off, in " . $S->{w}{sites}[ $S->{home} ]{n} . ', somebody opens a shutter to see what that light is.', '',
        ($h->{hold} ? "And in the hills above $h->{hold}{name}, with nobody near it, a flame stands up on the roof. You will have to be going. There is a fire to see to." : 'It occurs to you that you have nowhere in particular to be. It is a wonderful feeling.'), '',
        ["$h->{name} rekindled the First Hearth on day $S->{day}, at level $h->{lvl}. Score " . score($h, $S->{day}) . '.', 'yellow'], 'Your name is written among the Keepers of the Flame. You may keep wandering' . ($h->{hold} ? ', and the First Fire is waiting at home.' : '. Raise a hold, and the First Fire will find it.')], w => 66);
    $g->_record("Rekindled the First Hearth on day $S->{day}.", keeper => 1, deaths => $h->{deaths}, ($h->{hold} ? (hold => hold_name($h->{hold})) : ()), ($h->{pet} ? (pet => "$h->{pet}{n} the $PET{ $h->{pet}{k} }{n}") : ()));
    $g->log('The First Hearth burns again.', 'orange');
}

# ================================================================ hero screens
sub sheet ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my $d = derive($h);
    my @l = (["$h->{name}, $RACE{$h->{race}}{n} $CLASS{$h->{cls}}{n} of level $h->{lvl}", 'yellow']);
    push @l, [(calling($h))[0], 'orange'] if $h->{ret};
    push @l, [guild_title($h) . " of $GUILD{ $h->{cls} }[0]" . (guild_rank($h) ? sprintf(' (+%d%% power, +%d health)', 2 * guild_rank($h), 5 * guild_rank($h)) : ''), 'tan'];
    push @l, '';
    for my $p ([0, 1], [2, 3], [4, 5]) { push @l, join '   ', map { my $k = $ATTR[$_]; sprintf '%-9s %2d (%+d)%s', $ATTR_NAME{$k}, $d->{$k}, mod($d->{$k}), $d->{$k} != $h->{attr}{$k} ? sprintf(' %+d gear', $d->{$k} - $h->{attr}{$k}) : '        ' } @$p }
    push @l, '', sprintf('Health %d   Focus %d   Power %d   Armour %d', @$d{qw(hp fp power arm)}), sprintf('Critical %d%%   Dodge %d%%   Spell ward %d%%   Life steal %d%%', @$d{qw(crit dodge ward leech)}),
        sprintf('Thorns %d   Regen %d   Gold +%d%%   Exp +%d%%   Strikes: %s', @$d{qw(thorn regen gold xp el)}), ($d->{twin} ? sprintf('Off hand strikes for %d (%s)', @$d{qw(twin twel)}) : ()), '', [$RACE{ $h->{race} }{perk}, 'ice'], '';
    push @l, map { [sprintf('%d. %-18s %2d focus  %s', $_->[0], @$_[1, 2, 5]), 'white'] } abilities($h);
    push @l, '', ['Embers: ' . (join(', ', map { $WARDEN{$_}{boon}[1] } sort keys %{ $h->{embers} }) || 'none yet'), 'red'], "Foes slain $h->{kills}. " . ($h->{hard} ? 'Hardcore.' : "Fallen $h->{deaths} times.");
    $g->ui->say('Character', \@l, w => 74);
}
sub inventory ($g, $sel = 0) {
    my ($h, $ui) = ($g->h, $g->ui);
    my $cur = 0;
    while (1) {
        my @rows;
        for my $s (@SLOTS) {
            my $it = $h->{gear}{$s};
            push @rows, { t => sprintf('%-8s %s', $SLOT_NAME{$s}, $it ? item_name($it) : '-'), c => $it ? $RARITY[ $it->{r} ][1] : 'grey', d => $it ? [[item_name($it), $RARITY[ $it->{r} ][1]], item_lines($it), '', ['Worn. Enter takes it off.', 'grey']] : [['Nothing worn here.', 'grey']] };
        }
        for my $it (@{ $h->{pack} }) {
            my $ok = can_use($h, $it);
            push @rows, { t => sprintf(' %s %s', item_mark($h, $it), item_name($it)), c => $ok ? $RARITY[ $it->{r} ][1] : 'grey', d => sub { [$g->item_page($it, 'Worth ' . sell_price($h, $it) . ' gold')] } };
        }
        $ui->clear;
        my ($i, $k) = $ui->menu(title => "Pack (" . @{ $h->{pack} } . "/40)   Gold $h->{gold}", items => \@rows, cur => $cur, keys => 'dE', nonum => 1, help => 'Enter wear/remove, E wear best, d drop. ^ better, = even, x unusable');
        return unless defined $i;
        $cur = $i;
        if ($k eq 'E') { $g->wear_best; next }
        my $n = $i - @SLOTS;
        if ($k eq 'd') { if ($n >= 0 && $ui->confirm('Drop', 'Leave ' . item_name($h->{pack}[$n]) . ' behind?')) { splice @{ $h->{pack} }, $n, 1 } }
        elsif ($n >= 0) {
            my $it = $h->{pack}[$n];
            my $slot;
            if ($h->{gear}{weapon} && off_hand($h, $it)) {
                my ($w) = $ui->menu(title => 'Which hand?', cur => best_slot($h, $it) eq 'off' ? 1 : 0, items => [map { { t => sprintf('%-9s now %s', $_->[1], $h->{gear}{ $_->[0] } ? item_name($h->{gear}{ $_->[0] }) : 'empty') } } ['weapon', 'Main hand'], ['off', 'Off hand']]);
                next unless defined $w;
                $slot = $w ? 'off' : 'weapon';
            }
            equip($h, $n, $slot) or $ui->say('No', 'Your craft does not use that.');
        }
        else { unequip($h, $SLOTS[$i]) }
    }
}
# An item beside the one it would replace: what it is, where it goes, both sets of numbers, and the verdict.
sub item_page ($g, $it, @more) {
    my $h = $g->h;
    my $slot = best_slot($h, $it);
    my $old = $h->{gear}{$slot};
    my ($type, $where, @rest) = item_lines($it);
    my ($say, @diff) = $g->compare($it, $slot);
    $where =~ s/ \(rogues.*// unless $h->{cls} eq 'rogue' && $h->{lvl} < 3;    # only where it is news
    $where = 'Wielded in the off hand' if $slot eq 'off' && $it->{slot} eq 'weapon';
    my $num = sub ($i, $k) {
        return 0 unless $i;
        my $p = 1 + .06 * ($i->{plus} || 0);
        return $k eq 'dmg' ? int(($i->{dmg} || 0) * $p + .5) : $k eq 'armour' ? int(($i->{arm} || 0) * $p + .5) : $i->{b}{$k} || 0;
    };
    my @t = ([sprintf('%-14s%8s%8s', '', 'worn', 'this'), 'grey']);
    for my $k (qw(dmg armour), sort keys %{ { %{ $it->{b} }, ($old ? %{ $old->{b} } : ()) } }) {
        my ($o, $n) = ($num->($old, $k), $num->($it, $k));
        next unless $o || $n;
        my $name = { dmg => 'Damage', armour => 'Armour', arm => 'Extra armour', regen => 'Health a turn' }->{$k} || ucfirst $AFFIX{$k}[0];
        push @t, [sprintf('%-14.14s%8s%8s', $name, map { $_ || '-' } $o, $n), $n > $o ? 'lime' : $n < $o ? 'red' : 'white'];
    }
    if ($it->{dmg} || ($old && $old->{dmg})) { my @e = map { !$_ || !$_->{dmg} ? '-' : ($_->{el} || 'phys') eq 'phys' ? 'plain' : $_->{el} } $old, $it; push @t, [sprintf('%-14s%8s%8s', 'Element', @e), 'white'] if grep { !/^(?:plain|-)$/ } @e }
    return ([item_name($it), $RARITY[ $it->{r} ][1]], $type, [$where, 'yellow'], $say,
        [$old ? 'Worn: ' . item_name($old) : 'Nothing worn there now', 'tan'], @t, @diff, (map { [$_, 'grey'] } grep { /^(?:Strong|")/ } @rest), @more);
}
sub compare ($g, $it, $slot = best_slot($g->h, $it)) {    # what changes if this is worn
    my $h = $g->h;
    return ['Your craft cannot use this.', 'red'] unless can_use($h, $it);
    my %t = (%$h, gear => { %{ $h->{gear} }, $slot => $it });
    my ($a, $b) = (derive($h), derive(\%t));
    my @n = ([power => 'power'], [twin => 'off-hand damage'], [arm => 'armour'], [hp => 'health'], [fp => 'focus'], [crit => '% critical'], [dodge => '% dodge'], [leech => '% life steal'], [regen => 'regen'], [ward => '% ward'], [thorn => 'thorns'], [gold => '% gold'], [xp => '% experience']);
    my (@up, @down);
    for (@n) { my $v = int($b->{ $_->[0] }) - int($a->{ $_->[0] }) or next; push @{ $v > 0 ? \@up : \@down }, sprintf('%+d%s', $v, $_->[1] =~ /^%/ ? $_->[1] : " $_->[1]") }
    my @o = ((@down ? [join(', ', @down), 'red'] : ()), (@up ? [join(', ', @up), 'lime'] : ()));
    my $p = item_gain($h, $it);
    my $say = is_upgrade($h, $it) ? ['Better', 'lime'] : $p > -1.5 ? ['About even', 'yellow'] : ['Worse', 'red'];
    return ([sprintf('%s for you: %+.1f%%', $say->[0], $p), $say->[1]], @o ? (['In all, for you:', 'grey'], @o) : ['No real change for you.', 'grey']);
}
sub wear_best ($g) {
    my $h = $g->h;
    for (1 .. 30) { my ($i) = sort { item_score($h, $h->{pack}[$b]) <=> item_score($h, $h->{pack}[$a]) } grep { is_upgrade($h, $h->{pack}[$_]) } 0 .. $#{ $h->{pack} }; defined $i ? equip($h, $i) : last }
}
sub use_item ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my @k = grep { ($h->{con}{$_} || 0) > 0 && $CONSUM{$_}[1] !~ /bomb|cure/ } sort keys %CONSUM;
    return $g->log('You have nothing to use.', 'grey') unless @k;
    my ($i) = $g->ui->menu(title => 'Use', items => [map { { t => sprintf('%-18s x%d', $CONSUM{$_}[0], $h->{con}{$_}), d => [[$CONSUM{$_}[0], 'yellow'], $CONSUM{$_}[5]] } } @k]);
    return unless defined $i;
    my ($n, $what, $p) = @{ $CONSUM{ $k[$i] } };
    my $d = derive($h);
    if ($what eq 'camp') { return $S->{dun} ? $g->log('Not down here.', 'grey') : $g->camp }
    if ($what eq 'recall') {
        my $k = $h->{hold};
        my $to = $S->{w}{sites}[ $S->{home} ];
        if ($k && $g->ui->confirm('Hearthstone', "Return to $k->{name}? (No takes you to $to->{n}.)")) { $to = $k }
        add_con($h, 'recall', -1);
        $S->{dun} = undef;
        @$S{qw(x y)} = @$to{qw(x y)};
        $S->{calm} = 3;
        return $g->log('The shard flares. You smell home, and then you are there.', 'ice');
    }
    if ($what =~ /heal|mend/) {
        my $kit = $what eq 'mend';
        my $who = $g->_whom($n, self => !$kit, party => 1, ask => !$kit) or return;
        add_con($h, $k[$i], -1);
        $g->_mend($who, $n, $p, $kit ? 2 : 1);
        $g->_others_move if $kit && $S->{dun};    # bandaging takes a moment
        return;
    }
    add_con($h, $k[$i], -1);
    $h->{fp} = min($d->{fp}, int($h->{fp} + $d->{fp} * $p));
    $g->log("You use the $n.", 'lime');
}
sub orders ($g) {
    my $h = $g->h;
    my @o = (['strike', 'Strike', 'They fight at full strength.'], ['guard', 'Guard me', 'They draw far more blows and suffer less from each, but hit weakly.'], ['hold', 'Hold back', 'They stay out of the next fight entirely.']);
    my ($i) = $g->ui->menu(title => 'Orders', cur => (first { $o[$_][0] eq $h->{order} } 0 .. 2), items => [map { { t => $_->[1] . ($_->[0] eq $h->{order} ? '  (now)' : ''), d => [$_->[2]] } } @o]);
    $h->{order} = $o[$i][0] if defined $i;
}
sub _band_name ($g, $w) { my $h = $g->h; $w eq 'pet' ? $h->{pet}{n} : 'Your ' . (calling($h))[2] }
sub grow ($g, $w) {    # followers or companion may have gained a level: choose what they learn
    my $h = $g->h;
    my $r = $h->{$w} or return;
    if ($w eq 'ret' && (my $t = ret_tier($h)) > ($r->{tier} || 0)) {    # a new name
        my ($was, $now) = map { (calling($h, $_))[2] } $r->{tier} || 0, $t;
        $r->{tier} = $t;
        $g->ui->say('A new name', [pick('It starts as a joke at the campfire. By morning nobody is laughing.', 'A child in the last village called them that, and it stuck.', 'Nobody decided it. One day it was simply what they were called.', 'There is a song about them now. Some of it is true.'), '',
            "Your $was are now known as", [$now, 'orange'], '', $t > 1 ? 'There is no higher name. People will tell stories about these.' : 'They stand a little straighter.']);
        $g->log("Your $was are now known as $now.", 'orange');
    }
    my $lv = skill_level($h, $w);
    return if $lv <= ($r->{told} || 1);
    $r->{told} = $lv;
    $g->log($g->_band_name($w) . ($w eq 'pet' ? ' reaches' : ' reach') . " level $lv.", 'yellow');
    1 while $g->learn($w);
}
sub learn ($g, $w) {    # spend one point; false when done
    my $h = $g->h;
    my $free = skill_free($h, $w);
    my @s = grep { ($h->{$w}{sk}{ $_->[0] } || 0) < 3 } @{ skill_list($h, $w) };
    return 0 if $free < 1 || !@s;
    $g->ui->clear;
    my ($i) = $g->ui->menu(title => $g->_band_name($w) . ': level ' . skill_level($h, $w) . ', ' . plural($free, 'point') . ' to spend', help => 'Enter learns. Esc: decide later', items => [map {
        my ($k, $n, $kind) = @$_;
        my $l = $h->{$w}{sk}{$k} || 0;
        my $from = $l ? 0 : skill_from($w, $k, $h);
        $from > skill_level($h, $w) ? { t => "$n (level $from)", off => 1, d => [["$n 1", 'grey'], $kind eq 'd' ? 'Defence' : 'Attack', '', skill_text($w, $k, 1), '', ["Opens at level $from.", 'yellow']] } :
        { t => $l ? "$n $l to " . ($l + 1) : "Learn $n", c => $kind eq 'd' ? 'ice' : 'orange', d => [["$n " . ($l + 1), 'yellow'], $kind eq 'd' ? ['Defence', 'ice'] : ['Attack', 'orange'], '', skill_text($w, $k, $l + 1), ($l ? ('', ['Now: ' . skill_text($w, $k, $l), 'grey']) : ())] } } @s]);
    return 0 unless defined $i;
    my $k = $s[$i][0];
    skill_learn($h, $w, $k);
    $g->log($g->_band_name($w) . ($w eq 'pet' ? ' learns ' : ' learn ') . "$s[$i][1] $h->{$w}{sk}{$k}.", 'lime');
    return skill_free($h, $w) > 0;
}
sub skills ($g, $w) {    # which of the learned skills are in use
    my ($h, $ui) = ($g->h, $g->ui);
    my $cur = 0;
    my $men = $w eq 'ret';
    while (1) {
        my $r = $h->{$w};
        my ($free, $max) = (skill_free($h, $w), skill_slots($h, $w));
        my @on = @{ $r->{on} || [] };
        my @k = grep { $r->{sk}{ $_->[0] } } @{ skill_list($h, $w) };
        my $next = first { $_ > ($men ? $r->{xp} : $r->{bond}) } @SKILL_AT;
        my @m = (['learn', { t => $free ? 'Learn (' . plural($free, 'point') . ')' : 'Learn (no points)', off => $free < 1, c => 'yellow', d => ['Winning battles beside you raises their level. Each level gives a point to learn a skill or improve one.', $next ? "Next level at $next battles won." : 'They have reached the highest level.'] }],
            ['d', { t => 'Set: defensive', off => !@k, c => 'ice', d => ['Use the best defence skills, then fill up with others.', ($men ? 'Also orders them to guard you.' : ())] }],
            ['a', { t => 'Set: aggressive', off => !@k, c => 'orange', d => ['Use the best attack skills, then fill up with others.', ($men ? 'Also orders them to strike.' : ())] }]);
        for (@k) {
            my ($k, $n, $kind) = @$_;
            my $l = $r->{sk}{$k};
            my $use = grep { $_ eq $k } @on;
            push @m, [$k, { t => sprintf('[%s] %s %d', $use ? 'x' : ' ', $n, $l), c => $kind eq 'd' ? 'ice' : 'orange', d => [["$n $l", 'yellow'], skill_text($w, $k, $l), '', $use ? 'In use. Enter rests it.' : 'Enter puts it to use.'] }];
        }
        $ui->clear;
        my ($i) = $ui->menu(title => $g->_band_name($w) . ': level ' . skill_level($h, $w) . ', ' . @on . " of $max skills in use", cur => $cur, items => [map { $_->[1] } @m], help => 'Blue defends, orange attacks. Esc goes back');
        return unless defined $i;
        $cur = $i;
        my $k = $m[$i][0];
        if ($k eq 'learn') { 1 while $g->learn($w) }
        elsif ($k =~ /^[da]$/) { skill_set($h, $w, $k); $h->{order} = $k eq 'd' ? 'guard' : 'strike' if $men }
        elsif (grep { $_ eq $k } @on) { $r->{on} = [grep { $_ ne $k } @on] }
        elsif (@on >= $max) { $ui->say('Skills', "Only $max at a time" . ($max < 3 ? ', or 3 from level 7' : '') . '. Rest another one first.') }
        else { $r->{on} = [@on, $k] }
    }
}
sub skill_line ($g, $w) {
    my $r = $g->h->{$w};
    return 'Level ' . skill_level($g->h, $w) . '. In use: ' . (join(', ', map { skill_of($w, $_)->[1] . " $r->{sk}{$_}" } @{ $r->{on} || [] }) || 'no skills') . '.';
}
sub followers ($g) {
    my $h = $g->h;
    return $g->ui->say('Followers', "Nobody follows you yet, unless you count the crow. At level $CALLING_LEVEL, a " . lc("$RACE{$h->{race}}{n} $CLASS{$h->{cls}}{n}") . ' may become ' . (calling($h))[0] . '.') unless $h->{ret};
    my ($t, $one, $many) = calling($h);
    my ($hp, $dm) = ret_unit($h);
    my $rk = ret_rank($h->{ret});
    my $u = muster($h);
    my $k = $h->{hold};
    my $e = $k && $k->{exp};
    my @where = ("You lead $u->{all} $many of a possible $u->{cap}:", sprintf('%4d with you%s', $u->{with}, $u->{hurt} ? ', fit to fight' : ''));
    push @where, sprintf('%4d wounded: out of fights until healed', $u->{hurt}) if $u->{hurt};
    push @where, sprintf('%4d on guard at %s', $u->{home}, $k->{name}) if $k;
    push @where, sprintf('%4d away until day %d: %s', $u->{out}, $e->{back}, lcfirst $EXPED[ $e->{i} ][0]) if $u->{out};
    push @where, sprintf('%4d back from an expedition, waiting at %s', $u->{back}, $k->{name}) if $u->{back};
    my ($i) = $g->ui->menu(title => $t, text => join("\n", @where, '', "They are $rk->[0] ($h->{ret}{xp} battles): $hp health, " . sprintf('%.0f', $dm) . ' damage each.', $STYLE{ $CLASS{ $h->{cls} }{style} }{d}, $g->skill_line('ret'), wages($h) ? 'Pay: ' . wages($h) . ' gold a day.' : 'They ask no pay.'),
        items => [{ t => 'Give orders (now: ' . { strike => 'strike', guard => 'guard me', hold => 'hold back' }->{ $h->{order} } . ')' }, { t => 'Skills' . (skill_free($h, 'ret') > 0 ? ' (' . plural(skill_free($h, 'ret'), 'point') . ' to spend)' : '') }, { t => "Send one $one home for good", off => $h->{ret}{n} < 1 }]);
    return unless defined $i;
    if ($i == 0) { $g->orders } elsif ($i == 1) { $g->skills('ret') } elsif ($g->ui->confirm('Dismiss', 'Are you sure?')) { $h->{ret}{n}-- }
}
1;
