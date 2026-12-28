package Wyrdhearth::Fight;
# The battle screen: draws a Wyrdhearth::Battle and turns keys into actions.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use List::Util qw(max min first);
use Wyrdhearth::Data;
use Wyrdhearth::Rules;
use Wyrdhearth::Battle;

my %FCOL = (beast => 'olive', undead => 'grey', folk => 'tan', spirit => 'ice', fiend => 'red', plant => 'green', construct => 'white', dragon => 'orange', insect => 'yellow');

sub run ($g, $foes, %o) {
    my ($h, $ui) = ($g->h, $g->ui);
    my $bt = Wyrdhearth::Battle->new($h, $foes, %o);
    my %n; $n{ $_->{n} }++ for grep { $_->{hp} > 0 } @$foes;
    my $what = join ', ', map { $n{$_} > 1 ? "$n{$_} x $_" : $_ } sort keys %n;
    unshift @{ $bt->{log} }, ucfirst "$what " . (@$foes > 1 ? 'bar' : 'bars') . ' your way!';
    my $tgt = 0;
    my $seen = 0;
    until ($bt->over) {
        if ($bt->skip_turn) { draw($g, $bt, $tgt, $seen); $seen = @{ $bt->{log} }; next }
        $tgt = first { $foes->[$_]{hp} > 0 } 0 .. $#$foes if $foes->[$tgt]{hp} <= 0;
        draw($g, $bt, $tgt, $seen);
        my $k = $ui->key;
        my $before = @{ $bt->{log} };
        my $did;
        if ($k eq 'LEFT' || $k eq 'RIGHT' || $k eq 'TAB') {
            my $d = $k eq 'LEFT' ? -1 : 1;
            for (1 .. @$foes) { $tgt = ($tgt + $d) % @$foes; last if $foes->[$tgt]{hp} > 0 }
        }
        elsif ($k eq 'a' || $k eq 'ENTER') { $did = $bt->act('attack', target => $foes->[$tgt]) }
        elsif ($k eq 'd') { $did = $bt->act('defend') }
        elsif ($k eq 'f') { $did = $bt->act('flee') }
        elsif ($k eq 'o' && $h->{ret}) { $g->orders }
        elsif ($k eq 'v') { inspect($g, $foes->[$tgt]) }
        elsif ($k =~ /^[1-6]$/ || $k =~ /^[sc]$/) {
            my @ab = abilities($h);
            my $a = $k =~ /[sc]/ ? choose($g, @ab) : $ab[$k - 1];
            if ($a && !($did = $bt->act('skill', ab => $a, target => $foes->[$tgt]))) { $bt->say("You need $a->[2] focus for $a->[1].") }
        }
        elsif ($k eq 'i') {
            my @k = grep { ($h->{con}{$_} || 0) > 0 && $CONSUM{$_}[1] !~ /camp|recall|mend/ } sort keys %CONSUM;
            if (!@k) { $bt->say('You have nothing that would help.') }
            else {
                my ($i) = $ui->menu(title => 'Use', items => [map { { t => sprintf('%-18s x%d', $CONSUM{$_}[0], $h->{con}{$_}), d => [[$CONSUM{$_}[0], 'yellow'], $CONSUM{$_}[5]] } } @k]);
                $did = $bt->act('item', con => $k[$i]) if defined $i;
            }
        }
        elsif ($k eq '?') { $ui->say('In a fight', ['a or Enter  attack the marked foe', '1-6, c or s  use a skill or spell', 'd           defend: half damage, gather focus', 'i           use an item', 'o           order your followers', 'v           study the marked foe', 'f           flee', 'left/right  choose a foe']) }
        $seen = $before if $did;
        if ($did && $g->{pause}) { draw($g, $bt, $tgt, $seen, 1); $ui->key(70) if $bt->{flash} || grep { $_->{flash} } @$foes }
        $bt->{flash} = 0;
    }
    draw($g, $bt, $tgt, $seen);
    my ($R, $C) = $ui->size;
    my $end = $bt->over;
    if ($end eq 'won') { $bt->{tell} = 1; return $bt }    # the spoils are shown next, over this screen
    $ui->put($R - 1, 1, sprintf('%-*s', $C - 3, { dead => 'You fall.', fled => 'You got away.' }->{$end} . '  Press Enter.'), $end eq 'dead' ? 'red' : 'yellow', 1);
    $ui->flush;
    my $k = '';
    $k = $ui->key until $k =~ /^(?:ENTER|ESC| )$/;
    $h->{hp} = max(0, $h->{hp});
    return $bt;
}
sub choose ($g, @ab) {
    my $h = $g->h;
    my ($i) = $g->ui->menu(title => casts($h) ? 'Spells' : 'Skills', items => [map { { t => sprintf('%-18s %2d', $_->[1], $_->[2]), c => $_->[2] > $h->{fp} ? 'grey' : 'white', d => [[$_->[1], 'yellow'], $_->[5], '', "Costs $_->[2] focus (you have $h->{fp}).",
        ($_->[4]{mul} ? sprintf('%s for %d%% damage%s.', $_->[3] eq 'all' ? 'All foes' : 'One foe', 100 * $_->[4]{mul}, $_->[4]{el} ? " ($_->[4]{el})" : '') : ()),
        ($_->[4]{self} ? ([self_text($_) . '.', 'ice'], 'Only in a fight.' . ($_->[4]{heal} ? ' From the map it just heals.' : '')) : ()),
        ($_->[4]{boon} ? do { my $b = $_->[4]{boon}; (["Lasts $BOON{$b}{h} hours.", 'ice'], ucfirst(boon_text($h, $b)) . '.', $h->{boon}{$b} ? ["Now: $h->{boon}{$b} hours left.", 'yellow'] : ()) } : ())] } } @ab]);
    return defined $i ? $ab[$i] : undef;
}
sub inspect ($g, $f) {
    my $F = $FAMILY{ $f->{fam} };
    $g->ui->say(ucfirst $f->{n}, ["Level $f->{lv} $f->{fam}. Health $f->{hp} of $f->{mhp}.", sprintf('Hits for about %d before armour.', $f->{dmg}), 'Weak to ' . $F->{weak} . ($F->{res} ? ", resists $F->{res}." : '.'),
        ($f->{sp} ? ucfirst("$f->{sp}[0] its prey ($f->{sp}[1]" . ($f->{sp}[3] ? ", $f->{sp}[3][0]" : '') . ').') : ())]);
}
sub _st ($ui, $y, $x, $st, $w) {
    my $p = 0;
    for my $s (sort keys %$st) {
        next if $s eq 'brace';
        my $t = $STATUS{$s}[0] . $st->{$s}[0] . ' ';
        last if $p + length $t > $w;
        $ui->put($y, $x + $p, $t, $STATUS{$s}[1]); $p += length $t;
    }
}
sub draw ($g, $bt, $tgt, $seen, $flash = 0) {
    my ($h, $ui, $d) = ($g->h, $g->ui, $bt->{d});
    my ($R, $C) = $ui->size;
    $ui->clear;
    my $foes = $bt->{foes};
    my $n = @$foes;
    my $cw = min(26, int(($C - 2) / $n));
    my $x0 = int(($C - $cw * $n) / 2);
    for my $i (0 .. $#$foes) {
        my $f = $foes->[$i];
        my $x = $x0 + $i * $cw;
        my $dead = $f->{hp} <= 0;
        my $on = $i == $tgt && !$dead;
        my $art = $ART{ $f->{fam} };
        my $col = $dead ? 'dim' : $flash && $f->{flash} ? 'yellow' : $f->{boss} ? 'purple' : $f->{elite} ? 'orange' : $FCOL{ $f->{fam} };
        $ui->put(1 + $_, $x + int(($cw - 9) / 2), $dead && $_ < 3 ? '         ' : $dead ? ' _.,:,._ ' : $art->[$_], $col, 1) for 0 .. 3;
        my $nm = substr(ucfirst $f->{n}, 0, $cw - 2);
        $ui->put(5, $x + int(($cw - length $nm) / 2), $nm, $dead ? 'dim' : $on ? 'yellow' : 'white', $on ? 3 : 0);
        next if $dead;
        $ui->put(0, $x + int($cw / 2) - 1, 'vvv', 'yellow', 1) if $on && $n > 1;
        $ui->bar(6, $x + 1, $cw - 2, $f->{hp}, $f->{mhp}, $f->{hp} < $f->{mhp} * .35 ? 'red' : 'orange', "$f->{hp}/$f->{mhp}" . ($cw > 20 ? "  lv $f->{lv}" : ''));
        _st($ui, 7, $x + 1, $f->{st}, $cw - 2);
    }
    $ui->put(8, 0, '-' x $C, 'grey');
    my $rows = $R - 15;
    my @l;
    for my $i (0 .. $#{ $bt->{log} }) {
        my $t = $bt->{log}[$i];
        my $c = $i < $seen ? 'grey' : $t =~ /^You (?:hit|recover|drink)|^It hits|^Your|critical/ ? 'lime' : $t =~ / you for |costs you|You are (?:poi|bur|ble|stu|chi|wea)|down!/ ? 'red' : 'white';
        push @l, map { [$_, $c] } $ui->wrap($t, $C - 4);
    }
    @l = @l[-$rows .. -1] if @l > $rows;
    $ui->put(9 + $_, 2, $l[$_][0], $l[$_][1]) for 0 .. $#l;
    my $y = $R - 6;
    $ui->put($y, 0, '-' x $C, 'grey');
    $ui->put($y + 1, 1, substr("$h->{name}, $CLASS{$h->{cls}}{n} $h->{lvl}", 0, 34), $flash && $bt->{flash} ? 'red' : 'yellow', 1);
    _st($ui, $y + 1, 38, $bt->{st}, $C - 40);
    $ui->bar($y + 2, 1, 34, max(0, $h->{hp}), $d->{hp}, $h->{hp} < $d->{hp} * .35 ? 'red' : 'lime', 'Health ' . max(0, $h->{hp}) . "/$d->{hp}" . ($bt->{ward} > 0 ? "  (ward $bt->{ward})" : ''));
    $ui->bar($y + 3, 1, 34, $h->{fp}, $d->{fp}, 'ice', "Focus $h->{fp}/$d->{fp}");
    if (my $al = $bt->{al}) {
        my (undef, $one, $many) = calling($h);
        $ui->bar($y + 2, 38, min(38, $C - 40), $al->{pool}, $al->{each} * $al->{start}, 'orange', plural($al->{n}, $one, $many) . ' (' . { strike => 'striking', guard => 'guarding', hold => 'striking' }->{ $h->{order} } . ')');
    }
    if (my $p = $bt->{pet}) { $ui->bar($y + 3, 38, min(38, $C - 40), $p->{hp}, $bt->{pmax}, 'tan', "$p->{n} the $PET{$p->{k}}{n}" . ($p->{hp} ? " $p->{hp}/$bt->{pmax}" : ': down')) }
    my $sk = '';
    my $i = 0;
    for (abilities($h)) { $i++; my $t = "$i $_->[1]($_->[2])  "; last if length($sk . $t) > $C - 2; $sk .= $t }
    $ui->put($y + 4, 1, $sk, 'ice');
    $ui->put($y + 5, 1, substr('a attack  c ' . (casts($bt->{h}) ? 'spells' : 'skills') . '  d defend  i item  ' . ($h->{ret} ? 'o orders  ' : '') . 'v study  f flee  <- -> target', 0, $C - 2), 'white');
    $ui->flush;
}
1;
