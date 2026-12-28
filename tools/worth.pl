#!/usr/bin/perl
# Checks item_score against simulated fights: what each bonus is said to be worth, and what it is worth.
# worth.pl [race,class,level] [fights per bonus]
use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib";
use Wyrdhearth::Data;
use Wyrdhearth::Rules;
use Wyrdhearth::Battle;

my ($who, $n) = (shift || 'orc,warrior,7', shift || 4000);
my ($race, $cls, $l) = split /,/, $who;
srand 5;
my $h = new_hero(name => 'T', race => $race, cls => $cls, attr => { map { $_ => 13 } @ATTR });
$h->{attr}{ $CLASS{$cls}{key} } += 3 + $l;
$h->{lvl} = $l;
for (1 .. 45) { my $it = make_item($l, roll_rarity($l), hero => $h); $h->{gear}{ best_slot($h, $it) } = $it if is_upgrade($h, $it) }

sub wearing ($$) {    # the hero with extra bonuses and perhaps another weapon element
    my ($b, $el) = @_;
    my %g = (%{ $h->{gear} }, extra => { slot => 'ring', b => $b, plus => 0 });
    $g{weapon} = { %{ $g{weapon} }, el => $el } if $el;
    return { %$h, gear => \%g, con => {} };
}
sub odds {    # log odds of winning
    my ($b, $el, $k, $n) = @_;
    my ($won, @biome) = (0, sort keys %MONSTER);
    for (1 .. $n) {
        my $t = wearing($b, $el);
        my $d = derive($t);
        @$t{qw(hp fp)} = @$d{qw(hp fp)};
        my $f = Wyrdhearth::Battle::random_foes($biome[ rand @biome ], $l, 2);
        for (@$f) { $_->{hp} = $_->{mhp} = int($_->{hp} * $k); $_->{dmg} *= $k }
        $won++ if Wyrdhearth::Battle->new($t, $f)->autoplay eq 'won';
    }
    my $p = clamp($won / $n, .001, .999);
    return log($p / (1 - $p));
}
sub says { my $t = wearing($_[0], $_[1]); log(item_score($t, $t->{gear}{weapon}, 'weapon')) }

my ($lo, $hi) = (.5, 6);    # foes strong enough to win half the time
for (1 .. 9) { my $m = ($lo + $hi) / 2; odds({}, undef, $m, 500) > 0 ? ($lo = $m) : ($hi = $m) }
my $k = ($lo + $hi) / 2;
my ($b0, $s0) = (odds({}, undef, $k, 2 * $n), says({}, undef));
my $slope = (odds({ pow => 25 }, undef, $k, 2 * $n) - $b0) / (says({ pow => 25 }, undef) - $s0);
printf "%s. Percent of strength, noise about +-%.1f\n", $who, 100 * 2.5 / sqrt($n) / $slope;
for my $s (grep { !/gold|xp/ } sort keys %AFFIX) {
    my $v = 2 * int($AFFIX{$s}[1] + $AFFIX{$s}[2] * $l + .5);
    printf "%-7s +%-3d says %5.1f  fights %5.1f\n", $s, $v, 100 * (says({ $s => $v }, undef) - $s0), 100 * (odds({ $s => $v }, undef, $k, $n) - $b0) / $slope;
}
my ($e0, $p0) = (odds({}, 'phys', $k, $n), says({}, 'phys'));
printf "%-12s says %5.1f  fights %5.1f\n", $_, 100 * (says({}, $_) - $p0), 100 * (odds({}, $_, $k, $n) - $e0) / $slope for qw(fire frost storm holy shadow nature arcane);
