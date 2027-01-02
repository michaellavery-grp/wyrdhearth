package Wyrdhearth::War;
# Armies and pitched battles: what units are worth, who turns up, and the fight on the field.
# No screen code. Field.pm draws a battle by listening through {eye}. Both sides think with the
# same ai(), so a battle can be played by nobody at all: see autoplay and forecast.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use POSIX qw(ceil);
use List::Util qw(max min first sum0 shuffle);
use Exporter 'import';
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules ();
BEGIN { Wyrdhearth::Rules->import(grep { $_ ne "reach" } @Wyrdhearth::Rules::EXPORT) }    # a stack has a reach of its own here
our @EXPORT_OK = qw(unit army_size army_strength unit_strength make_host host_strength trait_lines dwelling_cost field_text engine_text lord_host);
our ($COLS, $ROWS, $DUSK) = (12, 6, 30);
our @LEAD = (.012, .008, 6);    # what each level of a rival lord is worth: harm done, harm spared, and the strength of their spell
our $TOWER = 30;    # what the archers on a wall do each round, per level of the wall
our $PACE = .5;    # lower makes battles longer

# ------------------------------------------------------------ units
sub _spec ($key, $row, $better, $T = $TIER{$key}) {
    my ($one, $many, $up1, $upm, $home, $art, $col, $hp, $dm, $spd, $fl) = @$row;
    my $q = $better ? 1.35 : 1;
    return { key => $key, one => $better ? $up1 : $one, many => $better ? $upm : $many, up => $upm, home => $home, art => $art, col => $col, fl => $fl, better => $better ? 1 : 0,
        hp => int($T->{hp} * $hp * $q + .5), dmg => $T->{dmg} * $dm * $q, spd => $spd + ($better ? 1 : 0) };
}
# What a lord of this people and craft can train. Improved once the dwelling is.
sub unit ($h, $key, $better = undef) {
    my $row = $key eq 'cls' ? $CHAMPION{ $h->{cls} } : $key eq 'kin' ? $KIN{ ($h->{found} || {})->{biome} || 'meadow' } : $ROSTER{ $h->{race} }[ substr($key, 1) - 1 ];
    my $dw = $h->{hold} && $h->{hold}{dw} && $h->{hold}{dw}{$key};
    my $u = _spec($key, $row, $better // ($dw && $dw->{l} > 1));
    $u->{$_} = $TIER{$key}{$_} for qw(price grow lv);
    $u->{grow} = min(3, ($h->{found} || {})->{kin} || 0) if $key eq 'kin';
    return $u;
}
sub unit_strength ($u) { sqrt($u->{hp} * $u->{dmg}) * ($u->{fl}{shoot} ? 1.2 : 1) * ($u->{fl}{twice} ? 1.3 : 1) }
sub army_size ($a) { sum0(values %{ $a || {} }) }
sub army_strength ($h, $a) { int sum0(map { $a->{$_} * unit_strength(unit($h, $_)) } keys %{ $a || {} }) }
sub trait_lines ($u) { map { my $t = $TRAIT{$_}; $t =~ /%d/ ? sprintf($t, $u->{fl}{$_}) : sprintf $t } sort keys %{ $u->{fl} } }
# To build a dwelling, or to improve it: that also retrains everyone who came from it.
sub dwelling_cost ($h, $key) {
    my $dw = ($h->{hold}{dw} || {})->{$key} or return $TIER{$key}{cost};
    my $have = sum0(map { ($_ || {})->{$key} || 0 } $h->{army}, $h->{hold}{army}) + ($dw->{stock} || 0);
    return int(max(300, $TIER{$key}{cost}) * .8 + .35 * $TIER{$key}{price} * $have);
}
sub engine_text ($k, $l) { my $v = $ENGINE{$k}[3][$l - 1]; sprintf $ENGINE{$k}[1], @$v }

# ------------------------------------------------------------ war hosts
# { b => biome, n => name, units => [[row, how many]...] } of about the given strength
sub make_host ($biome, $s) {
    my $H = $HOST{$biome} || $HOST{meadow};
    my $host = { b => $biome, n => pick(@{ $H->{n} }) };
    $host->{units} = _fill($host, $s, $#{ $H->{units} });
    return $host;
}
# The same for a rival lord, out of the soldiers any lord of that people and craft can train.
# lord: { name, race, cls, lvl, up => improved }; own: the lord is there in person, with a household.
sub lord_host ($lord, $s, $own = 1) {
    my $host = { b => "$lord->{race}:$lord->{cls}", n => "The army of $lord->{name}", lord => $lord };
    my $u = $own ? unit_strength(_foe($host, 9)) * 5 : 0;
    $host->{units} = _fill($host, max(60, $s - $u), 5);
    push @{ $host->{units} }, [9, 5] if $own;
    return $host;
}
sub _fill ($host, $s, $last) {
    my @r = grep { unit_strength(_foe($host, $_)) * 2 <= $s * .4 } 0 .. $last;
    @r = (0, 1) if @r < 2;
    my @w = map { .6 + rand .8 } @r;
    my $t = sum0(@w);
    return [map { [$r[$_], max(1, int($s * $w[$_] / $t / unit_strength(_foe($host, $r[$_])) + .5))] } 0 .. $#r];
}
sub _foe ($host, $i) {
    if (my $l = $host->{lord}) {
        my $T = $i < 5 ? $TIER{ 't' . ($i + 1) } : $TIER{cls};
        return { %{ _spec("e$i", $i < 5 ? $ROSTER{ $l->{race} }[$i] : $CHAMPION{ $l->{cls} }, $l->{up}, $T) }, key => "e$i", fam => $l->{cls} eq 'necromancer' && $i < 9 ? 'undead' : 'folk' } if $i < 9;
        my $r = $RETAINER{ $CLASS{ $l->{cls} }{style} };
        return { %{ _spec('e9', ["housecarl of $l->{name}", "housecarls of $l->{name}", '', '', '', $r->[0], 'yellow', 1, 1, 5, $r->[1]], 0, { hp => 40 + 5 * $l->{lvl}, dmg => 6 + .7 * $l->{lvl} }) }, fam => 'folk' };
    }
    my ($one, $many, $t, $fam, $art, $col, $hp, $dm, $spd, $fl) = @{ ($HOST{ $host->{b} } || $HOST{meadow})->{units}[$i] };
    return { %{ _spec("e$i", [$one, $many, '', '', '', $art, $col, $hp, $dm, $spd, $fl], 0, $TIER{$t}) }, fam => $fam };
}
sub host_strength ($host) { int sum0(map { $_->[1] * unit_strength(_foe($host, $_->[0])) } @{ $host->{units} }) }
sub host_units ($host) { map { { %{ _foe($host, $_->[0]) }, n => $_->[1] } } grep { $_->[1] > 0 } @{ $host->{units} } }

# ------------------------------------------------------------ a battle
# h: the hero; army: { key => n }; host; morale; walls (fighting at home) or fwalls (they are at home), 0-3. The hero's followers join as
# a stack of their own. eye: called with (event, %details) as things happen.
sub new ($class, %o) {
    my $h = $o{h};
    my $k = $h->{hold} || {};
    my $w = bless { h => $h, d => derive($h), st => [], rock => {}, round => 0, log => [], queue => [], late => [], buff => {}, casts => 0, cast => 0, morale => $o{morale} || 0, walls => $o{walls} || 0,
        tent => $k->{tent} || 0, bolt => $k->{bolt} || 0, biome => $o{host}{ground} || $o{host}{b}, fatk => 1, fdef => 1 - .06 * ($o{fwalls} || 0), brick => {}, lord => $o{host}{lord}, name => $o{host}{n}, eye => $o{eye} || sub { } }, $class;
    my $m = max(map { mod($w->{d}{$_}) } qw(mig agi));
    $w->{atk} = 1 + .03 * max(0, $m) + .02 * max(0, $h->{lvl} - 15);
    $w->{def} = 1 - min(.35, .03 * max(0, mod($w->{d}{vig})) + .02 * max(0, $h->{lvl} - 15) + .06 * $w->{walls});
    $w->_add(0, { %{ unit($h, $_) }, n => $o{army}{$_} }) for grep { ($o{army}{$_} || 0) > 0 } @UNITS;
    if ($h->{ret} && $h->{ret}{n} > 0 && !$o{alone}) {
        my (undef, $one, $many) = calling($h);
        my ($hp, $dm) = ret_unit($h);
        my ($art, $fl) = @{ $RETAINER{ $CLASS{ $h->{cls} }{style} } };
        $w->_add(0, { key => 'ret', one => $one, many => $many, art => $art, col => 'orange', fl => $fl, hp => $hp, dmg => $dm * 1.6, spd => 4, n => $h->{ret}{n} });
    }
    if (my $l = $w->{lord}) { $w->{fatk} = 1 + $LEAD[0] * $l->{lvl}; $w->{fdef} *= 1 - $LEAD[1] * $l->{lvl} }    # they can lead as well
    my @foe = host_units($o{host});
    while (@foe < 6 && (my ($big) = sort { $b->{n} <=> $a->{n} } grep { $_->{n} >= 24 } @foe)) {    # a great mob comes in two halves
        my $half = int($big->{n} / 2);
        $big->{n} -= $half;
        push @foe, { %$big, n => $half };
    }
    $w->_add(1, $_) for @foe;
    for my $side (0, 1) {    # shooters stand behind
        my (@back, @front);
        push @{ $_->{fl}{shoot} || $_->{fl}{heal} ? \@back : \@front }, $_ for $w->all($side);
        while (@back > $ROWS) { push @front, pop @back }
        for my $c ([\@back, 0], [[@front[0 .. min($#front, $ROWS - 1)]], 1], [[@front[$ROWS .. $#front]], 2]) {
            my ($l, $x) = @$c;
            for my $i (0 .. $#$l) { $l->[$i]{y} = int(($i + .5) * $ROWS / @$l); $l->[$i]{x} = $side ? $COLS - 1 - $x : $x }
        }
    }
    my $lv = $o{walls} || $o{fwalls} || 0;
    for (1 .. 2 + int rand 4) { $w->{rock}{ ($lv ? 5 + int rand 2 : 4 + int rand 4) . ',' . int(rand $ROWS) } = int rand 3 }
    if ($lv) {    # a wall from edge to edge, with a gate in it. Whoever is outside has to break through, or fly
        $w->{tower} = $lv;
        $w->{siege} = $o{walls} ? 0 : 1;    # the side that is at home
        my $x = $o{walls} ? 3 : $COLS - 4;
        my $gate = 1 + int rand($ROWS - 2);
        for my $y (0 .. $ROWS - 1) { $w->{rock}{"$x,$y"} = $y == $gate ? 4 : 3; $w->{brick}{"$x,$y"} = (0, 90, 180, 300)[$lv] * ($y == $gate ? .6 : 1) }
    }
    return $w;
}
sub _add ($w, $side, $u) {
    push @{ $w->{st} }, { %$u, id => scalar @{ $w->{st} }, side => $side, mhp => $u->{hp}, start => $u->{n}, shots => $u->{fl}{shoot} || 0, st => {}, x => 0, y => 0, struck => 0 };
}
sub say ($w, $t) { push @{ $w->{log} }, ucfirst $t }
sub see ($w, $what, %o) { $w->{eye}->($what, %o) }
sub all ($w, $side = undef) { grep { $_->{n} > 0 && (!defined $side || $_->{side} == $side) } @{ $w->{st} } }
sub at ($w, $x, $y) { first { $_->{n} > 0 && $_->{x} == $x && $_->{y} == $y } @{ $w->{st} } }
sub gap ($s, $t) { max(abs($s->{x} - $t->{x}), abs($s->{y} - $t->{y})) }
sub total ($s) { $s->{n} > 0 ? ($s->{n} - 1) * $s->{mhp} + $s->{hp} : 0 }
sub worth ($s) { sqrt(max(0, total($s)) * $s->{n} * $s->{dmg}) }
sub label ($s) { ($s->{side} ? 'the ' : 'your ') . ($s->{n} == 1 ? $s->{one} : $s->{many}) }
sub flee ($w) { $_->{n} = int($_->{n} * .8 + .5) for $w->all(0); $w->{fled} = 1 }
sub over ($w) {
    return 'fled' if $w->{fled};
    return 'lost' unless $w->all(0);
    return 'won' unless $w->all(1);
    return $w->{dusk} || '';
}
sub speed ($w, $s) { max(1, $s->{spd} + (!$s->{side} && $w->{buff}{haste} ? 2 : 0)) }

# Where a stack can go this turn: { "x,y" => [steps, from] }, its own square included.
sub reach ($w, $s, $far = $s->{st}{root} ? 0 : $w->speed($s)) {
    my %r = ("$s->{x},$s->{y}" => [0, '']);
    my %full = map { ("$_->{x},$_->{y}" => 1) } $w->all;
    my $free = sub ($x, $y) { $x >= 0 && $y >= 0 && $x < $COLS && $y < $ROWS && !$full{"$x,$y"} && !defined $w->{rock}{"$x,$y"} };
    if ($s->{fl}{fly}) {
        for my $x ($s->{x} - $far .. $s->{x} + $far) { for my $y (0 .. $ROWS - 1) { my $n = max(abs($x - $s->{x}), abs($y - $s->{y})); $r{"$x,$y"} ||= [$n, "$s->{x},$s->{y}"] if $n <= $far && $free->($x, $y) } }
        return \%r;
    }
    my @q = ([$s->{x}, $s->{y}, 0]);
    while (my $c = shift @q) {
        my ($x, $y, $n) = @$c;
        next if $n >= $far;
        for my $d ([1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]) {
            my ($p, $v) = ($x + $d->[0], $y + $d->[1]);
            next if $r{"$p,$v"} || !$free->($p, $v);
            $r{"$p,$v"} = [$n + 1, "$x,$y"];
            push @q, [$p, $v, $n + 1];
        }
    }
    return \%r;
}
# The nearest square from which $s can strike $t, or undef.
sub stand ($w, $s, $t, $r) {
    my ($best, $n);
    for my $k (sort keys %$r) {
        my ($x, $y) = split /,/, $k;
        next if max(abs($x - $t->{x}), abs($y - $t->{y})) != 1;
        ($best, $n) = ($k, $r->{$k}[0]) if !defined $n || $r->{$k}[0] < $n;
    }
    return $best;
}
sub crowded ($w, $s) { first { gap($s, $_) == 1 } $w->all(1 - $s->{side}) }
sub can_shoot ($w, $s) { $s->{shots} > 0 && !$w->crowded($s) }

# Whose turn it is, or undef when the battle is over. Runs whatever happens between turns.
sub ready ($w) {
    while (!$w->over) {
        if (!@{ $w->{queue} }) {
            if (@{ $w->{late} }) { $w->{queue} = [reverse @{ $w->{late} }]; $w->{late} = []; $w->{waited} = 1 }
            else { $w->_round; next }
        }
        my $s = $w->{queue}[0];
        if ($s->{n} < 1) { shift @{ $w->{queue} }; next }
        return $s if $w->{now} && $w->{now} == $s;
        $w->{now} = $s;
        delete $s->{st}{guard};
        for my $k (qw(burn poison)) {
            my $f = $s->{st}{$k} or next;
            my $n = $w->_harm($s, $f->[1], $k);
            $w->say(label($s) . ($k eq 'burn' ? ' burn' : ' sicken') . ': ' . int($f->[1]) . ' harm' . ($n ? ", $n lost." : '.')) ;
            delete $s->{st}{$k} if --$f->[0] < 1;
        }
        next if $s->{n} < 1;
        if (delete $s->{st}{stun}) { $w->say(label($s) . ' stand dazed.'); $w->see('word', to => $s, t => 'dazed'); $w->_done; next }
        if (!$s->{side} && $w->{morale} < 0 && chance(-5 * $w->{morale})) { $w->say(label($s) . ' look at each other, and do not move.'); $w->see('word', to => $s, t => 'afraid'); $w->_done; next }
        return $s;
    }
    return undef;
}
sub _done ($w) { my $s = shift @{ $w->{queue} }; if ($s) { delete $s->{st}{$_} for grep { $s->{st}{$_} && !ref $s->{st}{$_} && $_ ne 'guard' && --$s->{st}{$_} < 1 } qw(root fear) } $w->{now} = undef }
sub _round ($w) {
    if ($w->{round} >= $DUSK) {    # nobody fights in the dark
        my ($mine, $its) = map { sum0(map { worth($_) } $w->all($_)) } 0, 1;
        $w->{dusk} = $mine >= $its ? 'won' : 'fled';
        return $w->say('Night falls on the field. ' . ($mine >= $its ? 'By morning they have gone.' : 'You draw off under cover of dark.'));
    }
    $w->{round}++;
    $w->{waited} = 0;
    my $h = $w->{h};
    for (keys %{ $w->{buff} }) { delete $w->{buff}{$_} if --$w->{buff}{$_} < 1 }
    $_->{struck} = 0 for @{ $w->{st} };
    if ($w->{round} > 1) {
        $h->{fp} = min($w->{d}{fp}, $h->{fp} + ceil($w->{d}{fp} * .04));
        for my $s (grep { $_->{fl}{regen} } $w->all) { $s->{hp} = min($s->{mhp}, $s->{hp} + int($s->{mhp} * .4)) }
        if (my $t = $w->{tent}) { if (my $s = $w->_worst(0)) { $w->_mend($s, $ENGINE{tent}[3][$t - 1][0], 'The first-aid tent mends') } }
        if ($w->{buff}{regen}) { $w->_mend($_, $w->{d}{power} * .5, '') for $w->all(0) }
    }
    if (my $l = $w->{bolt}) {
        if (my ($t) = sort { worth($b) <=> worth($a) } $w->all(1)) {
            $w->see('shot', x => -1, y => 3, to => $t, ch => '=', col => 'white');
            my $n = $w->_harm($t, $ENGINE{bolt}[3][$l - 1][0] * (.85 + rand .3), 'phys');
            $w->say('The bolt-thrower hits ' . label($t) . ($n ? ": $n fall." : '.'));
        }
    }
    if (my $l = $w->{lord}) {    # the other lord has a spell too
        my ($name, $el) = @{ $LORD{ $l->{cls} }{spell} };
        if (my $t = pick(grep { worth($_) } $w->all(0))) {
            $w->see('cry', t => "$l->{name}: $name!");
            $w->see('shot', x => $COLS, y => 0, to => $t, side => 1, ch => '*', col => 'pink');
            my $n = $w->_harm($t, $LEAD[2] * $l->{lvl} * (.8 + rand .4) * ($w->{buff}{guard} ? .75 : 1), $el);
            $w->say("$l->{name}: $name! " . ($n ? "$n of " . label($t) . ' fall.' : ucfirst(label($t)) . ' stagger.'));
        }
    }
    if (defined $w->{siege} && (my $lv = $w->{tower}) && %{ $w->{brick} }) {    # archers on the wall
        if (my $t = pick($w->all(1 - $w->{siege}))) { $w->see('shot', x => $w->{siege} ? $COLS - 4 : 3, y => 2, to => $t, side => $w->{siege}, ch => '-', col => 'white'); my $n = $w->_harm($t, $TOWER * $lv * (.8 + rand .4)); $w->say('Archers on the wall find ' . label($t) . ($n ? ": $n fall." : '.')) }
    }
    $w->{cast} = 0;
    $w->{queue} = [sort { $w->speed($b) <=> $w->speed($a) || $a->{side} <=> $b->{side} || $a->{id} <=> $b->{id} } shuffle $w->all];
    $w->see('round', n => $w->{round});
}
sub _worst ($w, $side) { my ($s) = sort { $b->{start} * $b->{mhp} - total($b) <=> $a->{start} * $a->{mhp} - total($a) } $w->all($side); $s && total($s) < $s->{start} * $s->{mhp} ? $s : undef }
sub _mend ($w, $s, $amt, $by) {
    my $was = $s->{n};
    my $v = min($s->{start} * $s->{mhp}, total($s) + int $amt);
    my $got = $v - total($s);
    return 0 if $got < 1;
    $s->{n} = ceil($v / $s->{mhp});
    $s->{hp} = $v - ($s->{n} - 1) * $s->{mhp};
    $w->see('mend', to => $s, n => $got);
    $w->say("$by " . label($s) . ($s->{n} > $was ? ': ' . ($s->{n} - $was) . ' back on their feet.' : '.')) if $by;
    return $got;
}
sub _harm ($w, $t, $dmg, $el = 'phys') {    # returns how many fell
    my $v = total($t) - max(1, int $dmg);
    my $was = $t->{n};
    if ($v <= 0) { $t->{n} = 0; $t->{hp} = 0 } else { $t->{n} = ceil($v / $t->{mhp}); $t->{hp} = $v - ($t->{n} - 1) * $t->{mhp} }
    $w->see('hit', to => $t, n => int $dmg, dead => $was - $t->{n}, el => $el);
    if (!$t->{n} && $t->{fl}{rise} && !$t->{rose}++) {
        $t->{n} = ceil($t->{start} / 3); $t->{hp} = $t->{mhp};
        $w->say(label($t) . ' burn to ash, and get up again.');
        $w->see('word', to => $t, t => 'risen!');
        $w->see('mend', to => $t, n => $t->{n});
    }
    return $was - $t->{n};
}
# Harm done to a wall. Big things are good at it.
sub batter ($w, $s) { $s->{n} * $s->{dmg} * $PACE * ($s->{side} ? 1 : $w->{atk}) * ($s->{fl}{blast} || $s->{fl}{sweep} ? 1.5 : $s->{fl}{shoot} ? .5 : 1) }
# Expected harm of $s on $t. o: far (shooting), moved
sub guess ($w, $s, $t, %o) {
    my $f = $s->{fl};
    my $v = $s->{n} * $s->{dmg} * $PACE;
    $v *= $s->{side} ? $w->{fatk} : $w->{atk} * ($w->{buff}{might} ? 1.25 : 1);
    $v *= .67 if $s->{st}{fear};
    if ($o{far}) { $v *= .5 if gap($s, $t) > 7 && !$f->{magic} }
    else {
        $v *= .5 if $f->{shoot};
        $v *= 1 + .08 * ($o{moved} || 0) if $f->{charge} && !$t->{fl}{brace};
        $v *= 1.5 if $f->{brace} && $t->{fl}{charge};
    }
    $v *= .75 if $t->{fl}{wall} && !$f->{magic};
    $v *= .7 if $t->{st}{guard};
    $v *= $t->{side} ? $w->{fdef} : $w->{def} * ($w->{buff}{guard} ? .75 : 1);
    return $v;
}
sub _strike ($w, $s, $t, $verb, %o) {
    my $mul = $o{mul} || 1;
    if (!$t->{side} && $w->{buff}{evade} && chance(25)) { $w->say(label($s) . " $verb " . label($t) . ', and find nobody there.'); $w->see('word', to => $t, t => 'missed'); return 0 }
    my $dmg = $w->guess($s, $t, %o) * $mul * (.85 + rand .3);
    my $before = worth($t);
    my $n = $w->_harm($t, $dmg);
    $w->say(label($s) . " $verb " . label($t) . ' for ' . max(1, int $dmg) . ($n ? ": $n fall." : '.')) unless $o{quiet};
    if ($s->{fl}{drain} && $s->{n} > 0) { $w->_mend($s, $dmg * .35, '') }
    return $dmg if $t->{n} < 1;
    my $odds = min(1, 2 * worth($s) / ($before || 1));    # a handful cannot daunt a multitude
    for my $k (qw(root stun fear burn poison)) {
        my $p = $s->{fl}{$k} or next;
        next unless chance($p * $odds * $mul);
        $t->{st}{$k} = $k =~ /burn|poison/ ? [3, max(1, $dmg * .2)] : $k eq 'root' ? 2 : $k eq 'fear' ? 2 : 1;
        $w->say(label($t) . ' ' . { root => 'are held fast.', stun => 'are stunned.', fear => 'waver.', burn => 'catch fire.', poison => 'are poisoned.' }->{$k});
        $w->see('word', to => $t, t => { root => 'held', stun => 'stunned', fear => 'afraid', burn => 'on fire', poison => 'poisoned' }->{$k});
    }
    return $dmg;
}
sub _beside ($w, $c, $side, $not) { grep { $_ != $not && gap($c, $_) == 1 } $w->all($side) }
sub _walk ($w, $s, $k, $r) {    # to square "x,y"; returns the steps taken
    return 0 if $k eq "$s->{x},$s->{y}";
    my ($n, @p) = ($r->{$k}[0]);
    for (my $c = $k; $r->{$c} && $r->{$c}[0]; $c = $r->{$c}[1]) { unshift @p, [split /,/, $c] }
    if ($s->{fl}{fly}) { my ($x, $y) = split /,/, $k; @p = map { [int($s->{x} + ($x - $s->{x}) * $_ / $n + .5), int($s->{y} + ($y - $s->{y}) * $_ / $n + .5)] } 1 .. $n }
    for (@p) { @$s{qw(x y)} = @$_; $w->see('step', who => $s) }
    return $n;
}
# The stack whose turn it is does something: move (x, y), attack (t), shoot (t), mend (t), defend, wait.
# Returns false, and nothing happens, if it cannot.
sub act ($w, $what, %o) {
    my $s = $w->ready or return 0;
    my $t = $o{t};
    if ($what eq 'wait') {
        return 0 if $w->{waited};
        push @{ $w->{late} }, shift @{ $w->{queue} };
        $w->{now} = undef;
        return 1;
    }
    if ($what eq 'move') {
        my $r = $w->reach($s);
        my $k = "$o{x},$o{y}";
        return 0 if !$r->{$k} || !$r->{$k}[0];
        $w->_walk($s, $k, $r);
    }
    elsif ($what eq 'defend') { $s->{st}{guard} = 1; $w->say(label($s) . ' dig in.'); $w->see('word', to => $s, t => 'dig in') }
    elsif ($what eq 'mend') {
        return 0 unless $s->{fl}{heal} && $t && !($t->{side} - $s->{side}) && $t->{n} > 0;
        return 0 unless $w->_mend($t, $s->{n} * $s->{dmg} * .7, label($s) . ' tend');
    }
    elsif ($what eq 'shoot') {
        return 0 unless $t && $t->{side} != $s->{side} && $t->{n} > 0 && $w->can_shoot($s);
        $s->{shots}--;
        $w->see('shot', x => $s->{x}, y => $s->{y}, to => $t, side => $s->{side}, ch => $s->{fl}{magic} ? '*' : $s->{art} eq 'bomb' ? 'o' : '-', col => $s->{fl}{magic} ? 'pink' : 'white');
        my @near = $s->{fl}{blast} ? $w->_beside($t, $t->{side}, $t) : ();
        $w->_strike($s, $t, $s->{fl}{magic} ? 'blast' : 'shoot', far => 1);
        $w->_strike($s, $_, 'catch', far => 1, mul => .4) for @near;
    }
    elsif ($what eq 'attack') {
        return 0 unless $t && $t->{side} != $s->{side} && $t->{n} > 0;
        my $r = $w->reach($s);
        my $k = $w->stand($s, $t, $r) or return 0;
        my $moved = $w->_walk($s, $k, $r);
        $w->see('clash', who => $s, to => $t);
        my @near = $s->{fl}{sweep} ? $w->_beside($s, $t->{side}, $t) : ();
        $w->_strike($s, $t, $moved > 2 && $s->{fl}{charge} ? 'charge' : 'strike', moved => $moved);
        $w->_strike($s, $_, 'sweep over', mul => .4) for @near;
        if ($t->{n} > 0 && !$s->{fl}{noret} && !$t->{struck}++) { $w->see('clash', who => $t, to => $s); $w->_strike($t, $s, 'strike back at') }
        if ($s->{fl}{twice} && $s->{n} > 0 && $t->{n} > 0) { $w->_strike($s, $t, 'strike again at') }
    }
    elsif ($what eq 'break') {    # batter the wall
        my $k = "$o{x},$o{y}";
        return 0 unless $w->{brick}{$k};
        my $r = $w->reach($s);
        my $c = $w->stand($s, { x => $o{x}, y => $o{y} }, $r) or return 0;
        $w->_walk($s, $c, $r);
        my $v = $w->batter($s);
        my $word = $w->{rock}{$k} == 4 ? 'gate' : 'wall';
        $w->see('wall', x => $o{x}, y => $o{y}, n => int $v);
        if (($w->{brick}{$k} -= $v) <= 0) { delete $w->{brick}{$k}; delete $w->{rock}{$k}; $w->say(label($s) . " bring down the $word!"); $w->see('cry', t => "The $word is down!") }
        else { $w->say(label($s) . " batter the $word: " . ceil($w->{brick}{$k}) . ' more will do it.') }
    }
    else { return 0 }
    $w->_done;
    if (!$s->{side} && $s->{n} > 0 && $w->{morale} > 0 && !$s->{again} && chance(4 * $w->{morale})) { $s->{again} = 1; unshift @{ $w->{queue} }, $s; $w->say('Spirits are high: ' . label($s) . ' move again!'); $w->see('word', to => $s, t => 'again!') }
    else { $s->{again} = 0 }
    return 1;
}
# ------------------------------------------------------------ the lord's own magic
# Once a round, any skill or spell but the lasting ones. $t is needed when it is aimed at one.
sub spells ($w) { grep { !$_->[4]{boon} } abilities($w->{h}) }
sub spell_power ($w, $ab) { $w->{d}{power} * $ab->[4]{mul} * ($ab->[3] eq 'all' ? .6 : 1.5) * ((first { $_->{fl}{counsel} } $w->all(0)) ? 1.25 : 1) }
sub cast ($w, $ab, $t = undef) {
    my ($h, $e) = ($w->{h}, $ab->[4]);
    return 0 if $w->{cast} || $h->{fp} < $ab->[2];
    my @t = !$e->{mul} ? () : $ab->[3] eq 'all' ? $w->all(1) : ($t && $t->{side} && $t->{n} > 0 ? $t : return 0);
    $h->{fp} -= $ab->[2];
    $w->{cast} = 1;
    $w->{casts}++;
    my $el = $e->{el} || $w->{d}{el};
    $w->say("You use $ab->[1]!");
    $w->see('spell', ab => $ab, el => $el, to => \@t);
    my $sum = 0;
    for my $f (@t) {
        my $F = $FAMILY{ $f->{fam} || 'folk' };
        my $v = $w->spell_power($ab) * (.9 + rand .2) * (($F->{weak} || '') eq $el ? 1.35 : ($F->{res} || '') eq $el ? .7 : 1);
        $v *= $e->{exec} if $e->{exec} && $f->{n} < $f->{start} / 2;
        my $n = $w->_harm($f, $v, $el);
        $sum += $v;
        $w->say('It hits ' . label($f) . ' for ' . int($v) . ($n ? ": $n fall." : '.'));
        if ($e->{fx} && $f->{n} > 0 && chance($e->{fx}[1])) {
            my $k = { chill => 'root', weak => 'fear', bleed => 'poison' }->{ $e->{fx}[0] } || $e->{fx}[0];
            $f->{st}{$k} = $k =~ /burn|poison/ ? [3, $v * .2] : $k eq 'stun' ? 1 : 2;
        }
    }
    my $heal = ($e->{heal} || 0) * $w->{d}{power} * 6 + ($e->{drain} || 0) * $sum;
    if ($heal > 0) { my $s = $w->_worst(0); $s ? $w->_mend($s, $heal, 'It mends') : do { $w->say('Nobody needs mending.'); $w->see('cry', t => 'Nobody needs mending.') } }
    if (my $b = $e->{self}) { my $k = $b->[0] eq 'ward' ? 'guard' : $b->[0]; $w->{buff}{$k} = $b->[1] + 1; $w->say(ucfirst field_buff($k) . " for $b->[1] rounds."); $w->see('cry', t => ucfirst field_buff($k) . " for $b->[1] rounds.") }
    return 1;
}
sub field_buff ($k) { { guard => 'your army takes a quarter less harm', evade => 'a quarter of the blows at your army miss', might => 'your army does a quarter more harm', haste => 'your army moves two squares farther', regen => 'your army mends each round' }->{$k} }
sub field_text ($ab, $w) {    # what a skill does on the field
    my $e = $ab->[4];
    my @l;
    push @l, ($ab->[3] eq 'all' ? 'Every enemy stack: ' : 'One enemy stack: ') . int($w->spell_power($ab)) . ' harm' . ($e->{el} ? " ($e->{el})." : '.') if $e->{mul};
    push @l, 'Much worse for a stack below half strength.' if $e->{exec};
    push @l, 'Mends your worst-hurt stack for ' . int($e->{heal} * $w->{d}{power} * 6) . '.' if $e->{heal};
    push @l, 'Part of the harm mends your own.' if $e->{drain};
    push @l, "$e->{fx}[1]% chance to " . { chill => 'root them', weak => 'frighten them', stun => 'stun them', burn => 'burn them', poison => 'poison them', bleed => 'bleed them' }->{ $e->{fx}[0] } . '.' if $e->{fx};
    push @l, ucfirst(field_buff($e->{self}[0] eq 'ward' ? 'guard' : $e->{self}[0])) . ", $e->{self}[1] rounds." if $e->{self};
    return @l;
}
# ------------------------------------------------------------ thinking
# The best thing for the stack whose turn it is: (what, %details)
sub ai ($w, $s) {
    my @foe = $w->all(1 - $s->{side});
    my $gain = sub ($t, $v) { my $l = total($t); worth($t) * min(1, $v / $l) + ($v >= $l ? worth($t) * .3 : 0) };
    my ($best, @do) = (0);
    if ($w->can_shoot($s)) {
        for my $t (@foe) { my $v = $gain->($t, $w->guess($s, $t, far => 1)) * ($t->{fl}{shoot} ? 1.15 : 1); ($best, @do) = ($v, 'shoot', t => $t) if $v > $best }
    } else {
        my $r = $w->reach($s);
        for my $t (@foe) {
            my $k = $w->stand($s, $t, $r) or next;
            my $v = $w->guess($s, $t, moved => $r->{$k}[0]) * ($s->{fl}{twice} ? 1.7 : 1);
            my $g = $gain->($t, $v) * ($t->{fl}{shoot} ? 1.25 : 1);
            $g -= .4 * $gain->($s, $w->guess($t, $s) * (1 - min(1, $v / total($t)))) unless $s->{fl}{noret} || $t->{struck};
            $g = max($g, .01);
            ($best, @do) = ($g, 'attack', t => $t) if $g > $best;
        }
    }
    if ($s->{fl}{heal} && (my $f = $w->_worst($s->{side}))) {
        my $v = worth($f) * min(1, $f->{start} * $f->{mhp} - total($f), $s->{n} * $s->{dmg} * .7) && min($f->{start} * $f->{mhp} - total($f), $s->{n} * $s->{dmg} * .7) / total($f) * worth($f);
        ($best, @do) = ($v, 'mend', t => $f) if $v > $best;
    }
    return @do if @do;
    return ('defend') if $s->{st}{root};
    my $far = $w->reach($s, 99);    # nobody in reach: close in on the nearest
    my ($k, $n);
    for my $t (@foe) { my $c = $w->stand($s, $t, $far) or next; ($k, $n) = ($c, $far->{$c}[0]) if !defined $n || $far->{$c}[0] < $n }
    if (!$k && defined $w->{siege} && $w->{siege} != $s->{side} && %{ $w->{brick} }) {    # there is a wall in the way: the nearest piece, gates first
        my ($b, $c, $v);
        for my $q (sort keys %{ $w->{brick} }) {
            my %q; @q{qw(x y)} = split /,/, $q;
            my $p = $w->stand($s, \%q, $far) or next;
            my $cost = $far->{$p}[0] + $w->{brick}{$q} / 60;
            ($b, $c, $v) = (\%q, $p, $cost) if !defined $v || $cost < $v;
        }
        return ('defend') unless $b;
        return ('break', %$b) if $far->{$c}[0] <= $w->speed($s);
        ($k, $n) = ($c, $far->{$c}[0]);
    }
    return ('defend') unless $k && $n;
    if ($s->{fl}{fly}) {
        my $r = $w->reach($s);
        my ($x, $y) = split /,/, $k;
        my $d = sub ($c) { my ($p, $q) = split /,/, $c; max(abs($p - $x), abs($q - $y)) };
        ($k) = sort { $d->($a) <=> $d->($b) || $a cmp $b } grep { $r->{$_}[0] } keys %$r;
        return ('defend') unless $k;
    } else { my $spd = $w->speed($s); $k = $far->{$k}[1] while $far->{$k}[0] > $spd }
    my ($x, $y) = split /,/, $k;
    return ('move', x => $x, y => $y);
}
sub ai_cast ($w) {    # a sensible spell for the lord, or nothing
    return if $w->{cast};
    my $h = $w->{h};
    my ($best, $ab, $tgt) = (0);
    for my $a1 (grep { $_->[2] <= $h->{fp} } $w->spells) {
        my $e = $a1->[4];
        if ($e->{mul}) {
            my $p = $w->spell_power($a1);
            my @v = map { [worth($_) * min(1, $p / total($_)), $_] } $w->all(1) or next;
            my ($top) = sort { $b->[0] <=> $a->[0] } @v;
            my $v = $a1->[3] eq 'all' ? sum0(map { $_->[0] } @v) : $top->[0];
            $v /= 1 + $a1->[2] / 40;
            ($best, $ab, $tgt) = ($v, $a1, $top->[1]) if $v > $best;
        }
        elsif ($e->{heal} && (my $s = $w->_worst(0))) { my $v = worth($s) * min($s->{start} * $s->{mhp} - total($s), $e->{heal} * $w->{d}{power} * 6) / total($s); ($best, $ab, $tgt) = ($v, $a1, undef) if $v > $best }
        elsif ($e->{self} && $w->{round} == 2) { my $v = .06 * sum0(map { worth($_) } $w->all(0)); ($best, $ab, $tgt) = ($v, $a1, undef) if $v > $best }
    }
    return $ab ? $w->cast($ab, $tgt) : 0;
}
sub ai_turn ($w) {    # one turn by nobody; false when the battle is over
    my $s = $w->ready or return 0;
    if (!$s->{side}) { $w->ai_cast; $s = $w->ready or return 0; return 1 if $s->{side} }
    my ($what, %o) = $w->ai($s);
    $w->act($what, %o) || $w->act('defend');
    return 1;
}
sub autoplay ($w) { 1 while $w->ai_turn; $w->over }
# How a battle would probably go: (chance of winning, share of the army lost), from quiet rehearsals.
sub forecast ($n, %o) {
    my ($win, $loss) = (0, 0);
    for (1 .. $n) {
        my $w = __PACKAGE__->new(%o, h => { %{ $o{h} } });
        my $had = sum0(map { worth($_) } $w->all(0)) or return (0, 1);
        $win++ if $w->autoplay eq 'won';
        $loss += 1 - sum0(map { worth($_) } $w->all(0)) / $had;
    }
    return ($win / $n, max(0, $loss / $n));
}
# Afterwards: { lost => { key => n }, saved => { key => n }, foes => [how many of each kind are left], slain }
sub finish ($w) {
    my %r = (lost => {}, saved => {}, slain => 0, left => {});
    my $save = $w->{tent} && $w->over ne 'lost' ? $ENGINE{tent}[3][ $w->{tent} - 1 ][1] / 100 : 0;
    for my $s (@{ $w->{st} }) {
        my $gone = max(0, $s->{start} - $s->{n});
        if ($s->{side}) { $r{slain} += $gone; $r{left}{ substr $s->{key}, 1 } += $s->{n}; next }
        next unless $gone;
        my $back = int($gone * $save + rand);
        $back = min($gone, $back);
        $r{saved}{ $s->{key} } = $back if $back;
        $r{lost}{ $s->{key} } = $gone - $back if $gone > $back;
    }
    return \%r;
}
1;
