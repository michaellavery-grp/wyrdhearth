package Wyrdhearth::World;
# Map making: the overworld, its sites, and dungeon floors. Maps are arrays of strings so
# they save compactly. No screen code.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use List::Util qw(max min first shuffle);
use Exporter 'import';
use Wyrdhearth::Data;
use Wyrdhearth::Rules;
our @EXPORT = qw($W $H new_world tile biome_at danger_at site_at add_site reveal_around known_at bfs_path
    new_floor d_tile d_seen d_light d_see monster_at step_monsters nearest_town add_rift stamp_land seek_land tame tamed_at lay_road seize realm_at realm_size site_word nearest_regions);
our ($W, $H) = (110, 60);

my %CODE = (sea => '~', road => '=', meadow => '"', forest => 'T', hills => 'n', mire => ';', desert => '.',
    tundra => '*', mountain => '^', ash => '%', blight => '#');
my %BY = reverse %CODE;
my @DIR = ([0, -1], [0, 1], [-1, 0], [1, 0], [-1, -1], [1, -1], [-1, 1], [1, 1]);

sub _noise ($cell) {    # smooth value noise over the map, 0..1
    my ($gw, $gh) = (int($W / $cell) + 3, int($H / $cell) + 3);
    my @g = map { [map { rand } 1 .. $gw] } 1 .. $gh;
    my @o;
    for my $y (0 .. $H - 1) {
        my $gy = $y / $cell; my $iy = int $gy; my $fy = $gy - $iy; $fy = $fy * $fy * (3 - 2 * $fy);
        for my $x (0 .. $W - 1) {
            my $gx = $x / $cell; my $ix = int $gx; my $fx = $gx - $ix; $fx = $fx * $fx * (3 - 2 * $fx);
            my $a = $g[$iy][$ix] * (1 - $fx) + $g[$iy][$ix + 1] * $fx;
            my $c = $g[$iy + 1][$ix] * (1 - $fx) + $g[$iy + 1][$ix + 1] * $fx;
            $o[$y][$x] = $a * (1 - $fy) + $c * $fy;
        }
    }
    return \@o;
}
sub _mix (@l) {    # weighted octaves
    my @n = map { [_noise($_->[0]), $_->[1]] } @l;
    my $t = 0; $t += $_->[1] for @l;
    return [map { my $y = $_; [map { my $x = $_; my $s = 0; $s += $_->[0][$y][$x] * $_->[1] for @n; $s / $t } 0 .. $W - 1] } 0 .. $H - 1];
}
# Distances over land from one point: { dist => [y][x], far, count }
sub _flood ($m, $sx, $sy) {
    my @d; $d[$sy][$sx] = 0;
    my @q = ([$sx, $sy]);
    my ($far, $n) = (0, 0);
    for (my $i = 0; $i < @q; $i++) {
        my ($x, $y) = @{ $q[$i] };
        my $v = $d[$y][$x]; $n++; $far = $v if $v > $far;
        for (@DIR) {
            my ($a, $b) = ($x + $_->[0], $y + $_->[1]);
            next if $a < 0 || $b < 0 || $a >= $W || $b >= $H || defined $d[$b][$a] || $m->[$b][$a] eq '~';
            $d[$b][$a] = $v + 1; push @q, [$a, $b];
        }
    }
    return { dist => \@d, far => $far, count => $n, cells => \@q };
}
sub new_world ($seed) {
    srand $seed;
    my $w;
    1 until $w = _try();
    $w->{seed} = $seed;
    reseed();
    return $w;
}
sub _try () {
    my $el = _mix([18, 5], [8, 3], [3, 1]);
    my $wet = _mix([15, 4], [6, 2]);
    my $hot = _mix([20, 3], [7, 1]);
    my $odd = _mix([13, 3], [5, 1]);
    my @m;
    for my $y (0 .. $H - 1) {
        for my $x (0 .. $W - 1) {
            my ($dx, $dy) = (abs($x / ($W - 1) * 2 - 1), abs($y / ($H - 1) * 2 - 1));
            my $e = $el->[$y][$x] + .22 - .5 * max($dx, $dy)**3 - .18 * ($dx**2 + $dy**2) / 2;
            my $t = $hot->[$y][$x] * .7 + $y / $H * .55 - .1;    # north is cold, south is hot
            my $r = $wet->[$y][$x];
            my $edge = $x < 2 || $y < 2 || $x > $W - 3 || $y > $H - 3;
            $m[$y][$x] = $CODE{ $edge || $e < .40 ? 'sea' : $e > .78 ? 'mountain' : $e > .71 ? ($t > .62 ? 'ash' : 'hills')
                : $t < .30 ? 'tundra' : $t > .60 && $r < .50 ? 'desert' : $odd->[$y][$x] > .70 && $t > .5 ? 'ash'
                : $r > .62 ? ($e < .55 ? 'mire' : 'forest') : $r > .50 ? 'forest' : $odd->[$y][$x] < .30 ? 'hills' : 'meadow' };
        }
    }
    # Start in a meadow toward one side, so there is a long way to go.
    my @st;
    for my $y (4 .. $H - 5) { for my $x (4 .. $W - 5) { push @st, [$x, $y] if $m[$y][$x] eq '"' && ($x < $W * .32 || $x > $W * .68) } }
    return unless @st > 20;
    my ($sx, $sy) = @{ pick(@st) };
    my $f = _flood(\@m, $sx, $sy);
    return if $f->{count} < $W * $H * .34 || $f->{far} < 55;
    my %land;    # keep one continent; drown the islands nobody can reach
    for my $y (0 .. $H - 1) { for my $x (0 .. $W - 1) { $m[$y][$x] = '~' if !defined $f->{dist}[$y][$x] } }
    my $dist = $f->{dist};
    my $lvl = sub ($x, $y) { clamp(1 + int(($dist->[$y][$x] / $f->{far})**1.05 * 18.5), 1, 18) };
    my $w = { sites => [], at => {}, start => [$sx, $sy] };
    my @cells = shuffle grep { $_->[0] > 4 && $_->[1] > 3 && $_->[0] < $W - 5 && $_->[1] < $H - 4 } @{ $f->{cells} };
    my $place = sub ($gap, $lo, $hi, $code = undef) {
        first { my ($x, $y) = @$_; my $l = $lvl->($x, $y);
            $l >= $lo && $l <= $hi && (!$code || $m[$y][$x] eq $code) && !grep { max(abs($_->{x} - $x), abs($_->{y} - $y)) < $gap } @{ $w->{sites} } } @cells;
    };
    my $stamp = sub ($x, $y, $r, $code) {
        for my $b ($y - $r .. $y + $r) { for my $a ($x - $r - 1 .. $x + $r + 1) {
            next if $a < 0 || $b < 0 || $a >= $W || $b >= $H || $m[$b][$a] eq '~' || ($a - $x)**2 / 1.6 + ($b - $y)**2 > $r * $r + rand 2;
            $m[$b][$a] = $code } }
    };
    # The Unlit King waits at the far end of the world.
    my ($k) = sort { $dist->[ $b->[1] ][ $b->[0] ] <=> $dist->[ $a->[1] ][ $a->[0] ] } @cells;
    $stamp->(@$k, 6, '#');
    add_site($w, t => 'K', x => $k->[0], y => $k->[1], n => $WARDEN{king}{lair}, lv => 20, known => 0);
    add_site($w, t => 'T', x => $sx, y => $sy, n => rnd_name('town'), lv => 1, known => 1);
    $stamp->($sx, $sy, 2, '"');
    my $i = 0;
    for my $b (sort { _mean(\@m, $dist, $a) <=> _mean(\@m, $dist, $b) } qw(forest mire desert tundra mountain ash)) {
        my $lv = 9 + int($i++ * 1.6);
        my $c = $place->(7, 6, 18, $CODE{$b}) || $place->(7, 6, 18) || $place->(4, 4, 18) or return;
        $stamp->(@$c, 3, $CODE{$b});
        add_site($w, t => 'W', x => $c->[0], y => $c->[1], n => $WARDEN{$b}{lair}, lv => $lv, warden => $b, known => 0);
    }
    for my $band ([2, 5], [4, 8], [7, 11], [10, 14], [13, 18]) {
        my $c = $place->(8, @$band) || $place->(5, @$band) or next;
        add_site($w, t => 'T', x => $c->[0], y => $c->[1], n => rnd_name('town'), lv => $lvl->(@$c), known => 0);
    }
    for my $band ([1, 2], [2, 3], [3, 5], [4, 6], [6, 8], [7, 9], [9, 11], [10, 13], [12, 15], [14, 17], [15, 18]) {
        my $c = $place->(4, @$band) || $place->(2, @$band) or next;
        _dungeon($w, \@m, $c->[0], $c->[1], $lvl->(@$c));
    }
    for (1 .. 9) { my $c = $place->(3, 1, 18) or next; add_site($w, t => '+', x => $c->[0], y => $c->[1], n => 'Wayshrine of ' . rnd_name(), lv => 1, known => 0) }
    for (1 .. 12) { my $c = $place->(3, 1, 18) or next; add_site($w, t => '?', x => $c->[0], y => $c->[1], n => pick('Strange Stones', 'Smoking Ruin', 'Lonely Tower', 'Broken Caravan', 'Old Gibbet'), lv => $lvl->(@$c), known => 0) }
    $w->{map} = [map { join '', @$_ } @m];
    $w->{lvl} = [map { my $y = $_; join '', map { defined $dist->[$y][$_] ? chr(64 + $lvl->($_, $y)) : '@' } 0 .. $W - 1 } 0 .. $H - 1];
    $w->{seen} = [map { '0' x $W } 1 .. $H];
    _roads($w);
    return $w;
}
sub _mean ($m, $dist, $b) {    # how far from the start a biome usually lies
    my ($s, $n) = (0, 0);
    for my $y (0 .. $H - 1) { for my $x (0 .. $W - 1) { if ($m->[$y][$x] eq $CODE{$b}) { $s += $dist->[$y][$x] || 0; $n++ } } }
    return $n ? $s / $n : 60;
}
sub _dungeon ($w, $m, $x, $y, $lv, %o) {
    my $b = $BY{ ref $m->[$y] ? $m->[$y][$x] : substr $m->[$y], $x, 1 };
    my $th = $BIOME{$b}{site} || 'crypt';
    return add_site($w, t => 'D', x => $x, y => $y, n => pick(@{ $DTHEME{$th}{n} }) . ' of ' . rnd_name(), lv => $lv,
        theme => $th, floors => clamp(1 + int($lv / 5) + int(rand 2), 1, 5), known => 0, %o);
}
sub _roads ($w) {
    my @t = sort { $a->{lv} <=> $b->{lv} } grep { $_->{t} eq 'T' } @{ $w->{sites} };
    for my $i (1 .. $#t) {
        my $p = bfs_path($t[$i - 1]{x}, $t[$i - 1]{y}, sub ($x, $y) { $x == $t[$i]{x} && $y == $t[$i]{y} },
            sub ($x, $y) { my $c = substr $w->{map}[$y], $x, 1; $c ne '~' && $c ne '^' }, $W, $H)
            || bfs_path($t[$i - 1]{x}, $t[$i - 1]{y}, sub ($x, $y) { $x == $t[$i]{x} && $y == $t[$i]{y} }, sub ($x, $y) { substr($w->{map}[$y], $x, 1) ne '~' }, $W, $H) or next;
        for (@$p) { substr($w->{map}[ $_->[1] ], $_->[0], 1) = '=' }
    }
}
# Breadth-first path from (x,y) to the nearest cell where goal is true. Returns the steps or undef.
sub bfs_path ($sx, $sy, $goal, $open, $w, $h) {
    my %from = ("$sx,$sy" => '');
    my @q = ([$sx, $sy]);
    for (my $i = 0; $i < @q; $i++) {
        my ($x, $y) = @{ $q[$i] };
        if ($i && $goal->($x, $y)) {
            my @p; my $k = "$x,$y";
            while ($from{$k}) { unshift @p, [split /,/, $k]; $k = $from{$k} }
            return \@p;
        }
        for (@DIR) {
            my ($a, $b) = ($x + $_->[0], $y + $_->[1]);
            next if $a < 0 || $b < 0 || $a >= $w || $b >= $h || exists $from{"$a,$b"};
            next unless $open->($a, $b) || $goal->($a, $b);
            $from{"$a,$b"} = "$x,$y"; push @q, [$a, $b];
        }
    }
    return undef;
}
# The nearest open ground of every biome: { biome => { x, y, steps, lv } }. Ground no more
# than one level above $me is preferred; harder ground is given only where there is no other.
sub nearest_regions ($w, $sx, $sy, $me) {
    my (%safe, %any);
    my %seen = ("$sx,$sy" => 1);
    my @q = ([$sx, $sy, 0]);
    for (my $i = 0; $i < @q; $i++) {
        my ($x, $y, $n) = @{ $q[$i] };
        my $b = biome_at($w, $x, $y);
        if (!$safe{$b} && !$w->{at}{"$x,$y"}) {
            my $r = { x => $x, y => $y, steps => $n, lv => danger_at($w, $x, $y) };
            $any{$b} //= $r;
            $safe{$b} = $r if $r->{lv} <= $me + 1;
        }
        for (@DIR) {
            my ($a, $c) = ($x + $_->[0], $y + $_->[1]);
            next if $seen{"$a,$c"}++ || tile($w, $a, $c) eq '~';
            my $s = site_at($w, $a, $c);
            push @q, [$a, $c, $n + 1] unless $s && !$s->{done};
        }
    }
    return { %any, %safe };
}
sub add_site ($w, %s) {
    push @{ $w->{sites} }, \%s;
    $w->{at}{"$s{x},$s{y}"} = $#{ $w->{sites} };
    return \%s;
}
sub site_at ($w, $x, $y) { my $i = $w->{at}{"$x,$y"}; defined $i ? $w->{sites}[$i] : undef }
sub site_word ($s) { { T => 'town', D => 'dungeon', W => 'warden lair', K => 'the First Hearth', '+' => 'wayshrine', '?' => 'curiosity', H => 'your hold', C => 'your land', X => 'war host', L => 'lord\'s hold' }->{ $s->{t} } }
sub tile ($w, $x, $y) { $x < 0 || $y < 0 || $x >= $W || $y >= $H ? '~' : substr $w->{map}[$y], $x, 1 }
sub biome_at ($w, $x, $y) { $BY{ tile($w, $x, $y) } }
sub danger_at ($w, $x, $y) { max(1, ord(substr $w->{lvl}[$y], $x, 1) - 64) }
sub known_at ($w, $x, $y) { $x >= 0 && $y >= 0 && $x < $W && $y < $H && substr($w->{seen}[$y], $x, 1) eq '1' }
sub reveal_around ($w, $x, $y, $r) {    # returns sites newly found
    my @new;
    for my $b (max(0, $y - $r) .. min($H - 1, $y + $r)) {
        for my $a (max(0, $x - 2 * $r) .. min($W - 1, $x + 2 * $r)) {
            next if (($a - $x) / 1.6)**2 + ($b - $y)**2 > $r * $r + 1;
            substr($w->{seen}[$b], $a, 1) = '1';
            my $s = site_at($w, $a, $b);
            if ($s && !$s->{known}) { $s->{known} = 1; push @new, $s }
        }
    }
    return @new;
}
sub nearest_town ($w, $x, $y) { (sort { max(abs($a->{x} - $x), abs($a->{y} - $y)) <=> max(abs($b->{x} - $x), abs($b->{y} - $y)) } grep { $_->{t} eq 'T' && $_->{known} } @{ $w->{sites} })[0] }
# Land that has been won: {tame} holds rows of 0 and 1, like {seen}. It is drawn in the hero's own style.
sub tamed_at ($w, $x, $y) { $w->{tame} && $x >= 0 && $y >= 0 && $x < $W && $y < $H && substr($w->{tame}[$y], $x, 1) eq '1' ? 1 : 0 }
sub tame ($w, $x, $y, $r) {    # returns how many squares are newly won
    $w->{tame} ||= [map { '0' x $W } 1 .. $H];
    my $n = 0;
    for my $q (max(0, $y - $r) .. min($H - 1, $y + $r)) { for my $p (max(0, $x - 2 * $r) .. min($W - 1, $x + 2 * $r)) {
        next if tile($w, $p, $q) eq '~' || (($p - $x) / 1.7)**2 + ($q - $y)**2 > $r * $r * (.75 + (($p * 7 + $q * 13) % 5) / 10) + .5 || tamed_at($w, $p, $q);
        substr($w->{tame}[$q], $p, 1) = '1'; $n++;
        substr($w->{realm}[$q], $p, 1) = '0' if $w->{realm};
    } }
    reveal_around($w, $x, $y, $r);
    return $n;
}
# Land of the rival lords: {realm} holds rows of digits, 0 for nobody, else the lord's place in {lords} plus one.
sub realm_at ($w, $x, $y) { $w->{realm} && $x >= 0 && $y >= 0 && $x < $W && $y < $H ? substr($w->{realm}[$y], $x, 1) : 0 }
sub realm_size ($w, $who) { my $n = 0; $n += () = $_ =~ /$who/g for @{ $w->{realm} || [] }; $n }
sub seize ($w, $who, $x, $y, $r, $force = 0) {    # who: a digit. force: the hero's own land falls too. Returns squares gained
    $w->{realm} ||= [map { '0' x $W } 1 .. $H];
    my $n = 0;
    for my $q (max(0, $y - $r) .. min($H - 1, $y + $r)) { for my $p (max(0, $x - 2 * $r) .. min($W - 1, $x + 2 * $r)) {
        next if tile($w, $p, $q) eq '~' || (($p - $x) / 1.7)**2 + ($q - $y)**2 > $r * $r * (.75 + (($p * 7 + $q * 13) % 5) / 10) + .5 || realm_at($w, $p, $q) eq $who;
        if (tamed_at($w, $p, $q)) { next unless $force; substr($w->{tame}[$q], $p, 1) = '0' }
        substr($w->{realm}[$q], $p, 1) = $who; $n++;
    } }
    return $n;
}
sub lay_road ($w, $x, $y, $tx, $ty) {
    my $goal = sub ($p, $q) { $p == $tx && $q == $ty };
    my $path = bfs_path($x, $y, $goal, sub ($p, $q) { tile($w, $p, $q) !~ /[~^]/ }, $W, $H) || bfs_path($x, $y, $goal, sub ($p, $q) { tile($w, $p, $q) ne '~' }, $W, $H) or return 0;
    for (@$path) { my ($p, $q) = @$_; substr($w->{map}[$q], $p, 1) = '='; substr($w->{seen}[$q], $p, 1) = '1' }
    return scalar @$path;
}
# The nearest ground of one country that is wild enough to be worth claiming: { x, y, steps, lv }, or undef.
sub seek_land ($w, $sx, $sy, $biome) {
    for my $lo (6, 3, 1) {
        my $ok = sub ($x, $y) { biome_at($w, $x, $y) eq $biome && !$w->{at}{"$x,$y"} && danger_at($w, $x, $y) >= $lo && danger_at($w, $x, $y) <= 13 };
        my $found = { x => $sx, y => $sy, steps => 0, lv => danger_at($w, $sx, $sy) };
        return $found if $ok->($sx, $sy);
        my $p = bfs_path($sx, $sy, $ok, sub ($x, $y) { tile($w, $x, $y) ne '~' && (!$w->{at}{"$x,$y"} || site_at($w, $x, $y)->{done}) }, $W, $H) or next;
        my ($x, $y) = @{ $p->[-1] };
        return { x => $x, y => $y, steps => scalar @$p, lv => danger_at($w, $x, $y) };
    }
    return undef;
}
# A patch of the given country somewhere of middling danger, in a world that has none within reach.
sub stamp_land ($w, $biome) {
    for my $try (1 .. 2000) {
        my ($x, $y) = (5 + int rand $W - 10, 5 + int rand $H - 10);
        my $l = danger_at($w, $x, $y);
        next if tile($w, $x, $y) =~ /[~=]/ || (($l < 7 || $l > 11) && $try < 1500) || site_at($w, $x, $y);
        for my $q ($y - 2 .. $y + 2) { for my $p ($x - 3 .. $x + 3) { substr($w->{map}[$q], $p, 1) = $CODE{$biome} if tile($w, $p, $q) !~ /[~=]/ && (($p - $x) / 1.5)**2 + ($q - $y)**2 < 5 } }
        return 1;
    }
    return 0;
}
sub add_rift ($w, $lv) {    # a new dungeon opens somewhere suited to the hero's level
    for (1 .. 400) {
        my ($x, $y) = (4 + int rand $W - 8, 4 + int rand $H - 8);
        next if tile($w, $x, $y) =~ /[~=]/ || abs(danger_at($w, $x, $y) - $lv) > 4 || site_at($w, $x, $y);
        return _dungeon($w, $w->{map}, $x, $y, $lv);
    }
    return undef;
}

