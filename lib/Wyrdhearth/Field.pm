package Wyrdhearth::Field;
# The battlefield screen: the armies facing each other, then a Wyrdhearth::War drawn square by square.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use List::Util qw(max min first sum0);
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules;
use Wyrdhearth::War;

my ($CW, $CH) = (6, 3);    # one square on the screen
my %MOVE = (UP => [0, -1], DOWN => [0, 1], LEFT => [-1, 0], RIGHT => [1, 0], k => [0, -1], j => [0, 1], h => [-1, 0], l => [1, 0],
    y => [-1, -1], u => [1, -1], b => [-1, 1], n => [1, 1]);
our %ELCOL = (phys => 'white', fire => 'orange', frost => 'ice', storm => 'yellow', holy => 'yellow', shadow => 'purple', nature => 'lime', arcane => 'pink', burn => 'orange', poison => 'lime');
my %SPARK = (fire => '*', frost => '*', storm => '/', holy => '+', shadow => '%', nature => '&', arcane => '*', phys => '-');
my @ROCK = ([' _^_ ', '/  .\\'], [' .%. ', '(%%%)'], ['.---.', '(~ ~)'], ['[#|#]', '[|#|]', '[#|#]'], ['/===\\', '|+|+|', '|+|+|'], ['[# .]', '[. #]', '[#..]']);

sub mirror ($t) { (my $r = reverse $t) =~ tr{/\\()<>[]\{\}}{\\/)(><][\}\{}; $r }
sub sprite ($s) { my @a = @{ $SPRITE{ $s->{art} } }[0, 1]; $s->{side} ? map { mirror($_) } @a : @a }
sub origin ($ui) { my ($R, $C) = $ui->size; (1, int(($C - 80) / 2) + 8) }

