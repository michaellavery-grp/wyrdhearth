package Wyrdhearth::Game;    # the rest of the Game class: rival lords, who want what you want
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use List::Util qw(max min first shuffle sum0);
use POSIX qw(ceil);
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules;
use Wyrdhearth::Battle;
use Wyrdhearth::World;
use Wyrdhearth::War qw(army_size army_strength host_strength lord_host);

# From level 9 four rival lords share the map. Each is a record in $S->{lords}, at place {i}:
#   name, race, cls, lvl, col, x, y, str (the army with them, as in host_strength), gold, bag => [items],
#   hold => { name, site, l => 1-3, guard => strength of those at home }, goal => { k, x, y, path, ... },
#   t => hours to spend, wait => steps to sit still, regard => -100..100, truce => day, vassal, gone => day
#   the seat is filled again, duel, fray, been => { site => day }.
# $S->{lw} = { since => day, calm => no lord marches on the hero before this day }. $S->{siege} is the place
# of a lord who stands at the gate. $S->{news} holds messages for the next quiet moment.
# How they choose was inspired by the kings of Curse of War (Alexey Nikolaev): everything on the map has a
# value, each lord weighs it differently, and the weaker the fit the less often it is done.
our ($LORDS, $STRIDE) = (4, 3);    # how many, and hours for one step

sub lords ($g) { grep { !$_->{gone} } @{ $g->{S}{lords} || [] } }
sub lord_at ($g, $x, $y) { first { $_->{x} == $x && $_->{y} == $y } $g->lords }
sub lord_home ($l) { $l->{hold} && $l->{x} == $l->{hold}{x} && $l->{y} == $l->{hold}{y} }
sub lord_land ($g, $l) { realm_size($g->{S}{w}, $l->{i} + 1) }
sub at_war ($g, $l) { !$l->{vassal} && $l->{regard} < 25 && ($l->{truce} || 0) <= $g->{S}{day} }
sub news ($g, $title, @t) { push @{ $g->{S}{news} }, [$title, @t] }
sub _far ($p, $q) { max(abs($p->{x} - $q->{x}), abs($p->{y} - $q->{y})) }
sub about ($n) { $n < 100 ? int($n / 10 + .5) * 10 : int($n / 50 + .5) * 50 }
sub lord_seen ($g, $l) {    # does the hero know where they are?
    my $S = $g->{S};
    return 1 if $l->{vassal} || ($l->{goal} && $l->{goal}{k} eq 'hero') || ($S->{siege} // -1) == $l->{i};
    return 0 unless known_at($S->{w}, $l->{x}, $l->{y});
    my $k = $g->h->{hold};
    return _far($l, $S) <= 9 || tamed_at($S->{w}, $l->{x}, $l->{y}) || ($k && _far($l, $k) <= 10) ? 1 : 0;
}
# How strong a lord can become: with time, with walls, and with whatever the hero has become meanwhile.
sub lord_cap ($g, $l) {
    my ($h, $S) = ($g->h, $g->{S});
    my $mine = army_strength($h, $h->{army}) + army_strength($h, ($h->{hold} || {})->{army});
    my $base = min(7000, max(min($h->{hold} ? 3500 : 500, 350 * 1.01**($S->{day} - $S->{lw}{since})), .95 * $mine));
    return int(max(150, $base * ($l->{hold} ? .6 + .2 * $l->{hold}{l} : .55) * (.85 + .15 * $LORD{ $l->{cls} }{war})));
}

# ================================================================ arrival
sub _new_lord ($g, $i) {
    my ($h, $S) = ($g->h, $g->{S});
    my $w = $S->{w};
    my @old = grep { $_ && $_->{i} != $i } @{ $S->{lords} };
    my %cls = map { $_->{cls} => 1 } @old;
    my %b = map { $HOMELAND{ $_->{race} }{ $_->{cls} }[0] => 1 } @old;
    my %kind = map { $HOMELAND{ $_->{race} }{ $_->{cls} }[1] => 1 } @old;
    my ($mine, $style) = homeland($h);
    my ($race, $cls);
    for (1 .. 200) {    # a craft nobody else has, a country that is not the hero's, and land that looks like nobody else's
        ($race, $cls) = (pick(@RACES), pick(@CLASSES));
        my $home = $HOMELAND{$race}{$cls}[0];
        my $look = $HOMELAND{$race}{$cls}[1];
        last if !$cls{$cls} && ($_ > 150 || $look ne $style && !$kind{$look}) && ($_ > 100 || $home ne $mine) && ($_ > 50 || !$b{$home});
    }
    my ($s, $by) = (rnd_name(), pick(@{ $LORD{$cls}{by} }));
    my %used = map { $_->{col} => 1 } @old;
    my $own = $HEART{ (homeland($h))[1] }{land}[1];
    my $col = first { !$used{$_} && $_ ne $own } @LORD_COL;
    my @t = grep { $_->{t} eq 'T' && _far($_, $S) > 6 } @{ $w->{sites} };
    my $at = pick(@t ? @t : { x => $w->{start}[0], y => $w->{start}[1] });
    my $l = { i => $i, name => "$s $by", short => $s, race => $race, cls => $cls, col => $col || 'pink', lvl => clamp($h->{lvl} - 1 + int rand 3, 8, 20), x => $at->{x}, y => $at->{y}, str => 150, gold => 200 + int rand 300,
        bag => [make_item($h->{lvl}, 2 + int rand 2, hero => $h)], t => 0, regard => int(rand 21) - 10 + ($race eq $h->{race} ? 15 : 0) + ($cls eq $h->{cls} ? 15 : 0) - ("$cls $h->{cls}" =~ /necromancer/ && "$cls $h->{cls}" =~ /paladin|cleric/ ? 30 : 0) };
    $S->{lords}[$i] = $l;
    $l->{str} = int($g->lord_cap($l) * .8);
    return $l;
}
sub lord_title ($l) { "$RACE{ $l->{race} }{n} " . lc $CLASS{ $l->{cls} }{n} }
sub lords_daily ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    return if $h->{lvl} < $CALLING_LEVEL;
    my $w = $S->{w};
    if (!$S->{lw}) {
        $S->{lw} = { since => $S->{day}, calm => $S->{day} + 14 };
        $g->_new_lord($_) for 0 .. $LORDS - 1;
        $g->news('You are not the only one', 'Word comes up the road with every pedlar. Others have been called, as you were, and they too mean to have a land and a hold and a name.', '', (map { ["$_->{name}, " . lord_title($_), $_->{col}] } $g->lords), '', 'You will meet them (L on the map). Talk, fight, or leave them be, but they will not wait for you. Press L to see how everyone stands.');
        return;
    }
    if ($h->{hold} && !$S->{lw}{hold}++) { $S->{lw}{calm} = max($S->{lw}{calm}, $S->{day} + 14) }
    for my $l (@{ $S->{lords} }) {
        if ($l->{gone}) {
            next if $S->{day} < $l->{gone};
            my $n = $g->_new_lord($l->{i});
            $g->log("A new name on the road: $n->{name}, " . lord_title($n) . '.', $n->{col});
            next;
        }
        my $cap = $g->lord_cap($l);
        my $k = $l->{hold};
        $l->{lvl} = clamp(max($l->{lvl}, $h->{lvl} - 1), 8, 20);
        $l->{gold} += 6 + ($k ? 10 * $k->{l} + int($g->lord_land($l) / 8) : 0);
        $l->{gold} = min($l->{gold}, 1000 + 800 * ($k ? $k->{l} : 0));    # the rest goes on soldiers and feasts
        $l->{str} = min(max($cap, $l->{str}), int($l->{str} + 5 + $cap * (lord_home($l) ? .09 : $k ? .02 : .03)));
        $k->{guard} = min(max($k->{guard}, int($cap * (.3 + .2 * $k->{l}))), int($k->{guard} + $cap * .05)) if $k;
        $l->{regard}++ if !$l->{vassal} && $l->{regard} < -10 && $S->{day} % 4 == 0;
        $g->_levy($l) if $l->{vassal} && ($S->{day} - $l->{vassal}) % 7 == 0;
    }
}
sub _levy ($g, $l) {    # what a sworn lord owes, once a week
    my $h = $g->h;
    my $k = $h->{hold};
    my $gold = 40 + 60 * ($l->{hold} ? $l->{hold}{l} : 0) + int($g->lord_land($l) / 4);
    if ($k) { $k->{coffer} += $gold } else { $h->{gold} += $gold }
    my $n = $k ? 4 + 3 * ($l->{hold} ? $l->{hold}{l} : 0) : 0;
    if ($n) { $g->war_state; $k->{army}{t1} += $n }
    $g->log("$l->{short} sends $gold gold" . ($n ? ' and ' . plural($n, Wyrdhearth::War::unit($h, 't1')->{one}, Wyrdhearth::War::unit($h, 't1')->{many}) . " to $k->{name}." : '.'), $l->{col});
}