# ------------------------------------------------------------ dungeon floors
# Tiles: ' ' rock, '#' wall, '.' floor, '+' door, '<' up, '>' down, '$' chest, '~' fountain, '^' trap, 'B' boss's hoard.
# Kept by "x,y": {traps} hidden, {armed} found but live, {secret} doors that still look like wall,
# {chest} => { lock, trap, rich }. Only a secret door leads into its vault.
our ($DW, $DH) = (66, 30);
sub new_floor ($theme, $lv, $n, $last, $h, $boss = undef) {
    my @g = map { [(' ') x $DW] } 1 .. $DH;
    my @r;
    for (1 .. 140) {
        last if @r >= 9;
        my ($w, $hh) = (5 + int rand 10, 3 + int rand 5);
        my ($x, $y) = (1 + int rand($DW - $w - 2), 1 + int rand($DH - $hh - 2));
        next if grep { $x <= $_->{x} + $_->{w} + 1 && $_->{x} <= $x + $w + 1 && $y <= $_->{y} + $_->{h} + 1 && $_->{y} <= $y + $hh + 1 } @r;
        push @r, { x => $x, y => $y, w => $w, h => $hh, cx => $x + int($w / 2), cy => $y + int($hh / 2) };
    }
    for my $r (@r) { for my $y ($r->{y} .. $r->{y} + $r->{h} - 1) { $g[$y][$_] = '.' for $r->{x} .. $r->{x} + $r->{w} - 1 } }
    my $dig = sub ($a, $b) {
        my ($x, $y) = ($a->{cx}, $a->{cy});
        my $first = rand() < .5;
        for my $leg ($first ? qw(x y) : qw(y x)) {
            if ($leg eq 'x') { while ($x != $b->{cx}) { $x += $b->{cx} <=> $x; $g[$y][$x] = '.' if $g[$y][$x] eq ' ' } }
            else { while ($y != $b->{cy}) { $y += $b->{cy} <=> $y; $g[$y][$x] = '.' if $g[$y][$x] eq ' ' } }
        }
    };
    $dig->($r[$_ - 1], $r[$_]) for 1 .. $#r;
    $dig->(pick(@r), pick(@r)) for 1 .. 2;
    my (%secret, @vault);
    for (1 .. 2) { next unless chance(50); for (1 .. 150) {    # a room nothing else touches, behind a door in some wall
        my ($x, $y) = (1 + int rand($DW - 2), 1 + int rand($DH - 2));
        next unless $g[$y][$x] eq '.';
        my ($dx, $dy) = @{ pick([1, 0], [-1, 0], [0, 1], [0, -1]) };
        my ($w, $hh, $len) = (3 + int rand 4, 2 + int rand 3, 1 + int rand 3);
        my ($ex, $ey) = ($x + $dx * ($len + 2), $y + $dy * ($len + 2));    # where the passage enters it
        my $rx = $dx > 0 ? $ex : $dx < 0 ? $ex - $w + 1 : $ex - int rand $w;
        my $ry = $dy > 0 ? $ey : $dy < 0 ? $ey - $hh + 1 : $ey - int rand $hh;
        next if min($rx, $x + 2 * $dx) < 1 || min($ry, $y + 2 * $dy) < 1 || max($rx + $w, $x + 2 * $dx + 1) >= $DW || max($ry + $hh, $y + 2 * $dy + 1) >= $DH;
        next if $g[ $y + $dy ][ $x + $dx ] ne ' ';
        my @room = map { my $q = $_; map { [$_, $q] } $rx .. $rx + $w - 1 } $ry .. $ry + $hh - 1;
        my @c = (@room, map { [$x + $dx * ($_ + 1), $y + $dy * ($_ + 1)] } 1 .. $len);
        next if grep { my $c = $_; grep { ($g[ $c->[1] + $_->[1] ][ $c->[0] + $_->[0] ] // ' ') ne ' ' } [0, 0], @DIR } @c;
        $g[ $_->[1] ][ $_->[0] ] = '.' for @c;
        $secret{ ($x + $dx) . ',' . ($y + $dy) } = 1;
        push @vault, [grep { $_->[0] != $ex || $_->[1] != $ey } @room];
        last;
    } }
    for my $y (0 .. $DH - 1) { for my $x (0 .. $DW - 1) {
        next unless $g[$y][$x] eq ' ';
        $g[$y][$x] = '#' if grep { my ($a, $b) = ($x + $_->[0], $y + $_->[1]); $a >= 0 && $b >= 0 && $a < $DW && $b < $DH && $g[$b][$a] eq '.' } @DIR;
    } }
    my $spot = sub ($r) { for (1 .. 50) { my ($x, $y) = ($r->{x} + int rand $r->{w}, $r->{y} + int rand $r->{h}); return ($x, $y) if $g[$y][$x] eq '.' } return ($r->{cx}, $r->{cy}) };
    my $f = { n => $n, lv => $lv, last => $last ? 1 : 0, mon => [], traps => {}, secret => \%secret, chest => {}, x => $r[0]{cx}, y => $r[0]{cy} };
    $g[ $r[0]{cy} ][ $r[0]{cx} ] = '<';
    my $end = (sort { abs($b->{cx} - $r[0]{cx}) + 2 * abs($b->{cy} - $r[0]{cy}) <=> abs($a->{cx} - $r[0]{cx}) + 2 * abs($a->{cy} - $r[0]{cy}) } @r[1 .. $#r])[0];
    $g[ $end->{cy} ][ $end->{cx} ] = $last ? 'B' : '>';
    my @mid = grep { $_ != $r[0] } @r;
    # Chests and traps are walked around, so none may cut off a part of the floor.
    my $walk = sub {
        my %on = ("$r[0]{cx},$r[0]{cy}" => 1);
        my @q = ([$r[0]{cx}, $r[0]{cy}]);
        while (my $c = shift @q) { for (@DIR) { my ($p, $q) = ($c->[0] + $_->[0], $c->[1] + $_->[1]); next if $on{"$p,$q"} || $f->{traps}{"$p,$q"} || $g[$q][$p] =~ /[# \$]/; $on{"$p,$q"} = 1; push @q, [$p, $q] } }
        return scalar keys %on;
    };
    my $free = $walk->();
    my $clear = sub { my $n = $walk->(); return 0 if $n != $free - 1; $free = $n; return 1 };
    for (1 .. 2 + int rand 2) {
        my ($x, $y) = $spot->(pick(@mid));
        next unless $g[$y][$x] eq '.';
        $g[$y][$x] = '$';
        if ($clear->()) { $f->{chest}{"$x,$y"} = { lock => chance(40) ? 1 : 0, trap => chance(25) ? 1 : 0 } } else { $g[$y][$x] = '.' }
    }
    for my $v (@vault) {
        my ($x, $y) = @{ pick(@$v) };
        $g[$y][$x] = '$';
        $f->{chest}{"$x,$y"} = { lock => chance(55) ? 1 : 0, trap => chance(40) ? 1 : 0, rich => 1 };
        next unless chance(35);
        my ($c) = grep { $_->[0] != $x || $_->[1] != $y } shuffle @$v;
        my $foes = Wyrdhearth::Battle::random_foes(pick(@{ $DTHEME{$theme}{pool} }), $lv, Wyrdhearth::Battle::group_size($h, $lv));
        push @{ $f->{mon} }, { x => $c->[0], y => $c->[1], g => uc substr($foes->[0]{fam}, 0, 1), foes => $foes, awake => 0 };
    }
    if (chance(45)) { my ($x, $y) = $spot->(pick(@mid)); $g[$y][$x] = '~' if $g[$y][$x] eq '.' }
    for (1 .. 2 + int rand 3) { my ($x, $y) = $spot->(pick(@mid)); next if $g[$y][$x] ne '.' || $f->{traps}{"$x,$y"}; $f->{traps}{"$x,$y"} = 1; delete $f->{traps}{"$x,$y"} unless $clear->() }
    my %used;
    for my $r (@mid) {
        next unless $r == $end || chance(68);
        my ($x, $y) = $spot->($r);
        next if $used{"$x,$y"}++;
        my $foes = $r == $end && $last && $boss ? [$boss]
            : Wyrdhearth::Battle::random_foes(pick(@{ $DTHEME{$theme}{pool} }), $lv, Wyrdhearth::Battle::group_size($h, $lv));
        ($x, $y) = ($end->{cx} + ($end->{cx} > $r[0]{cx} ? -1 : 1), $end->{cy}) if $r == $end && $last && $boss;
        push @{ $f->{mon} }, { x => $x, y => $y, g => $foes->[0]{boss} ? '&' : uc substr($foes->[0]{fam}, 0, 1), foes => $foes, awake => 0 };
    }
    $f->{map} = [map { join '', @$_ } @g];
    $f->{seen} = [map { '0' x $DW } 1 .. $DH];
    return $f;
}
sub d_tile ($f, $x, $y) { $x < 0 || $y < 0 || $x >= $DW || $y >= $DH ? ' ' : substr $f->{map}[$y], $x, 1 }
sub d_seen ($f, $x, $y) { $x >= 0 && $y >= 0 && $x < $DW && $y < $DH && substr($f->{seen}[$y], $x, 1) eq '1' }
sub d_see ($f, $x0, $y0, $x1, $y1) {    # clear line between two points
    my ($dx, $dy) = ($x1 - $x0, $y1 - $y0);
    my $n = max(abs $dx, abs $dy) or return 1;
    for my $i (1 .. $n - 1) {
        my ($x, $y) = (int($x0 + $dx * $i / $n + .5), int($y0 + $dy * $i / $n + .5));
        return 0 if d_tile($f, $x, $y) =~ /[# ]/;
    }
    return 1;
}
sub d_light ($f, $r = 8) {    # mark everything visible from the hero as seen; returns the lit set
    my %lit;
    my ($x, $y) = @$f{qw(x y)};
    for my $b (max(0, $y - $r) .. min($DH - 1, $y + $r)) {
        for my $a (max(0, $x - $r - 3) .. min($DW - 1, $x + $r + 3)) {
            next if d_tile($f, $a, $b) eq ' ' || !d_see($f, $x, $y, $a, $b);
            $lit{"$a,$b"} = 1;
            substr($f->{seen}[$b], $a, 1) = '1';
        }
    }
    return \%lit;
}
sub monster_at ($f, $x, $y) { first { $_->{x} == $x && $_->{y} == $y } @{ $f->{mon} } }
# Monsters wake when they see you and walk toward you. Returns one that reaches you, if any.
sub step_monsters ($f, $stealth = 0) {
    my ($x, $y) = @$f{qw(x y)};
    for my $m (@{ $f->{mon} }) {
        my $d = max(abs($m->{x} - $x), abs($m->{y} - $y));
        if (!$m->{awake}) {
            $m->{awake} = 1 if $d <= 8 && !$m->{foes}[0]{boss} && d_see($f, $m->{x}, $m->{y}, $x, $y) && chance(max(8, 45 - $stealth));
            next;
        }
        return $m if $d <= 1;
        my @up = grep { $_->{hp} > 0 } @{ $m->{foes} };
        if (grep { delete $_->{st}{stun} } @up) { next }
        # Anything that has been shot at comes running, unless it is chilled.
        my $steps = $m->{rush} && !(grep { $_->{st}{chill} } @up) ? 3 : 1;
        next if !$m->{rush} && ($d > 12 || chance(20));
        my $p = bfs_path($m->{x}, $m->{y}, sub ($a, $b) { $a == $x && $b == $y }, sub ($a, $b) { d_tile($f, $a, $b) !~ /[# ]/ && !monster_at($f, $a, $b) }, $DW, $DH);
        next unless $p && @$p > 1;
        @$m{qw(x y)} = @{ $p->[ min($steps, @$p - 1) - 1 ] };
    }
    return undef;
}
1;
