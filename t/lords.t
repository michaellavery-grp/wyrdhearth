# Rival lords: arriving, choosing, building, fighting each other and you, one rule at a time.
use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib";
use Test::More;
use File::Temp 'tempdir';
use List::Util qw(sum0 max first);
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules;
use Wyrdhearth::World;
use Wyrdhearth::War qw(army_strength make_host host_strength lord_host);
use Wyrdhearth::Game;
use Wyrdhearth::UI;
srand($ENV{WYRD_SEED} || 21);
local $SIG{__WARN__} = sub { fail("warning: @_") };

my @keys;
sub game {    # a hero with a hold and an army, and four fresh rivals
    my ($lv, %o) = @_;
    my $g = Wyrdhearth::Game->new(dir => tempdir(CLEANUP => 1), pause => 0, ui => Wyrdhearth::UI::Fake->new(24, 80, sub { @keys ? shift @keys : 'ENTER' }));
    my $h = new_hero(name => 'Test', race => $o{race} || pick(@RACES), cls => $o{cls} || pick(@CLASSES), attr => { map { $_ => 14 } @ATTR });
    my $w = new_world(1 + int rand 500);
    $h->{lvl} = $lv;
    $h->{ret} = { n => 6, xp => 4 };
    @$h{qw(hp fp)} = @{ derive($h) }{qw(hp fp)};
    my $S = $g->{S} = { h => $h, w => $w, x => $w->{start}[0], y => $w->{start}[1], day => 20, hour => 10, id => 't', log => [], quests => [], shop => {}, board => {}, home => 0, calm => 0, ms => {}, dun => undef };
    if ($lv >= 15) {
        my $at = seek_land($w, $S->{x}, $S->{y}, 'hills') || seek_land($w, $S->{x}, $S->{y}, 'forest');
        $h->{found} = { biome => 'hills', step => 7, kin => 2, done => 1, heart => 1, site => scalar @{ $w->{sites} } };
        add_site($w, t => 'H', x => $at->{x}, y => $at->{y}, n => 'Testhold', lv => 1, known => 1);
        $h->{hold} = { type => 'lodge', name => 'Testhold', x => $at->{x}, y => $at->{y}, rooms => { walls => 1, hall => 1 }, garrison => 4, stash => [], coffer => 1000, raids => 0, next => 9999, army => { t1 => 40, t2 => 20 } };
        $g->tame_land; $g->war_state;
    }
    $g->lords_daily;
    return ($g, $h, $w, $S);
}
# --- arrival
{
    my ($g) = game(5);
    is(scalar(my @l = $g->lords), 0, 'nobody minds a hero of level 5');
    @keys = ('ENTER'); $g->lords_screen;
}
for (1 .. 8) {
    my ($g, $h, $w, $S) = game(9);
    my @l = $g->lords;
    is(scalar @l, 4, 'four of them');
    for my $k (qw(cls col name)) { my %s = map { $_->{$k} => 1 } @l; is(scalar keys %s, 4, "each with their own $k") }
    ok(!(grep { biome_at($w, $_->{x}, $_->{y}) eq 'sea' } @l), 'on dry land');
    ok(@{ $S->{news} } == 1, 'and you are told');
}
for my $c (@CLASSES) {    # tables
    my $T = $LORD{$c};
    ok($T && @{ $T->{by} } >= 4 && @{ $T->{hail} } > 1 && @{ $T->{scorn} } > 1 && $T->{spell}, "$c lords have something to say");
    like(join('', @{ $T->{by} }, @{ $T->{hail} }, @{ $T->{scorn} }, $T->{is}), qr/^[\x20-\x7e]+$/, 'in ASCII');
    ok($RETAINER{ $CLASS{$c}{style} } && $SPRITE{ $RETAINER{ $CLASS{$c}{style} }[0] }, 'and a household');
}
# --- armies of every people and craft
for my $r (@RACES) { for my $c (@CLASSES) {
    my $s = 300 + rand 4000;
    my $host = lord_host({ name => 'Foe', race => $r, cls => $c, lvl => 15, up => 1 }, $s);
    my $x = host_strength($host) / $s;
    ok($x > .75 && $x < 1.3, "an army of $r $c is as strong as it should be") or diag($s, ' ', host_strength($host));
} }
# --- the ground belongs to one at a time
{
    my ($g, $h, $w) = game(9);
    delete $w->{tame};
    my ($x, $y) = @{ $w->{start} };
    cmp_ok(seize($w, 2, $x, $y, 4), '>', 10, 'a lord takes land'); is(realm_at($w, $x, $y), 2);
    my $n = realm_size($w, 2);
    tame($w, $x, $y, 2); is(realm_at($w, $x, $y), 0, 'you take some of it back'); ok(tamed_at($w, $x, $y)); cmp_ok(realm_size($w, 2), '<', $n);
    seize($w, 1, $x, $y, 4); ok(tamed_at($w, $x, $y), 'what is yours is not taken quietly');
    seize($w, 1, $x, $y, 4, 1); ok(!tamed_at($w, $x, $y) && realm_at($w, $x, $y) == 1, 'only by force');
}
# --- two hundred days without you
for my $try (1 .. 3) {
    my ($g, $h, $w, $S) = game($try == 1 ? 10 : 16);
    my ($holds, $bad, $same, $close) = (0, 0, 0, 0);
    for my $d (1 .. 200) {
        $g->pass(3) for 1 .. 8;
        $g->siege_due;
        for my $l ($g->lords) {
            $bad++ if biome_at($w, $l->{x}, $l->{y}) eq 'sea' || $l->{str} < 1 || $l->{gold} < 0 || @{ $l->{bag} } > 4;
            my $k = $l->{hold} or next;
            my $s = site_at($w, $k->{x}, $k->{y});
            $bad++ unless $s && $s->{t} eq 'L' && $s->{lord} == $l->{i} && !$s->{done} && $k->{l} >= 1 && $k->{l} <= 3;
        }
        my @l = $g->lords; my %aim;
        $aim{"$_->{goal}{x},$_->{goal}{y}"}++ for grep { $_->{goal} && $_->{goal}{k} eq 'delve' } @l;
        $same++ if grep { $_ > 1 } values %aim;
        my @k = map { $_->{hold} || () } @l;
        for my $i (0 .. $#k) { for my $j (0 .. $i - 1) { $close++ if max(abs($k[$i]{x} - $k[$j]{x}), abs($k[$i]{y} - $k[$j]{y})) < 9 } }
        $holds = max($holds, scalar grep { $_->{hold} } $g->lords);
    }
    is($same, 0, 'no two of them chase the same dungeon'); is($close, 0, 'nor build side by side');
    is($bad, 0, 'the land stays in order'); cmp_ok($holds, '>', 1, "they build ($holds holds)");
    cmp_ok(scalar(grep { $_->{t} eq 'D' && !$_->{done} } @{ $w->{sites} }), '>', 5, 'and leave you some dungeons');
    ok(!(grep { $_ < 1 } values %{ ($h->{hold} || {})->{army} || {} }), 'no empty stacks');
    $g->store; my ($re) = $g->{save}->list; is_deeply($re->[1]{lords}, $S->{lords}, 'all of it can be saved');
}
# --- somebody marches on you
sub marching { my ($g, $h, $w, $S) = game(16); my $l = $S->{lords}[0]; $l->{str} = 3000; $l->{regard} = -50; $S->{lw}{calm} = 0; $l->{goal} = { k => 'hero', x => $h->{hold}{x}, y => $h->{hold}{y}, path => [] }; return ($g, $h, $w, $S, $l) }
{
    my ($g, $h, $w, $S, $l) = marching();
    $S->{x}++ if $g->at_home;
    $l->{str} = 9000; $g->_lord_step($l);
    ok(!defined $S->{siege}, 'nobody waits at the gate if you are out'); cmp_ok($h->{hold}{coffer}, '<', 1000, 'the coffer suffers');
    is(sum0(map { $h->{hold}{rooms}{$_} || 0 } @ROOMS), 1, 'and so does a room'); cmp_ok($S->{lw}{calm}, '>', $S->{day} + 10, 'then there is a pause');
    ($g, $h, $w, $S, $l) = marching(); $S->{x}++ if $g->at_home; $l->{str} = 60; $g->_lord_step($l);
    cmp_ok($h->{hold}{coffer}, '>', 1000, 'a weak lord only leaves spoils');
    ($g, $h, $w, $S, $l) = marching(); @$S{qw(x y)} = @{ $h->{hold} }{qw(x y)}; $g->_lord_step($l);
    is($S->{siege}, 0, 'if you are in, they wait for you'); $h->{gold} = 1e5; @keys = ('2'); $g->siege_due;
    ok(!defined $S->{siege} && $h->{gold} < 1e5 && !$g->at_war($l), 'they can be paid to go');
    ($g, $h, $w, $S, $l) = marching(); $l->{truce} = $S->{day} + 5; $g->_lord_step($l); ok(!defined $S->{siege} && $h->{hold}{coffer} == 1000, 'a truce is kept');
}
# --- taking a hold
for my $what (0, 1) {
    my ($g, $h, $w, $S) = game(17);
    my $l = $S->{lords}[1];
    for (1 .. 400) { last if $l->{hold}; $g->pass(3) }
    ok($l->{hold}, 'a lord settles') or next;
    my ($x, $y) = @{ $l->{hold} }{qw(x y)};
    $S->{news} = []; my $n = sum0(map { tr/1// } @{ $w->{tame} });
    @keys = $what ? ('DOWN', 'ENTER') : (); $g->_taken($l); @keys = ();
    if ($what) {
        ok($l->{gone} && !site_at($w, $x, $y) && !realm_size($w, 2), 'turned out: the hold and the land are gone');
        cmp_ok(sum0(map { tr/1// } @{ $w->{tame} }), '>', $n + 20, 'and are yours');
        $S->{day} = $l->{gone}; $g->lords_daily; is(scalar(my @x = $g->lords), 4, 'in time somebody else comes');
    } else {
        ok($l->{vassal} && $l->{hold} && !$g->at_war($l), 'sworn: the hold stays, and is at peace with you');
        my ($c, $t) = ($h->{hold}{coffer}, $h->{hold}{army}{t1}); $g->_levy($l); ok($h->{hold}{coffer} > $c && $h->{hold}{army}{t1} > $t, 'gold and soldiers come');
        $_->{vassal} = 1 for @{ $S->{lords} }[2, 3]; $g->_high_lord; ok($S->{ms}{high}, 'three oaths make a High Lord');
    }
}
# --- walls
for my $side (qw(walls fwalls)) {
    my ($g, $h) = game(17);
    my $b = Wyrdhearth::War->new(h => $h, army => { t1 => 60 }, host => lord_host({ name => 'Foe', race => 'orc', cls => 'warrior', lvl => 15 }, 700), $side => 2);
    my @k = keys %{ $b->{brick} };
    is(scalar @k, 6, 'the wall goes from edge to edge'); is(scalar(grep { $b->{rock}{$_} == 4 } @k), 1, 'with one gate');
    my ($out) = grep { !$_->{fl}{fly} } $b->all(1 - $b->{siege});
    ok($out, 'somebody stands outside');
    my $wx = (split /,/, $k[0])[0];
    ok(!(grep { my ($x) = split /,/; $out->{x} < $wx ? $x >= $wx : $x <= $wx } keys %{ $b->reach($out, 99) }), 'and cannot walk in');
    like($b->autoplay, qr/^(?:won|lost|fled)$/, 'but a siege ends'); 
}
{    # breaking it by hand
    my ($g, $h) = game(17);
    my $b = Wyrdhearth::War->new(h => $h, army => { t5 => 40 }, host => lord_host({ name => 'Foe', race => 'dwarf', cls => 'cleric', lvl => 15 }, 700), alone => 1, fwalls => 1);
    my $s = $b->ready; my $fell = 0;
    for (1 .. 60) { $s = $b->ready or last; if ($s->{side}) { $b->act('defend'); next }
        my ($k) = grep { my %q; @q{qw(x y)} = split /,/; $b->stand($s, \%q, $b->reach($s)) } sort keys %{ $b->{brick} };
        if ($k) { my ($x, $y) = split /,/, $k; ok(!$b->act('break', x => 0, y => 0), 'there is no wall there'); ok($b->act('break', x => $x, y => $y), 'they batter the wall'); $fell = !defined $b->{rock}{$k}; last }
        $b->act('move', x => $s->{x} + 1, y => $s->{y}) || $b->act('move', x => $s->{x} + 1, y => ($s->{y} + 1) % 6) || $b->act('defend') }
    ok($fell, 'and it falls');
}
# --- talk
{
    my ($g, $h, $w, $S) = game(12);
    my $l = $S->{lords}[2]; $l->{regard} = 0; $h->{gold} = 5000;
    @keys = ('2', '2', 'ESC'); $g->_parley($l); is($l->{regard}, 30, 'gifts are remembered'); ok(!$g->at_war($l), 'friends do not march on friends');
    my ($win, $n) = (0, 400); for (1 .. $n) { my ($won) = Wyrdhearth::Game::clash(1000, 1000); $win += $won } ok($win > .3 * $n && $win < .75 * $n, "even forces, even odds ($win of $n)");
    my ($won, $p, $q) = Wyrdhearth::Game::clash(5000, 500); ok($won && $p < .1 && $q >= .5, 'numbers tell');
}
done_testing();