# ------------------------------------------------------------ before the battle
# Both hosts drawn up, a figure for every soldier until there are too many to count.
sub line_up ($g, $w, $step = 0, $words = '') {
    my $ui = $g->ui;
    my ($R, $C) = $ui->size;
    $ui->clear;
    my $B = $BIOME{ $w->{biome} } || $BIOME{meadow};
    my ($top, $bot) = (6, $R - 4);
    my $deep = $bot - $top;
    for my $y ($top - 1 .. $bot) { my $r = ''; $r .= ($_ * 7 + $y * 13) % 11 ? ' ' : substr $B->{g}, ($_ + $y) % length $B->{g}, 1 for 0 .. $C - 1; $ui->put($y, 0, $r, $y == $top - 1 ? 'dim' : $B->{col}) }
    for my $side (0, 1) {
        my @s = sort { ($a->{fl}{shoot} ? 1 : 0) <=> ($b->{fl}{shoot} ? 1 : 0) || $b->{spd} <=> $a->{spd} } $w->all($side);
        my $all = sum0(map { $_->{n} } @s) or next;
        my $room = $deep * (int($C / 2) - 14);
        my $f = min(1, $room * .8 / $all);
        my @fig = map { my $s = $_; my $n = max(1, int($s->{n} * $f + .5)); (([$SPRITE{ $s->{art} }[2], $s->{col}]) x $n) } @s;
        for my $i (0 .. $#fig) {    # ranks fill from the front, each a little ragged
            my $x = int($i / $deep);
            my $j = ($i * 7919) % 3 == 0 ? 1 : 0;
            my $px = int($C / 2) - 11 + $step - $x + ($step ? $j : 0);
            $px = $C - 1 - $px if $side;
            my $ch = $fig[$i][0];
            $ch = mirror($ch) if $side;
            $ui->put($top + $i % $deep, $px, $ch, $fig[$i][1]) if $px >= 0 && $px < $C;
        }
        my $t = $side ? "$w->{name}: $all" : "$w->{h}{name}: $all";
        $ui->put(1, $side ? $C - 2 - length $t : 1, $t, $side ? 'red' : 'lime', 1);
        my $k = join ', ', map { "$_->{n} " . ($_->{n} == 1 ? $_->{one} : $_->{many}) } @s;
        my @k = $ui->wrap($k, int($C / 2) - 3);
        $ui->put(2 + $_, $side ? $C - 1 - length $k[$_] : 1, $k[$_], 'grey') for 0 .. min(2, $#k);
    }
    $ui->put($R - 2, max(0, int(($C - length $words) / 2)), substr($words, 0, $C), 'yellow', 1) if length $words;
    $ui->flush;
}
sub speech ($g, $w) {    # returns the morale it wins
    my $h = $g->h;
    line_up($g, $w);
    my $key = $CLASS{ $h->{cls} }{key};
    my $pc = sub ($a, $dc) { clamp((10 - $dc + mod(derive($h)->{$a}) + int($h->{lvl} / 4) + ($h->{race} eq 'halfling' ? 2 : 0)) * 5, 5, 95) };
    my ($i) = $g->ui->menu(title => 'They are looking at you', must => 1, text => 'The two lines have stopped a few hundred yards apart. It has gone very quiet. Somebody ought to say something.', items => [
        { t => 'Ride along the line and speak  [Presence, ' . $pc->('pre', 1) . '%]' }, { t => "Go out in front, alone  [$ATTR_NAME{$key}, " . $pc->($key, 3) . '%]' }, { t => 'Say nothing. Wait for the drums' }]);
    my ($ok) = $i == 2 ? (1) : check($h, $i ? $key : 'pre', $i ? 3 : 1);
    my $m = $i == 2 ? 1 : $ok ? $i ? 4 : 3 : 0;
    my $cry = $i == 2 ? 'The drums begin.' : $ok ? '"' . pick(@{ $CRY{ $h->{race} } }) . '"' : $i ? 'Your horse has other ideas. Somebody laughs.' : 'The wind takes most of it. "What did they say?" asks the back row.';
    my @f = $g->{pause} ? (0 .. 9) : (0, 9);
    for (@f) { line_up($g, $w, $_, $cry); last if $g->{pause} && $g->ui->key($_ ? 90 : 1300) =~ /^(?:ENTER|ESC| )$/ }
    $w->say($cry);
    return $m;
}

# ------------------------------------------------------------ the field
sub draw ($g, $w, %o) {    # o: now, cx, cy, reach, flash => stack, note, keys
    my $ui = $g->ui;
    my ($R, $C) = $ui->size;
    my ($y0, $x0) = origin($ui);
    my $h = $w->{h};
    $ui->clear;
    my $B = $BIOME{ $w->{biome} } || $BIOME{meadow};
    $ui->put(0, 1, substr("Round $w->{round}  $w->{name}", 0, 34), 'yellow', 1);
    $ui->put(0, 37, sprintf('Focus %d/%d', $h->{fp}, $w->{d}{fp}), 'ice');
    my @b = map { "$STATUS{$_}[0] $w->{buff}{$_}" } sort keys %{ $w->{buff} };
    push @b, 'high spirits' if $w->{morale} > 2;
    $ui->put(0, 53, substr(join(', ', @b), 0, $C - 54), 'lime') if @b;
    # you, and what you brought
    my $gx = $x0 - 8;
    my @me = ([1, '  |~~>', 'red'], [2, ' O|', 'yellow'], [3, '/#|', 'yellow'], [4, '/ \\', 'yellow']);
    push @me, [7, '  /+\\', 'white'], [8, ' /___\\', 'white'] if $w->{tent};
    push @me, [11, ' \\', 'tan'], [12, ' =|==>', 'tan'], [13, ' /o o', 'tan'] if $w->{bolt};
    $ui->put($y0 + $_->[0], $gx + 1, $_->[1], $_->[2], 1) for @me;
    for my $y (0 .. $Wyrdhearth::War::ROWS - 1) { for my $x (0 .. $Wyrdhearth::War::COLS - 1) {
        my ($py, $px) = ($y0 + $y * $CH, $x0 + $x * $CW);
        my $k = "$x,$y";
        my $rk = $w->{rock}{$k};
        if (defined $rk) { my $a1 = $ROCK[$rk == 3 && $w->{brick}{$k} < 60 ? 5 : $rk]; $ui->put($py + $_, $px, $a1->[$_], $rk == 2 ? 'blue' : $rk == 3 ? 'white' : $rk == 4 ? 'tan' : $B->{col}, $rk > 2 ? 1 : 0) for 0 .. $#$a1 }
        elsif (($x * 31 + $y * 17) % 3 == 0) { $ui->put($py + ($x + $y) % 3, $px + ($x * 3 + $y) % 5, substr($B->{g}, ($x + $y) % length $B->{g}, 1), 'dim') }
        if ($o{reach} && $o{reach}{$k} && $o{reach}{$k}[0]) { $ui->put($py + 1, $px + 2, '.', 'lime', 1) }
        if (defined $o{cx} && $x == $o{cx} && $y == $o{cy}) { $ui->put($py + 1, $px, '[', 'yellow', 1); $ui->put($py + 1, $px + 4, ']', 'yellow', 1) }
    } }
    for my $s ($w->all) {
        my ($py, $px) = ($y0 + $s->{y} * $CH, $x0 + $s->{x} * $CW);
        my @a = sprite($s);
        my $on = $o{now} && $o{now} == $s;
        my $hit = $o{flash} && $o{flash} == $s;
        my $here = defined $o{cx} && $s->{x} == $o{cx} && $s->{y} == $o{cy};
        $ui->put($py + $_, $px, $a[$_], $hit ? $o{fcol} || 'yellow' : $s->{st}{stun} ? 'dim' : $s->{col}, ($hit ? 2 : 0) | 1) for 0, 1;
        my $t = $hit && $o{note} ? $o{note} : $here ? ">$s->{n}<" : $s->{n};
        $t = substr $t, 0, 5;
        my $l = int((5 - length $t) / 2);
        $ui->put($py + 2, $px, (' ' x $l) . $t . ' ' x (5 - $l - length $t), $hit ? 'yellow' : $here ? 'yellow' : $on ? 'white' : $s->{side} ? 'red' : 'lime', $on || $here ? 3 : 2);
        my $m = join '', map { { root => 'r', stun => 'z', fear => '!', burn => '*', poison => 'p', guard => '#' }->{$_} } sort keys %{ $s->{st} };
        $ui->put($py, $px + 5, substr($m, 0, 1), 'yellow', 1) if length $m;
    }
    my $y = $y0 + $CH * $Wyrdhearth::War::ROWS;
    my $t = defined $o{cx} ? $w->at($o{cx}, $o{cy}) : undef;
    $ui->put($y, 1, substr(brief($w, $t, $o{now}), 0, $C - 2), $t->{side} ? 'orange' : 'tan') if $t;
    if (!$t && defined $o{cx} && $w->{brick}{"$o{cx},$o{cy}"}) { $ui->put($y, 1, ($w->{rock}{"$o{cx},$o{cy}"} == 4 ? 'The gate' : 'The wall') . ': it can take ' . int($w->{brick}{"$o{cx},$o{cy}"} + .99) . ' more harm.' . ($o{now} && $w->{siege} ? ' You do about ' . int($w->batter($o{now})) . '.' : ''), 'orange') }
    my $n = $R - $y - 3;
    my @l = map { $ui->wrap($_, $C - 3) } @{ $w->{log} }[max(0, @{ $w->{log} } - $n) .. $#{ $w->{log} }];
    @l = @l[-$n .. -1] if @l > $n;
    $ui->put($y + 1 + $_, 1, $l[$_], $_ == $#l ? 'white' : 'grey') for 0 .. $#l;
    $ui->put($R - 2, 1, substr($o{line}, 0, $C - 2), 'yellow', 1) if $o{line};
    $ui->put($R - 1, 1, substr($o{keys}, 0, $C - 2), 'white') if $o{keys};
    $ui->flush;
}
sub brief ($w, $t, $now) {    # one line about a stack
    my $st = join ', ', map { { root => 'held', stun => 'stunned', fear => 'afraid', burn => 'burning', poison => 'poisoned', guard => 'dug in' }->{$_} } sort keys %{ $t->{st} };
    my $x = $now && $t->{side} != $now->{side} ? do { my $v = $w->guess($now, $t, far => $w->can_shoot($now)); sprintf ' You do about %d: %d fall.', $v, min($t->{n}, int($v / $t->{mhp})) } : '';
    return sprintf('%d %s: %d health, %.0f dmg, speed %d%s%s.%s', $t->{n}, $t->{n} == 1 ? $t->{one} : $t->{many}, $t->{mhp}, $t->{dmg}, $t->{spd}, $t->{shots} ? ", $t->{shots} shots" : '', $st ? ", $st" : '', $x);
}
# Shows each thing as it happens. A key hurries through to your next turn.
sub watch ($g, $w) {
    my $ui = $g->ui;
    my $wait = sub ($ms) { return if $g->{hurry}; my $k = $ui->key($g->{auto} ? int($ms * .6) : $ms); if ($k ne '') { $g->{hurry} = 1; $g->{auto} = 0 } };
    my $mid = sub ($s) { my ($y0, $x0) = origin($ui); ($y0 + $s->{y} * $CH + 1, $x0 + $s->{x} * $CW + 2) };
    return sub ($what, %o) {
        return if $g->{hurry} || !$g->{pause};
        if ($what eq 'step') { draw($g, $w, now => $o{who}); $wait->(45) }
        elsif ($what eq 'clash') {
            draw($g, $w, now => $o{who});
            my ($p, $q) = map { [$mid->($_)] } @o{qw(who to)};
            $ui->put(int(($p->[0] + $q->[0]) / 2), int(($p->[1] + $q->[1]) / 2), 'X', 'white', 1); $ui->flush;
            $wait->(110);
        }
        elsif ($what eq 'shot') {
            draw($g, $w);
            my ($ty, $tx) = $mid->($o{to});
            my ($sy, $sx) = $mid->({ x => $o{x}, y => $o{y} });
            my $n = max(1, int(abs($tx - $sx) / 4));
            for my $i (1 .. $n) {    # a volley, not one arrow
                last if $g->{hurry};
                draw($g, $w) if $i > 1;
                my ($y, $x) = ($sy + ($ty - $sy) * $i / $n, $sx + ($tx - $sx) * $i / $n);
                my $arc = 1.6 * sin(3.14159 * $i / $n);
                $ui->put(max(1, int($y - $arc + $_ + .5)), min(max(0, int($x) + (0, 2, 1)[$_]), ($ui->size)[1] - 3), $o{ch} eq '-' ? ($o{side} ? '<-' : '->') : $o{ch}, $o{col}, 1) for 0 .. 1;
                $ui->flush;
                $wait->(28);
            }
        }
        elsif ($what eq 'wall') { my ($y, $x) = $mid->(\%o); draw($g, $w); $ui->put($y, $x - 2, sprintf('-%-4d', $o{n}), 'yellow', 3); $ui->flush; $wait->(200) }
        elsif ($what eq 'hit') { draw($g, $w, flash => $o{to}, fcol => $ELCOL{ $o{el} } || 'yellow', note => "-$o{n}"); $wait->(150) }
        elsif ($what eq 'mend') { draw($g, $w, flash => $o{to}, fcol => 'lime', note => "+$o{n}"); $wait->(130) }
        elsif ($what eq 'spell') { spell($g, $w, $wait, $mid, %o) }
    };
}
sub spell ($g, $w, $wait, $mid, %o) {
    my $ui = $g->ui;
    my ($col, $ch) = ($ELCOL{ $o{el} } || 'white', $SPARK{ $o{el} } || '*');
    my ($y0, $x0) = origin($ui);
    my ($h, $wd) = ($CH * $Wyrdhearth::War::ROWS, $CW * $Wyrdhearth::War::COLS);
    my $name = "~ $o{ab}[1] ~";
    my @t = @{ $o{to} };
    for my $f (1 .. 7) {
        last if $g->{hurry};
        draw($g, $w);
        $ui->put(0, 36, sprintf('%-43s', $name), $col, 1);
        if (@t > 1 || $o{ab}[3] eq 'all') {    # out of the sky, on all of them
            for my $s (@t) { my ($y, $x) = $mid->($s); for my $i (0 .. 4) { my $q = $y - 7 + $f + $i % 3; $ui->put($q, $x + $i - 2, $ch, $col, 1) if $q >= 1 && $q <= $y + 1 } }
        } elsif (@t) {    # from your hand
            my ($y, $x) = $mid->($t[0]);
            for my $i (0 .. 5) { my $p = min(1, ($f / 5) - $i * .03); $ui->put(int($y0 + 3 + ($y - $y0 - 3) * $p + .5), int($x0 - 4 + ($x - $x0 + 4) * $p), $ch x 2, $col, 1) if $p > 0 }
            if ($f > 5) { $ui->put($y + $_->[0], $x + $_->[1], $ch, $col, 1) for [-1, -2], [-1, 2], [1, -2], [1, 2], [0, 0], [-1, 0], [1, 0] }
        } else { my @m = $w->all(0); for my $s (@m) { my ($y, $x) = $mid->($s); $ui->put($y + 1 - $f % 3, $x - 2 + ($f * 2) % 5, '+', $col, 1) } }
        $ui->flush;
        $wait->(60);
    }
}
sub run ($g, $w) {    # plays the battle to its end and returns how it ended
    my ($h, $ui) = ($g->h, $g->ui);
    @$g{qw(hurry auto)} = (0, 0);
    $w->{eye} = watch($g, $w);
    my ($cx, $cy, $for);
    while (my $s = $w->ready) {
        if ($s->{side} || $g->{auto}) {
            if ($g->{auto} && !$g->{pause}) { draw($g, $w, now => $s) if $w->{round} > ($g->{seen} || 0); $g->{seen} = $w->{round} }
            elsif ($g->{auto}) { draw($g, $w, now => $s, line => 'Your captains have it. Any key takes command back.'); if ($ui->key(40) ne '') { $g->{auto} = 0; next } }
            $g->{hurry} = 0 if $g->{auto};
            $w->ai_turn;
            next;
        }
        $g->{hurry} = 0;
        my $id = "$s->{id}/$w->{round}/" . @{ $w->{late} };
        if (!defined $for || $for ne $id) {    # point at what looks best
            my ($what, %o) = $w->ai($s);
            ($cx, $cy) = $o{t} ? @{ $o{t} }{qw(x y)} : defined $o{x} ? @o{qw(x y)} : @$s{qw(x y)};
            $for = $id;
        }
        my $r = $w->reach($s);
        my $can = !$w->{cast} && grep({ $_->[2] <= $h->{fp} } $w->spells) ? (casts($h) ? 'c spell  ' : 'c skill  ') : '';
        draw($g, $w, now => $s, reach => $r, cx => $cx, cy => $cy, line => ucfirst(Wyrdhearth::War::label($s)) . ' (' . $s->{n} . ')' . ($w->can_shoot($s) ? ' can shoot anything in sight.' : $s->{st}{root} ? ' are held fast.' : ' await your word.'),
            keys => "Enter act  Tab next  ${can}d dig in  w wait  a auto  v look  ? help  f flee");
        my $k = $ui->key;
        my $say = sub ($t) { $w->say($t) };
        if (my $m = $MOVE{$k}) { $cx = clamp($cx + $m->[0], 0, $Wyrdhearth::War::COLS - 1); $cy = clamp($cy + $m->[1], 0, $Wyrdhearth::War::ROWS - 1) }
        elsif ($k eq 'TAB') {
            my @t = sort { $a->{x} <=> $b->{x} || $a->{y} <=> $b->{y} } grep { $w->can_shoot($s) || $w->stand($s, $_, $r) } $w->all(1);
            if (@t) { my $i = first { $t[$_]{x} == $cx && $t[$_]{y} == $cy } 0 .. $#t; my $t = $t[ defined $i ? ($i + 1) % @t : 0 ]; ($cx, $cy) = @$t{qw(x y)} } else { $say->('Nobody is in reach.') }
        }
        elsif ($k eq 'ENTER' || $k eq ' ') {
            my $t = $w->at($cx, $cy);
            if (!$t && $w->{brick}{"$cx,$cy"}) { $w->{siege} ? $w->act('break', x => $cx, y => $cy) || $say->('Too far to reach the wall this turn.') : $say->('That wall is yours. Leave it standing.') }
            elsif (!$t) { $w->act('move', x => $cx, y => $cy) or $say->('They cannot get there.') }
            elsif ($t->{side}) { ($w->can_shoot($s) ? $w->act('shoot', t => $t) : $w->act('attack', t => $t)) or $say->($s->{st}{root} ? 'They are held fast, and cannot reach.' : 'Too far to reach this turn.') }
            elsif ($s->{fl}{heal} && $t->{n} * $t->{mhp} && Wyrdhearth::War::total($t) < $t->{start} * $t->{mhp}) { $w->act('mend', t => $t) }
            elsif ($t == $s) { $w->act('defend') } else { $say->('They are on your side.') }
        }
        elsif ($k eq 'd') { $w->act('defend') }
        elsif ($k eq 'w') { $w->act('wait') or $say->('They have waited long enough.') }
        elsif ($k eq 'a') { @$g{qw(auto seen)} = (1, 0) }
        elsif ($k eq 'c') {
            if ($w->{cast}) { $say->('Once a round is all you have breath for.'); next }
            my @a = $w->spells;
            my ($i) = $ui->menu(title => (casts($h) ? 'Spells' : 'Skills') . ", focus $h->{fp}", items => [map { { t => sprintf('%-18s %2d', $_->[1], $_->[2]), off => $_->[2] > $h->{fp}, d => [[$_->[1], 'yellow'], Wyrdhearth::War::field_text($_, $w), '', "Costs $_->[2] focus."] } } @a]);
            next unless defined $i;
            my $t;
            if ($a[$i][4]{mul} && $a[$i][3] ne 'all') {
                my @t = sort { Wyrdhearth::War::worth($b) <=> Wyrdhearth::War::worth($a) } $w->all(1);
                my $at = $w->at($cx, $cy);
                my ($j) = $ui->menu(title => "$a[$i][1]: at whom?", cur => (first { $at && $t[$_] == $at } 0 .. $#t) // 0, items => [map { my $F = $FAMILY{ $_->{fam} }; { t => "$_->{n} " . ($_->{n} == 1 ? $_->{one} : $_->{many}), d => ["$_->{mhp} health each.", 'Weak to ' . $F->{weak} . ($F->{res} ? ", resists $F->{res}." : '.')] } } @t]);
                next unless defined $j;
                $t = $t[$j];
            }
            $w->cast($a[$i], $t);
        }
        elsif ($k eq 'v') { my $t = $w->at($cx, $cy); $ui->say(ucfirst($t->{many}), [(map { [$_, $t->{col}] } sprite($t)), '', brief($w, $t, $s), ($t->{fam} ? "Weak to $FAMILY{ $t->{fam} }{weak}." : ()), '', Wyrdhearth::War::trait_lines($t)]) if $t }
        elsif ($k eq 'g') { $ui->say('What has happened', [@{ $w->{log} }[max(0, @{ $w->{log} } - 40) .. $#{ $w->{log} }]], w => 74) }
        elsif ($k eq 'f') { $w->flee if $ui->confirm('Sound the retreat', 'Leave the field? One in five will not get away.') }
        elsif ($k eq '?') { $ui->say('On the field', ['In a siege a wall stands between the two sides. Whoever is outside must break a gap in it: point at the wall or the gate and press Enter. Flyers go over it, and arrows do too.', '', 'Stacks act in order of speed. The number under each is how many still stand. Green dots show where the acting stack can go.', '',
            'Move the brackets with the arrows and press Enter: on an empty square to go there, on a foe to strike or shoot, on a hurt friend to mend it (healers only), on itself to dig in.', '', 'Tab  the next foe in reach', 'c    your own spell or skill, once a round', 'd    dig in: a third less harm until its next turn', 'w    wait until the others have moved', 'a    let your captains fight; any key takes over again', 'v    look closely, g  what has happened so far', 'f    flee', '',
            'A struck stack strikes back once a round. Archers are poor at close quarters, so guard them. Marks beside a stack: r held, z stunned, ! afraid, * burning, p poisoned, # dug in.', '', 'Your followers fight as a stack of their own. Those who fall are only wounded.'], w => 72) }
    }
    $g->{hurry} = 0;
    draw($g, $w, line => { won => 'The field is yours.', lost => 'There is nobody left standing between them and you. You ride.', fled => 'The horns sound the retreat.' }->{ $w->over } . '  Press Enter.');
    my $k = '';
    $k = $ui->key until $k =~ /^(?:ENTER|ESC| )$/;
    return $w->over;
}
1;
