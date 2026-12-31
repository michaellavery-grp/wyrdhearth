# Guilds, land that changes as it is won, and the battle engine, checked one rule at a time.
use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib";
use Test::More;
use File::Temp 'tempdir';
use List::Util qw(sum0);
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules;
use Wyrdhearth::World;
use Wyrdhearth::Battle;
use Wyrdhearth::War qw(unit army_size army_strength make_host host_strength);
use Wyrdhearth::Game;
use Wyrdhearth::UI;
srand($ENV{WYRD_SEED} || 11);
local $SIG{__WARN__} = sub { fail("warning: @_") };

my @keys;
sub game {
    my ($race, $cls, $lv) = @_;
    my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { @keys ? shift @keys : 'ENTER' });
    my $g = Wyrdhearth::Game->new(dir => tempdir(CLEANUP => 1), pause => 0, ui => $ui);
    my $h = new_hero(name => 'Test', race => $race, cls => $cls, attr => { map { $_ => 14 } @ATTR });
    my $w = new_world(42);
    $h->{lvl} = $lv;
    $h->{ret} = { n => 6, xp => 4 } if $lv >= $CALLING_LEVEL;
    @$h{qw(hp fp)} = @{ derive($h) }{qw(hp fp)};
    $g->{S} = { h => $h, w => $w, x => $w->{start}[0], y => $w->{start}[1], day => 20, hour => 10, id => 't', log => [], quests => [], shop => {}, board => {}, home => 0, calm => 0, ms => {}, dun => undef };
    return ($g, $h, $w);
}
# --- tables
for my $r (@RACES) { for my $c (@CLASSES) {
    my $l = $HOMELAND{$r}{$c};
    ok($l && $WILD{ $l->[0] } && @{ $WILD{ $l->[0] } } >= 3 && $HEART{ $l->[1] }{land} && $CLAIMANT{ $l->[0] } && $KIN{ $l->[0] }, "a homeland for a $r $c");
} }
for my $k (sort keys %HEART) { my ($t, $c) = @{ $HEART{$k}{land} }; ok($t !~ /[^ -~]/ && length($t) >= 2 && length $c, "$k land can be drawn") }
for my $c (@CLASSES) { my $q = $GUILD{$c}; ok($q && @{ $q->[1] } == @GUILD_AT && !(grep { length > 19 } @{ $q->[1] }), "a guild for the $c") }
# --- guilds
{
    my ($g, $h) = game('dwarf', 'warrior', 4);
    ok(!guild_due($h), 'no trial before level 5');
    my $d = derive($h);
    $h->{lvl} = 5; ok(guild_due($h), 'a trial at level 5');
    $h->{lvl} = 4; $h->{guild} = 1; my $e = derive($h);
    is($e->{hp} - $d->{hp}, 5, 'a rank gives health'); is(guild_title($h), 'Sergeant');
    $h->{guild} = 4; $h->{lvl} = 20; ok(!guild_due($h), 'nothing above the top');
    no warnings 'redefine';
    for my $win (1, 0) {
        my ($g2, $h2) = game('human', 'necromancer', 5);
        my $n = 0;
        local *Wyrdhearth::Fight::run = sub { my ($gg, $f, %o) = @_; $n++; ok($o{alone}, 'a trial is stood alone'); my $b = Wyrdhearth::Battle->new($gg->h, $f, %o); if ($win) { $_->{hp} = 0 for @$f } else { $gg->h->{hp} = 0 } $b };
        @keys = ('UP', 'ENTER'); $h2->{gold} = 50; $g2->_trial; @keys = ();
        is($n, 1, 'the trial takes place');
        is(guild_rank($h2), $win, $win ? 'a trial won' : 'a trial lost');
        cmp_ok($h2->{hp}, '>', 0, 'nobody dies of it');
        is($h2->{gold}, 50, 'the master is not robbed'); ok(!$h2->{ret}, 'nor raised');
    }
    my ($g3, $h3, $w3) = game('human', 'mage', 12);
    $h3->{guild} = 2;
    @keys = ('ENTER', 'ESC'); $g3->_commissions; @keys = ();
    my $q = $g3->{S}{quests}[0];
    ok($q && $q->{k} eq 'clear', 'a commission is an ordinary task');
    is($q->{gold}, int((40 + 22 * $q->{lv}) * 1.2), 'and rank raises the pay');
    ok(!(grep { $_->{k} eq 'clear' } $g3->_offers($w3->{sites}[0], 0)), 'the notice board has no dungeons');
    $w3->{sites}[ $q->{site} ]{done} = 1; my $gold = $h3->{gold};
    @keys = ('ESC') x 60; $g3->guild; @keys = ();
    ok($h3->{gold} >= $gold + $q->{gold} && !@{ $g3->{S}{quests} }, 'the guild pays');
}
# --- won land
{
    my ($g, $h, $w) = game('elf', 'ranger', 10);
    my ($x, $y) = @{ $g->{S} }{qw(x y)};
    my $map = join "\n", @{ $w->{map} };
    is(tamed_at($w, $x, $y), 0, 'wild to begin with');
    my $n = tame($w, $x, $y, 3);
    ok($n > 10 && tamed_at($w, $x, $y), "$n squares won");
    is(tame($w, $x, $y, 3), 0, 'and not won twice');
    is(join("\n", @{ $w->{map} }), $map, 'the country underneath is unchanged');
    ok(!(grep { length != length $w->{map}[0] } @{ $w->{tame} }), 'rows keep their width');
    tame($w, 0, 0, 5); tame($w, $W - 1, $H - 1, 5); pass('the edges of the world');
    my $sea = 0; for my $q (0 .. $H - 1) { for my $p (0 .. $W - 1) { $sea++ if tile($w, $p, $q) eq '~' && tamed_at($w, $p, $q) } } is($sea, 0, 'nobody tames the sea');
    my ($t) = grep { $_->{t} eq 'T' && ($_->{x} != $x || $_->{y} != $y) } @{ $w->{sites} };
    if (lay_road($w, $x, $y, $t->{x}, $t->{y})) { is(tile($w, $t->{x}, $t->{y}), '=', 'a road arrives') }
}
# --- the level gate, and a homeland for everyone
for my $r (@RACES) {
    my ($g, $h, $w) = game($r, pick(@CLASSES), 9);
    $g->found_check; ok($h->{found} && !$h->{found}{charter}, "the $r is sent to the guild");
    is($g->found_short, 'see your guild'); my $a = $g->found_aim; ok(defined $a->{x}, 'and knows the way');
    $g->_charter; $a = $g->found_aim;
    ok(defined $a->{x} && biome_at($w, @$a{qw(x y)}) eq $h->{found}{biome}, "there is $h->{found}{biome} in this world");
    $h->{lvl} = 14; $h->{xp} = 1e6; is(gain_xp($h, 1), 0, 'held at 14'); $h->{found}{done} = 1; cmp_ok(gain_xp($h, 0), '>', 0, 'then released');
}
# --- the field
for my $try (1 .. 12) {
    my ($g, $h) = game(pick(@RACES), pick(@CLASSES), 16);
    $h->{hold} = { type => 'lodge', name => 'X', tent => $try % 4, bolt => $try % 3, dw => {}, rooms => {} };
    $h->{found} = { biome => 'forest', kin => 2, done => 1, heart => 1 };
    my %army = (t1 => 30 + int rand 60, t2 => 20, cls => 3);
    my %was = %army;
    my $host = make_host(pick(sort keys %WILD), army_strength($h, \%army) * (.5 + rand));
    my $foes = sum0(map { $_->[1] } @{ $host->{units} });
    my $w = Wyrdhearth::War->new(h => $h, army => \%army, host => $host);
    my $end = $w->autoplay;
    like($end, qr/^(?:won|lost)$/, "a battle ends ($end, round $w->{round})");
    my $r = $w->finish;
    ok(!(grep { ($r->{lost}{$_} || 0) < 0 || ($r->{lost}{$_} || 0) > $was{$_} } keys %was), 'nobody dies twice');
    ok($r->{slain} >= 0 && $r->{slain} <= $foes, 'on either side');
    is($r->{slain}, $foes, 'a won field is empty') if $end eq 'won';
    is(sum0(map { $r->{lost}{$_} || 0 } keys %was), sum0(values %was), 'a lost one too') if $end eq 'lost' && !$h->{hold}{tent};
    is_deeply(\%army, \%was, 'the engine leaves the rolls alone');
}
done_testing();