# ================================================================ what they do all day
sub lords_move ($g, $hours) {
    my $S = $g->{S};
    return unless $S->{lords};
    for my $l ($g->lords) {
        $l->{t} += $hours;
        while ($l->{t} >= $STRIDE) { $l->{t} -= $STRIDE; last if $l->{gone}; $g->_lord_step($l) }
    }
}
sub _lord_step ($g, $l) {
    my $S = $g->{S};
    return if ($S->{siege} // -1) == $l->{i};
    if ($l->{wait}) { $l->{wait}--; return }
    $g->_lord_plan($l) if !$l->{goal};
    my $go = $l->{goal} or return;
    if (@{ $go->{path} }) {
        my ($x, $y) = split /,/, shift @{ $go->{path} };
        @$l{qw(x y)} = ($x, $y);
        $g->_fray($l);
    }
    $g->_lord_there($l) if $l->{goal} && $l->{goal} == $go && !@{ $go->{path} };
}
# Everything worth doing, each with a value: [value, goal]. War is judged by strength, and not always well.
sub _wishes ($g, $l) {
    my ($h, $S) = ($g->h, $g->{S});
    my ($w, $T) = ($S->{w}, $LORD{ $l->{cls} });
    my $k = $l->{hold};
    my $me = $l->{str} * (1 + $T->{eye} * (rand(2) - 1));
    my @others = grep { $_ != $l } $g->lords;
    # Worth less the farther it is, from here and from home, and in somebody else's company: or they all go everywhere together.
    my $near = sub ($p, $v) {
        $v /= 1 + _far($l, $p) / 14;
        $v /= 1 + (_far($k, $p) / 22)**2 if $k;
        $v *= .6 for grep { _far($_, $p) < 8 } @others;
        return $v;
    };
    my %taken = map { $_->{goal} && defined $_->{goal}{site} ? ($_->{goal}{site} => 1) : () } @others;    # first come, first served
    my $picked = sub ($i) { grep { ($_->{been}{$i} // -99) > $S->{day} - 14 } @others };    # nothing left down there yet
    my @o;
    my $cap = $g->lord_cap($l);
    if (!$k) { my $at = $g->_homestead($l); push @o, [90, { k => 'settle', %$at }] if $at && $l->{gold} >= 250 }
    else {
        my $need = (0, 900, 2400)[ $k->{l} ];
        push @o, [$near->($k, $l->{str} < .4 * $cap ? 90 : 14), { k => 'home', x => $k->{x}, y => $k->{y} }] unless lord_home($l) && $l->{str} >= .8 * $cap;
        push @o, [70, { k => 'home', x => $k->{x}, y => $k->{y} }] if $need && $l->{gold} >= $need;
        my $size = $g->lord_land($l);
        for (1 .. 8) {    # a new stretch of border
            my ($x, $y) = ($k->{x} - 14 + int rand 29, $k->{y} - 9 + int rand 19);
            next if $x < 3 || $y < 3 || $x > $W - 4 || $y > $H - 4 || tile($w, $x, $y) eq '~' || site_at($w, $x, $y) || tamed_at($w, $x, $y) || realm_at($w, $x, $y);
            next if grep { $_->{hold} && _far($_->{hold}, { x => $x, y => $y }) < 7 } @others;
            push @o, [$near->({ x => $x, y => $y }, 34 * $T->{land} * 200 / (200 + $size)), { k => 'claim', x => $x, y => $y }];
        }
    }
    return @o if $l->{str} < .4 * $cap && $k;    # lick your wounds first
    my %busy = map { defined $_->{site} ? ($_->{site} => 1) : () } @{ $S->{quests} };
    $busy{ $S->{dun}{site} } = 1 if $S->{dun};
    for my $i (0 .. $#{ $w->{sites} }) {
        my $s = $w->{sites}[$i];
        next if $s->{done};
        if ($s->{t} eq 'D' && $s->{lv} <= $l->{lvl} + 1 && !$busy{$i} && !$taken{$i} && !$picked->($i) && ($l->{been}{$i} // -99) < $S->{day} - 25) { push @o, [$near->($s, (12 + 1.6 * $s->{lv}) * $T->{gold}), { k => 'delve', x => $s->{x}, y => $s->{y}, site => $i }] }
        elsif ($s->{t} eq 'T' && ($l->{been}{$i} // -99) < $S->{day} - 12) { push @o, [$near->($s, 16), { k => 'trade', x => $s->{x}, y => $s->{y}, site => $i }] }
        elsif ($s->{t} eq 'X' && !$taken{$i} && $s->{host} && $s->{till} < $S->{day} + 8 && $me > $T->{nerve} * 1.2 * host_strength($s->{host})) { push @o, [$near->($s, 22 * $T->{war}), { k => 'host', x => $s->{x}, y => $s->{y}, site => $i }] }
    }
    for my $o (grep { $_ != $l && $_->{hold} && !($_->{vassal} && $l->{vassal}) } $g->lords) {
        my $d = ($o->{hold}{guard} + (lord_home($o) ? $o->{str} : 0)) * (1 + .1 * $o->{hold}{l});
        push @o, [$near->($o->{hold}, (16 + 10 * $o->{hold}{l}) * $T->{war}), { k => 'storm', x => $o->{hold}{x}, y => $o->{hold}{y}, who => $o->{i} }] if $me > $T->{nerve} * 1.15 * $d && ($o->{hold}{hit} // -99) < $S->{day} - 12;
    }
    if ((my $hk = $h->{hold}) && $S->{day} >= $S->{lw}{calm} && $g->at_war($l) && !grep { $_->{goal} && $_->{goal}{k} eq 'hero' } $g->lords) {
        push @o, [$near->($hk, 60 * $T->{war} * (1 - $l->{regard} / 80)), { k => 'hero', x => $hk->{x}, y => $hk->{y} }] if $me > .8 * $T->{nerve} * $g->home_strength;    # bold, where you are concerned
    }
    return @o;
}
sub home_strength ($g) { my $h = $g->h; army_strength($h, $h->{hold}{army}) + 5 * hold_defence($h) }    # your hold without you
sub _lord_plan ($g, $l) {
    my $w = $g->{S}{w};
    $_->[0] *= .65 + rand .7 for my @o = $g->_wishes($l);
    @o = sort { $b->[0] <=> $a->[0] } @o;
    for my $c (@o[0 .. min(3, $#o)]) {
        my $go = $c->[1];
        my @p;
        if ($l->{x} != $go->{x} || $l->{y} != $go->{y}) {
            my $goal = sub ($x, $y) { $x == $go->{x} && $y == $go->{y} };
            my $p = bfs_path($l->{x}, $l->{y}, $goal, sub ($x, $y) { my $i = $w->{at}{"$x,$y"}; substr($w->{map}[$y], $x, 1) ne '~' && (!defined $i || $w->{sites}[$i]{done}) }, $W, $H) or next;
            @p = map { join ',', @$_ } @$p;
        }
        $go->{path} = \@p;
        $l->{goal} = $go;
        if ($go->{k} eq 'hero') {
            my $n = ceil(@p * $STRIDE / 24);
            my $k = $g->h->{hold};
            $g->log("$l->{name} is marching on $k->{name}, strength about " . about($l->{str}) . '!', 'red');
            $g->news('Banners on the road', ["$l->{name} is marching on $k->{name}.", 'red'], '', 'Strength about ' . about($l->{str}) . '. Yours at home is ' . $g->home_strength . ', walls and garrison included.', '', "They will be there in about " . plural($n, 'day') . '. Meet them on the road (L shows where they are), be at home to stand on the walls yourself, or trust those who are there.');
        }
        return;
    }
    $l->{wait} = 8;    # a day of doing nothing in particular
}
sub _homestead ($g, $l) {    # open ground in their own kind of country, out of everybody's way
    my $S = $g->{S};
    my $w = $S->{w};
    my $b = $HOMELAND{ $l->{race} }{ $l->{cls} }[0];
    my $k = $g->h->{hold} || (defined(($g->h->{found} || {})->{site}) ? $w->{sites}[ $g->h->{found}{site} ] : undef);
    my @keep = ((map { $_->{hold} || ($_->{goal} && $_->{goal}{k} eq 'settle' ? $_->{goal} : ()) } grep { $_ != $l } $g->lords), ($k || ()));
    my ($best, $v);
    for my $try (1 .. 300) {
        my ($x, $y) = (4 + int rand $W - 8, 4 + int rand $H - 8);
        my $c = biome_at($w, $x, $y);
        next if $c =~ /^(?:sea|road|blight)$/ || site_at($w, $x, $y) || tamed_at($w, $x, $y) || realm_at($w, $x, $y) || ($x == $S->{x} && $y == $S->{y});
        my $p = { x => $x, y => $y };
        my $d = min(40, map { _far($p, $_) } @keep);
        next if $d < 11;
        my $q = ($c eq $b ? 30 : 0) + min(18, $d) - _far($l, $p) / 6;
        ($best, $v) = ($p, $q) if !defined $v || $q > $v;
    }
    return $best;
}
# Two forces meet and nobody is watching. Returns (first side wins, share lost by the first, by the second).
sub clash ($mine, $its) {
    my $r = max(1, $mine) * (.85 + rand .35) / max(1, $its);
    my $won = $r > 1 ? 1 : 0;
    my $q = $won ? $r : 1 / $r;
    my ($win, $lose) = (min(.75, .55 / $q**1.5), .5 + rand .3);
    return $won ? (1, $win, $lose) : (0, $lose, $win);
}
sub _fray ($g, $l) {    # two lords on the same stretch of road
    my $S = $g->{S};
    for my $o (grep { $_ != $l && _far($_, $l) < 2 && !lord_home($_) } $g->lords) {
        next if ($l->{vassal} && $o->{vassal}) || ($l->{fray} // -9) > $S->{day} - 8 || ($o->{fray} // -9) > $S->{day} - 8;
        $l->{fray} = $o->{fray} = $S->{day};
        next unless chance(35 * $LORD{ $l->{cls} }{war}) && $l->{str} > $LORD{ $l->{cls} }{nerve} * $o->{str};
        my ($won, $p, $q) = clash($l->{str}, $o->{str});
        my ($a1, $b1) = $won ? ($l, $o) : ($o, $l);
        $_->[0]{str} = max(40, int($_->[0]{str} * (1 - $_->[1]))) for [$l, $p], [$o, $q];
        my $gold = int($b1->{gold} / 2); $a1->{gold} += $gold; $b1->{gold} -= $gold;
        push @{ $a1->{bag} }, splice @{ $b1->{bag} }, 0, 1;
        $g->_trim($a1);
        delete $_->{goal} for $b1;
        $g->log("$a1->{short} and $b1->{short} met on the road. $b1->{short} came off worse.", $a1->{col});
        return;
    }
}
sub _trim ($g, $l) { my @b = sort { item_value($b) <=> item_value($a) } @{ $l->{bag} }; while (@b > 4) { $l->{gold} += int(item_value(pop @b) * .3) } $l->{bag} = \@b }
sub _raze ($g, $l) {    # their hold is gone; the ground forgets them
    my $k = delete $l->{hold} or return;
    my $w = $g->{S}{w};
    $g->_host_gone($w->{sites}[ $k->{site} ]);
    my $me = $l->{i} + 1;
    s/$me/0/g for @{ $w->{realm} || [] };
    delete $l->{goal};
}
sub _lord_there ($g, $l) {    # arrived
    my ($h, $S) = ($g->h, $g->{S});
    my $w = $S->{w};
    my $go = delete $l->{goal};
    my $me = $l->{i} + 1;
    my ($x, $y, $k) = @$go{qw(x y k)};
    if ($k eq 'settle') {
        return if site_at($w, $x, $y) || tamed_at($w, $x, $y) || ($S->{x} == $x && $S->{y} == $y) || $l->{gold} < 250 || grep { $_->{hold} && _far($_->{hold}, $go) < 9 } $g->lords;
        $l->{gold} -= 250;
        my %taken = map { $_->{n} => 1 } @{ $w->{sites} };
        my $n = rnd_name('town');
        for (1 .. 20) { last unless $taken{$n}; $n = rnd_name('town') }
        my $s = add_site($w, t => 'L', x => $x, y => $y, n => $n, lv => $l->{lvl}, lord => $l->{i}, col => $l->{col}, known => 1);
        $l->{hold} = { name => $n, x => $x, y => $y, site => $#{ $w->{sites} }, l => 1, guard => int($g->lord_cap($l) * .3), hit => $S->{day} + 8 };
        seize($w, $me, $x, $y, 4);
        reveal_around($w, $x, $y, 3);
        $l->{wait} = 8;
        $g->log("$l->{name} has raised a hold: $n, in $BIOME{ biome_at($w, $x, $y) }{n}. (M on the map)", $l->{col});
    }
    elsif ($k eq 'home') {
        my $hold = $l->{hold} or return;
        $l->{wait} = 8;
        my $cost = (0, 900, 2400)[ $hold->{l} ] || return;
        return if $l->{gold} < $cost;
        $l->{gold} -= $cost;
        $hold->{l}++;
        seize($w, $me, $hold->{x}, $hold->{y}, 4 + $hold->{l});
        $g->log("$hold->{name}, the hold of $l->{short}, has " . ($hold->{l} == 2 ? 'stone walls now.' : 'become a fortress.'), $l->{col});
    }
    elsif ($k eq 'claim') { return if site_at($w, $x, $y); seize($w, $me, $x, $y, 2 + int rand 2); $l->{gold} += 15; $l->{wait} = 3 }
    elsif ($k eq 'trade') { $l->{been}{ $go->{site} } = $S->{day}; $l->{gold} += 40; $l->{wait} = 5 }
    elsif ($k eq 'delve') {
        my $s = $w->{sites}[ $go->{site} ];
        return if $s->{done} || ($S->{dun} && $S->{dun}{site} == $go->{site}) || grep { defined $_->{site} && $_->{site} == $go->{site} } @{ $S->{quests} };
        $l->{been}{ $go->{site} } = $S->{day};
        $l->{wait} = 4;
        if (!chance(70 + 6 * ($l->{lvl} - $s->{lv}))) { $l->{str} = int($l->{str} * .75); $g->log("$l->{short} came out of $s->{n} faster than they went in.", $l->{col}) if $s->{known} && chance(35); return }
        $l->{gold} += 60 + 30 * $s->{lv};
        push @{ $l->{bag} }, make_item($s->{lv}, max(2, roll_rarity($s->{lv}, 30)), hero => $h);
        $g->_trim($l);
        if (grep({ $_->{t} eq 'D' && !$_->{done} } @{ $w->{sites} }) > 7) {    # for good, as long as there are plenty left
            $s->{done} = 1;
            seize($w, $me, $x, $y, 2);
            $g->log("$l->{name} has emptied $s->{n}, and carries off what was in it.", $l->{col}) if $s->{known};
        }
    }
    elsif ($k eq 'host') {
        my $s = $w->{sites}[ $go->{site} ];
        return if $s->{done} || !$s->{host};
        my ($won, $p) = clash($l->{str}, host_strength($s->{host}));
        $l->{str} = max(40, int($l->{str} * (1 - $p)));
        if (!$won) { $g->log("$s->{host}{n} threw back $l->{short}.", 'orange'); return }
        $l->{gold} += int(host_strength($s->{host}) * .4);
        $g->log("$l->{name} has scattered $s->{host}{n}.", $l->{col});
        $g->_host_gone($s);
        seize($w, $me, $x, $y, 3);
    }
    elsif ($k eq 'storm') { $g->_storm($l, $S->{lords}[ $go->{who} ], $x, $y) }
    elsif ($k eq 'hero') {
        my $hk = $h->{hold} or return;
        return if !$g->at_war($l);
        $S->{lw}{calm} = $S->{day} + 14 + int rand 8;
        if (!$S->{dun} && $S->{x} == $hk->{x} && $S->{y} == $hk->{y}) { $S->{siege} = $l->{i} } else { $g->_siege_away($l) }
    }
}
sub _storm ($g, $l, $o, $x, $y) {    # one lord at the walls of another
    my $S = $g->{S};
    my $k = $o->{hold};
    return if $o->{gone} || !$k || $k->{x} != $x || $k->{y} != $y;
    return if $S->{x} == $x && $S->{y} == $y;    # you are staying there: not now
    my $in = lord_home($o);
    $k->{hit} = $S->{day};
    my ($won, $p, $q) = clash($l->{str}, ($k->{guard} + ($in ? $o->{str} : 0)) * (1 + .1 * $k->{l}));
    $l->{str} = max(40, int($l->{str} * (1 - $p)));
    $k->{guard} = int($k->{guard} * (1 - $q));
    $o->{str} = max(40, int($o->{str} * (1 - $q))) if $in;
    if (!$won) { return $g->log("$l->{name} broke on the walls of $k->{name}.", $o->{col}) }
    my $gold = int($o->{gold} * .6); $o->{gold} -= $gold; $l->{gold} += $gold;
    $g->_cry_for_help($l, $o) if $o->{vassal};
    if (--$k->{l} < 1) { my $n = $k->{name}; $g->_raze($o); $g->log("$l->{name} has burned $n to the ground. $o->{short} is on the road with whoever is left.", $l->{col}) }
    else { $g->log("$l->{name} has sacked $k->{name}. $o->{short} is counting the walls that are left.", $l->{col}) }
    seize($S->{w}, $l->{i} + 1, $x, $y, 3) unless $o->{hold};
    seize($S->{w}, $l->{i} + 1, $x + (chance(50) ? 7 : -7), $y, 3) if $o->{hold};
}
sub _cry_for_help ($g, $l, $o) { $g->news('A sworn lord in trouble', "$l->{name} has fallen upon $o->{name}, who is sworn to you. They will be asking what that oath was for.") }

# ================================================================ your own walls
sub at_home ($g) { my ($S, $k) = ($g->{S}, $g->h->{hold}); $k && !$S->{dun} && $S->{x} == $k->{x} && $S->{y} == $k->{y} }
sub siege_due ($g) {    # someone is at the gate
    my $S = $g->{S};
    defined $S->{siege} or return;
    my $l = $S->{lords}[ $S->{siege} ];
    if (!$g->h->{hold} || $l->{gone} || $l->{vassal}) { delete $S->{siege}; return }
    if ($g->at_home) { $g->_siege_here($l) } else { delete $S->{siege}; $g->_siege_away($l) }
}
sub _part ($a1, $p) { for (keys %{ $a1 || {} }) { $a1->{$_} -= int($a1->{$_} * $p + rand); delete $a1->{$_} if $a1->{$_} < 1 } }
sub _siege_away ($g, $l) {    # those at home manage by themselves
    my ($h, $S) = ($g->h, $g->{S});
    my $k = $h->{hold};
    my ($mine, $its) = ($g->home_strength, $l->{str});
    my ($won, $p, $q) = clash($mine, $its);
    _part($k->{army}, $p);
    $l->{str} = max(40, int($its * (1 - $q)));
    $k->{raids}++;
    $l->{regard} = max(-100, $l->{regard} - 10);
    if ($won) {
        my $n = int(60 + $its * .5);
        $k->{coffer} += $n;
        $g->log("$l->{name} broke on the walls of $k->{name}. $n gold of spoils.", 'lime');
        $g->news("$k->{name} holds", ["$l->{name} came with about " . about($its) . ' against ' . about($mine) . ', and went away again with less.', 'lime'], '', "$n gold of spoils are in the coffer.");
    }
    else { $g->_sacked($l, "about " . about($its) . ' against ' . about($mine)) }
    delete $l->{goal};
}
sub _sacked ($g, $l, $how) {
    my ($h, $S) = ($g->h, $g->{S});
    my $k = $h->{hold};
    my $gold = int($k->{coffer} * .6);
    $k->{coffer} -= $gold; $l->{gold} += $gold;
    my @r = grep { ($k->{rooms}{$_} || 0) > 0 } @ROOMS;
    my $r = @r ? pick(@r) : undef;
    $k->{rooms}{$r}-- if $r;
    my $lost = int($k->{garrison} * .3 + rand); $k->{garrison} -= min($lost, $k->{garrison});
    my ($dx, $dy) = map { $_ <=> 0 } $l->{hold} ? ($l->{hold}{x} - $k->{x}, $l->{hold}{y} - $k->{y}) : (1, 0);
    my $n = seize($S->{w}, $l->{i} + 1, $k->{x} + 9 * $dx, $k->{y} + 5 * $dy, 3, 1);
    $g->log("$l->{name} has sacked $k->{name}! $gold gold lost.", 'red');
    $g->news("$k->{name} is sacked", ["$l->{name} got in, $how.", 'red'], '', "They took $gold gold from the coffer" . ($r ? ', and knocked down part of the ' . lc($ROOM{$r}[0]) . " (now level $k->{rooms}{$r})" : '') . '. Your stash was too well hidden.', $n ? 'Some of your border land flies their colours now. Break them in the field, and it will be yours again.' : (), '', 'They will not be back for two weeks at least.');
}
sub _siege_here ($g, $l) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $k = $h->{hold};
    $g->war_state;
    my $host = $g->_host_of($l, $l->{str});
    my $wl = $k->{rooms}{walls} || 0;
    my %all = map { $_ => ($h->{army}{$_} || 0) + ($k->{army}{$_} || 0) } @UNITS;
    my $can = army_size(\%all) || ($h->{ret} && $h->{ret}{n} > 0);
    my $toll = max(50, int($l->{str} * .5));
    $ui->clear;
    my ($i) = $ui->menu(must => 1, title => "$l->{name} is at the gate", text => pick(@{ $LORD{ $l->{cls} }{scorn} }), items => [
        { t => 'To the walls!', c => 'red', off => !$can, d => sub { [host_lines($host), '', $wl ? "Your walls (level $wl) must be broken first, and spare your side " . 6 * $wl . '% of the harm.' : 'You have no walls to stand behind.', $can ? $g->_odds(army => \%all, host => $host, walls => $wl) : ['There is nobody to fight beside you.', 'red']] } },
        { t => "Pay them $toll gold to go", off => $h->{gold} < $toll, d => ["You have $h->{gold}. They will keep the peace for ten days. They will also remember that it worked."] },
        { t => 'Bar the door and hope', d => ['Your captains will do what they can. You will be under the stairs, coordinating.'] }]);
    delete $S->{siege};
    if ($i == 1) { $h->{gold} -= $toll; $l->{gold} += $toll; $l->{truce} = $S->{day} + 10; $g->log("$l->{short} counts it twice, and goes.", 'orange'); $g->store; return }
    if ($i == 2) { $g->_siege_away($l); $g->store; return }
    $k->{raids}++;
    my ($end, $r) = $g->battle($k->{army}, $host, home => $h->{army}, walls => $wl);
    $g->_left($l, $host, $r);
    if ($end eq 'won') { $g->_broken($l, $host) } else { $g->_sacked($l, 'over your own body, nearly') }
    delete $l->{goal};
    $g->store;
}
sub _host_of ($g, $l, $s, $own = 1) { my $host = lord_host({ (map { $_ => $l->{$_} } qw(name race cls lvl)), name => $l->{short}, up => $l->{hold} && $l->{hold}{l} > 2 ? 1 : 0 }, $s, $own); $host->{ground} = biome_at($g->{S}{w}, $l->{x}, $l->{y}); $host }
sub _left ($g, $l, $host, $r) { $_->[1] = $r->{left}{ $_->[0] } || 0 for @{ $host->{units} }; $l->{str} = max(40, host_strength($host)) }

# ================================================================ meeting them
# After you have beaten a lord in the field, or before your own gate.
sub _broken ($g, $l, $host) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    delete $l->{goal};
    $l->{truce} = 0;
    my $gold = 100 + 25 * $l->{lvl} + int($l->{gold} * .5);
    $l->{gold} = int($l->{gold} * .5);
    $h->{gold} += $gold;
    win_ground($g, $l->{x}, $l->{y}, 3);
    my $p = clamp(30 + 6 * mod(derive($h)->{pre}) + 15 * min(3, $l->{beaten} || 0) + ($l->{hold} ? 0 : 20), 10, 90);
    $l->{beaten}++;
    my $it = $l->{bag}[0];
    $ui->clear;
    my ($i) = $ui->menu(must => 1, title => "$l->{name} is beaten", text => "They stand in the mud with an empty scabbard, looking at you. $gold gold from their war chest is yours. What else?", items => [
        { t => $it ? 'Their finest thing' : 'Another purse, then', d => $it ? [[$it->{n}, $RARITY[ $it->{r} ][1] || 'white'], item_lines($it)] : [(50 + 15 * $l->{lvl}) . ' gold.'] },
        { t => "Their oath  [Presence, $p%]", d => ['A sworn lord never fights you again, sends gold and soldiers every week, and can be called on by nobody else. If they refuse, they go free, and you have nothing more to show for it.', '', ['Easier each time you beat them, and if they have no hold.', 'ice']] }]);
    if (!$i) {
        if ($it) { shift @{ $l->{bag} }; $g->loot($it) } else { $h->{gold} += 50 + 15 * $l->{lvl} }
        $l->{regard} = max(-100, $l->{regard} - 15);
        $l->{truce} = $S->{day} + 8;
    }
    elsif (chance($p)) { $g->_swear($l) }
    else { $ui->say('No', [$l->{cls} eq 'rogue' ? '"I would only break it," they say, almost kindly.' : '"Ask me when I am dead," they say, and walk off, straight-backed, through your whole army.']); $l->{truce} = $S->{day} + 8 }
    $g->log("You have beaten $l->{name} in the field: +$gold gold.", 'lime');
    $g->xp(int(xp_need($h->{lvl}) * .3));
    $g->store;
}
sub _swear ($g, $l) {
    my ($S, $ui) = ($g->{S}, $g->ui);
    @$l{qw(vassal regard)} = ($S->{day}, 60);
    delete $l->{goal};
    $ui->say('An oath', ["$l->{name} kneels, which takes a while, in armour; and says the words, which do not take long.", '', ["$l->{name} is sworn to you.", 'yellow'], 'Each week they send you gold, and soldiers for your hold. They will never march on you, and you can sleep under their roof.']);
    $g->log("$l->{name} is sworn to you.", 'yellow');
    $g->_high_lord;
}
sub _high_lord ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my $n = grep { $_->{vassal} } $g->lords;
    return if $n < 3 || $S->{ms}{high}++;
    $g->ui->say('High Lord', ['Three banners bow to yours. Nobody planned a ceremony, but one happens anyway: a chair is found, and carried up a hill, and you are made to sit in it while people who have fought you all year argue about the wine.', '', ['You are High Lord of the land.', 'yellow'], 'They have brought you something.']);
    $g->log('You are High Lord of the land.', 'yellow');
    $g->loot(random_unique($h, $h->{lvl} + 2));
}
sub _mood ($g, $l) {
    return ['Sworn to you', 'yellow'] if $l->{vassal};
    my $t = ($l->{truce} || 0) - $g->{S}{day};
    return ['Truce for ' . plural($t, 'day'), 'lime'] if $t > 0;
    my $r = $l->{regard};
    return $r >= 50 ? ['A friend', 'lime'] : $r >= 25 ? ['Friendly', 'lime'] : $r > -10 ? ['Wary of you', 'yellow'] : $r > -50 ? ['Hostile', 'orange'] : ['Hates you', 'red'];
}
sub lord_card ($g, $l, $seen = $g->lord_seen($l)) {
    my $k = $l->{hold};
    return ([$l->{name}, $l->{col}], ucfirst(lord_title($l)) . ", level $l->{lvl}", $LORD{ $l->{cls} }{is}, $g->_mood($l), '',
        ($seen ? 'Army: strength about ' . about($l->{str}) : ()), ($k ? "Hold: $k->{name}, " . ('a hall behind a fence', 'stone walls', 'a fortress')[ $k->{l} - 1 ] : 'No hold.'), 'Land: ' . $g->lord_land($l) . ' squares');
}
sub _doing ($g, $l) {
    return "Resting at $l->{hold}{name}." if lord_home($l) && !($l->{goal} && @{ $l->{goal}{path} });
    my $go = $l->{goal} or return 'Making camp.';
    my $s = defined $go->{site} ? $g->{S}{w}{sites}[ $go->{site} ] : undef;
    return { settle => 'Looking for a place to build.', home => 'On the way home.', claim => 'Widening their borders.', trade => 'On business in ' . ($s ? $s->{n} : 'town') . '.', delve => 'Off to plunder ' . ($s && $s->{known} ? $s->{n} : 'some hole in the ground') . '.', host => 'Hunting a war host.',
        storm => 'Marching on ' . (defined $go->{who} && $g->{S}{lords}[ $go->{who} ]{hold} ? $g->{S}{lords}[ $go->{who} ]{hold}{name} : 'somebody') . '.', hero => 'MARCHING ON YOUR HOLD!' }->{ $go->{k} };
}
sub meet ($g, $l, $rude = 0) {    # face to face on the road. rude: they came to you, and not to chat
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    $l->{met} = $S->{day};
    my $host;
    while (1) {
        my $mad = $g->at_war($l) && $l->{regard} <= -10;
        $host ||= $g->_host_of($l, $l->{str});
        my $can = army_size($h->{army}) || ($h->{ret} && $h->{ret}{n} > 0);
        my $toll = max(30, int(($l->{lvl} * 8 + $l->{str} * .1)));
        my @m = (['talk', { t => $l->{vassal} ? 'Talk' : 'Talk terms', d => [$g->lord_card($l, 1)] }]);
        push @m, ['duel', { t => 'Challenge them to single combat', off => ($l->{duel} // -99) > $S->{day} - 10, c => 'orange', d => ["One to one, against a $CLASS{ $l->{cls} }{n} of level $l->{lvl}. Nobody dies of it. Win, and you take the best thing they carry, and ten days of peace. Lose, and they take a fifth of your gold.", ($l->{duel} // -99) > $S->{day} - 10 ? ['Not again so soon.', 'orange'] : (), '', "Your health: $h->{hp}/" . derive($h)->{hp}] }],
            ['fight', { t => 'Give battle', off => !$can, c => 'red', d => sub { [host_lines($host), '', 'Your army: strength ' . army_strength($h, $h->{army}), $can ? $g->_odds(army => $h->{army}, host => $host) : ['You have nobody to fight with.', 'red'], !$g->at_war($l) ? ['You are at peace. This would not be forgotten.', 'orange'] : ()] } }] unless $l->{vassal};
        push @m, $rude ? ['toll', { t => "Pay their toll ($toll gold)", off => $h->{gold} < $toll }] : (), $rude ? ['slip', { t => 'Slip away  [Agility]', d => ['If they catch you it costs twice the toll.'] }] : ['leave', { t => 'Go on your way' }];
        $ui->clear;
        my ($i) = $ui->menu(title => $l->{name}, must => $rude, text => ($rude ? 'They have ridden out of their way to stand in yours. ' : '') . pick(@{ $LORD{ $l->{cls} }{ $mad ? 'scorn' : 'hail' } }), items => [map { $_->[1] } @m]);
        return if !defined $i || $m[$i][0] eq 'leave';
        my $a1 = $m[$i][0];
        if ($a1 eq 'talk') { $g->_parley($l); return if $rude && !$g->at_war($l); next }
        if ($a1 eq 'toll') { $h->{gold} -= $toll; $l->{gold} += $toll; $g->log("You pay $l->{short} $toll gold, and are waved through.", 'orange'); return }
        if ($a1 eq 'slip') {
            my ($ok) = check($h, 'agi', 2);
            if ($ok) { $g->log("By the time $l->{short} has finished the sentence, you are not there.", 'lime') }
            else { my $n = min($h->{gold}, 2 * $toll); $h->{gold} -= $n; $l->{gold} += $n; $g->log("They catch you by the bridge. It costs you $n gold.", 'red') }
            return;
        }
        if ($a1 eq 'duel') { $g->_duel($l); return }
        if (!$g->at_war($l)) { next unless $ui->confirm('Break the peace', "You and $l->{short} are at peace. Attack all the same?"); $l->{regard} = -60; $l->{truce} = 0; $_->{regard} -= 10 for grep { !$_->{vassal} && $_ != $l } $g->lords }
        my ($end, $r) = $g->battle($h->{army} || {}, $host);
        $l->{regard} = max(-100, $l->{regard} - 15);
        $g->_left($l, $host, $r);
        if ($end eq 'won') { $g->_broken($l, $host) } else { delete $l->{goal} if $l->{goal} && $l->{goal}{k} eq 'hero' && $l->{str} < $g->home_strength; $g->store }
        return;
    }
}
sub _parley ($g, $l) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $said = '';
    while (1) {
        my $gift = 50 + 20 * $h->{lvl};
        my $at_peace = !$g->at_war($l);
        my $dc = clamp(int(2 - $l->{regard} / 12), -4, 10);
        my $p = clamp((10 - $dc + mod(derive($h)->{pre}) + int($h->{lvl} / 4) + ($h->{race} eq 'halfling' ? 2 : 0)) * 5, 5, 95);
        my $tired = ($l->{asked} // -9) >= $S->{day} - 2;
        my @m = (['news', { t => 'Ask what they have seen', d => ['Lords get about. If they do not hate you, they may tell you of a place, or of one another.'] }]);
        push @m, ['gift', { t => "Make them a present ($gift gold)", off => $h->{gold} < $gift, d => ['It is remembered. Friends do not march on friends.', '', $g->_mood($l)] }],
            ['truce', { t => "Propose a truce  [Presence, $p%]", off => $at_peace || $tired, d => ['Twenty days in which neither of you marches on the other.', $tired ? ['They are tired of the subject. Try in a few days.', 'orange'] : ()] }] unless $l->{vassal};
        push @m, ['bye', { t => 'That is all' }];
        $ui->clear;
        my ($i) = $ui->menu(title => "Talking with $l->{short}", text => $said || ($l->{vassal} ? '"My lord."' : 'They listen, at any rate.'), items => [map { $_->[1] } @m]);
        return if !defined $i || $m[$i][0] eq 'bye';
        if ($m[$i][0] eq 'gift') { $h->{gold} -= $gift; $l->{gold} += $gift; $l->{regard} = min(80, $l->{regard} + 15); $said = '"Well," they say, weighing it. "That is civil."' }
        elsif ($m[$i][0] eq 'truce') {
            $l->{asked} = $S->{day};
            my ($ok) = check($h, 'pre', $dc);
            if ($ok) { $l->{truce} = $S->{day} + 20; $l->{regard} = min(80, $l->{regard} + 5); delete $l->{goal} if $l->{goal} && $l->{goal}{k} eq 'hero'; $said = '"Twenty days," they say, and spit in one hand, and hold it out.'; $g->log("Truce with $l->{name} until day $l->{truce}.", 'lime') }
            else { $said = '"No," they say. It is a complete sentence, and they leave it like that.' }
        }
        else {
            if ($l->{regard} < -30) { $said = '"I have seen you," they say. "It was enough."'; next }
            my @o = grep { $_ != $l } $g->lords;
            my $o = @o ? pick(@o) : undef;
            if (($l->{told} // -9) < $S->{day} - 5) { $l->{told} = $S->{day}; if (my $s = first { !$_->{known} && !$_->{done} } shuffle @{ $S->{w}{sites} }) { $s->{known} = 1; reveal_around($S->{w}, $s->{x}, $s->{y}, 3); $said = "\"There is a place called $s->{n}.\" They mark it on your map, upside down."; next } }
            $said = $o ? "\"$o->{short}? " . $g->_doing($o) =~ s/!$/, I hear./r . ' About ' . about($o->{str}) . ' strong, if you care."' : '"Quiet, lately. I do not like it."';
        }
    }
}
sub _duel ($g, $l) {    # one to one, and never to the death
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    $l->{duel} = $S->{day};
    my $how = { warrior => ['cleaves', 'phys'], paladin => ['smites', 'holy'], ranger => ['looses at', 'phys'], rogue => ['backstabs', 'phys'], mage => ['blasts', 'arcane'], cleric => ['rebukes', 'holy'], shaman => ['calls lightning on', 'storm'], necromancer => ['withers', 'shadow'] }->{ $l->{cls} };
    $g->{fighting} = 1;
    my $bt = Wyrdhearth::Fight::run($g, [Wyrdhearth::Battle::make_foe([$l->{short}, 1, 1, 'folk', [@$how, 1.3]], $l->{lvl}, boss => 2.2)], alone => 1);
    $g->{fighting} = 0;
    if ($bt->over eq 'won') {
        my $it = shift @{ $l->{bag} };
        $l->{regard} = min(80, $l->{regard} + 10);
        $l->{truce} = max($l->{truce} || 0, $S->{day} + 10);
        delete $l->{goal} if $l->{goal} && $l->{goal}{k} eq 'hero';
        my $gold = 50 + 15 * $l->{lvl};
        $h->{gold} += $gold;
        $ui->say('First blood', [ucfirst("$l->{short} sits in the road and laughs until it hurts, which is at once. \"All right,\" they say. \"All right. Ten days. And here.\""), '', ["$gold gold, and ten days of peace.", 'yellow']]);
        $g->log("You beat $l->{name} in single combat.", 'lime');
        $g->loot($it) if $it;
        $g->xp(int(xp_need($h->{lvl}) * .15));
    }
    else {
        my $n = int($h->{gold} * .2);
        $h->{gold} -= $n; $l->{gold} += $n;
        $h->{hp} = max(1, $h->{hp}, int(derive($h)->{hp} * .2));
        $l->{regard} = min(80, $l->{regard} + 5);
        $ui->say('Yield', ["$l->{short} helps you up, and helps themselves to $n gold. \"You were good on the left side,\" you are told."]);
        $g->log("$l->{name} beat you in single combat, and took $n gold.", 'orange');
    }
    $g->store;
}
# Their hold, seen from the road.
sub keep_visit ($g, $s) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $l = $S->{lords}[ $s->{lord} ];
    my $k = $l->{hold} or return $g->log('Nothing is left here.', 'grey');
    my $host;
    while (1) {
        my $in = lord_home($l);
        my $ok = !$g->at_war($l);
        $host ||= do { my $x = $g->_host_of($l, $k->{guard} + ($in ? $l->{str} : 0), $in); $x->{n} = "The defenders of $k->{name}"; $x->{ground} = biome_at($S->{w}, $k->{x}, $k->{y}); $x };
        my @m;
        push @m, ['rest', { t => 'Ask for a bed for the night', d => ['Clean sheets and a locked door. Heals everyone with you.'] }] if $ok;
        push @m, ['talk', { t => $in ? "Speak with $l->{short}" : 'Speak with the steward', off => !$in, d => [$g->lord_card($l, 1), $in ? () : ['', "$l->{short} is not at home."]] }];
        push @m, ['siege', { t => 'Lay siege', off => !army_size($h->{army}), c => 'red', d => sub { ["Walls of level $k->{l}, and behind them:", host_lines($host), '', 'Your army: strength ' . army_strength($h, $h->{army}), army_size($h->{army}) ? $g->_odds(army => $h->{army}, host => $host, fwalls => $k->{l}) : ['You need an army for this.', 'orange'], $ok ? ['You are at peace. This would not be forgotten.', 'orange'] : ()] } }] unless $l->{vassal};
        push @m, ['leave', { t => 'Leave' }];
        $ui->clear;
        my ($i) = $ui->menu(title => "$k->{name}, hold of $l->{name}", text => ('A long hall behind a new fence. The flag is bigger than the gate.', 'Stone walls, a proper gate, and somebody on it who has already seen you.', 'A fortress. The road goes up to it in four turns, and all four are watched.')[ $k->{l} - 1 ], items => [map { $_->[1] } @m]);
        return if !defined $i || $m[$i][0] eq 'leave';
        if ($m[$i][0] eq 'rest') { $g->pass($S->{hour} < 7 ? 7 - $S->{hour} : 31 - $S->{hour}, 0); party_rest($h); my $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)}; $g->log("You sleep well at $k->{name}.", 'lime'); $g->store; return if !$l->{hold}; undef $host; next }
        if ($m[$i][0] eq 'talk') { $g->_parley($l); next }
        if ($ok) { next unless $ui->confirm('Break the peace', "You and $l->{short} are at peace. Attack all the same?"); $l->{truce} = 0; $_->{regard} -= 10 for grep { !$_->{vassal} && $_ != $l } $g->lords }
        $l->{regard} = max(-100, min(-40, $l->{regard} - 30));
        $k->{hit} = $S->{day};
        my $had = max(1, host_strength($host));
        my ($end, $r) = $g->battle($h->{army}, $host, fwalls => $k->{l});
        $_->[1] = $r->{left}{ $_->[0] } || 0 for @{ $host->{units} };
        my $left = host_strength($host) / $had;
        $k->{guard} = int($k->{guard} * $left);
        $l->{str} = max(40, int($l->{str} * $left)) if $in;
        if ($end eq 'won') { $g->_taken($l) }
        $g->store;
        return;
    }
}
sub _taken ($g, $l) {    # their hold is in your hands
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $k = $l->{hold};
    my $gold = int(200 * $k->{l} + 30 * $l->{lvl} + $l->{gold});
    my ($n, $lv) = @$k{qw(name l)};
    $h->{gold} += $gold; $l->{gold} = 0;
    $ui->clear;
    my ($i) = $ui->menu(must => 1, title => "$n has fallen", text => "The gate is down and the yard is yours. In the strongroom: $gold gold. $l->{name} is brought to you, and waits.", items => [
        { t => 'Take their oath, and give it back', d => ["$l->{short} keeps $n, and holds it in your name. Every week you get gold and soldiers, and nobody from here ever marches on you."] },
        { t => 'Turn them out, and pull it down', d => ["You take everything they own, and all their land with it. $l->{short} leaves the country. In time somebody else will come.", '', (map { [$_->{n}, $RARITY[ $_->{r} ][1] || 'white'] } @{ $l->{bag} })] }]);
    $g->xp(int(xp_need($h->{lvl}) * .5));
    if (!$i) { $k->{guard} = max(60, $k->{guard}); $g->_swear($l); return }
    my $w = $S->{w};
    my $me = $l->{i} + 1;
    for my $y (0 .. $H - 1) { for my $x (0 .. $W - 1) { tame($w, $x, $y, 0) if realm_at($w, $x, $y) eq $me } }
    tame($w, $k->{x}, $k->{y}, 3 + $lv);
    $g->_raze($l);
    $l->{gone} = $S->{day} + 25 + int rand 15;
    $ui->say($n, ["By evening there is only a hill with a good view. $l->{name} looks back once, from the bend in the road.", '', ['Their land is yours.', 'yellow']]);
    $g->log("You have pulled down $n. $l->{name} is gone.", 'yellow');
    $g->loot($_) for @{ $l->{bag} };
    $l->{bag} = [];
}

# ================================================================ how everyone stands
sub lords_screen ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my @l = $g->lords;
    return $ui->say('The lords of the land', $h->{lvl} < $CALLING_LEVEL ? "Nobody of that sort has noticed you yet. They will, at level $CALLING_LEVEL." : 'Word has not reached you yet. Ask again tomorrow.') unless @l;
    my $mine = sum0(map { tr/1// } @{ $S->{w}{tame} || [] });
    my @row = ([$mine, { t => sprintf('%-27s %4d', 'You', $mine), c => 'lime', d => [[$h->{name}, 'lime'], ($h->{hold} ? 'Hold: ' . $h->{hold}{name} : 'No hold.'), "Land: $mine squares", 'Army with you: strength ' . army_strength($h, $h->{army}), ($h->{hold} ? 'Hold without you: ' . $g->home_strength : ()), ($S->{ms}{high} ? ['High Lord of the land', 'yellow'] : ())] }, undef]);
    for my $l (@l) {
        my $seen = $g->lord_seen($l);
        my $n = $g->lord_land($l);
        push @row, [$n, { t => sprintf('%-27s %4d%s', substr($l->{name}, 0, 27), $n, $l->{vassal} ? ' oath' : $l->{goal} && $l->{goal}{k} eq 'hero' ? ' !!!' : ''), c => $l->{col}, d => [$g->lord_card($l), '', $seen ? ($g->_doing($l), sprintf('%d steps from here.', _far($l, $S))) : ['Nobody knows where they are now.', 'grey'], $seen ? ['Enter: ride to meet them.', 'ice'] : $l->{hold} ? ["Enter: go to $l->{hold}{name}.", 'ice'] : ()] }, $l];
    }
    @row = sort { $b->[0] <=> $a->[0] } @row;
    my ($i) = $ui->menu(title => 'The lords of the land, by squares held', items => [map { $_->[1] } @row], nonum => 1);
    return unless defined $i;
    my $l = $row[$i][2] or return;
    return $g->log('First find your way out of here.', 'grey') if $S->{dun};
    $g->draw;
    if ($g->lord_seen($l) && !lord_home($l)) { $g->chase($l) } elsif ($l->{hold}) { $g->journey_to($l->{hold}{x}, $l->{hold}{y}, $l->{hold}{name}) }
}
sub chase ($g, $l) {    # they do not stand still
    my ($S, $w) = ($g->{S}, $g->{S}{w});
    return $g->meet($l) if $l->{x} == $S->{x} && $l->{y} == $S->{y};
    local $g->{journey} = 1;
    for (1 .. 80) {
        return $g->log("You have lost sight of $l->{short}.", 'grey') unless !$l->{gone} && $g->lord_seen($l);
        my ($tx, $ty) = @$l{qw(x y)};
        my $p = bfs_path($S->{x}, $S->{y}, sub ($x, $y) { $x == $tx && $y == $ty }, sub ($x, $y) { my $i = $w->{at}{"$x,$y"}; substr($w->{map}[$y], $x, 1) ne '~' && (!defined $i || $w->{sites}[$i]{done}) }, $W, $H) or return $g->log("You cannot see a way to $l->{short}.", 'grey');
        my ($x, $y) = @{ $p->[0] };
        my $stop = $g->step($x - $S->{x}, $y - $S->{y});
        return if $stop || $S->{dun} || $S->{x} != $x || $S->{y} != $y;
        if ($g->{pause}) { $g->draw; if ($g->ui->key(18) ne '') { return $g->log('You stop.', 'grey') } }
    }
}
1;
