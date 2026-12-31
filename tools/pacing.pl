#!/usr/bin/env perl
# Simulates a career: fights at one's own level, rests in town when hurt, buys draughts.
# Prints, per class, fights needed to reach milestones, deaths, and gold in hand.
use strict; use warnings; use FindBin; use lib "$FindBin::Bin/../lib";
use Wyrdhearth::Data; use Wyrdhearth::Rules; use Wyrdhearth::Battle;
my @kids;
for my $c (@CLASSES) { my $pid = open(my $o, '-|') // die; if (!$pid) { srand 3; print run($c); exit } push @kids, $o }
printf "%-12s %s\n", 'class', join ' ', map { sprintf '%20s', "L$_ fights/deaths/gold" } 5, 9, 15, 20;
for (@kids) { print <$_> }
sub run {
    my $c = shift; my %t; my $runs = 12;
    for (1 .. $runs) {
        my $h = new_hero(name => 'T', race => 'human', cls => $c, attr => { map { $_ => 12 } @ATTR }); $h->{attr}{ $CLASS{$c}{key} } = 15; $h->{found} = { done => 1 };    # the Founding is not simulated
       
        my ($f, $dead) = (0, 0); my %hit;
        while ($h->{lvl} < 20) {
            my $lv = $h->{lvl};
            my $b = Wyrdhearth::Battle->new($h, Wyrdhearth::Battle::random_foes((sort keys %MONSTER)[ rand keys %MONSTER ], $lv, Wyrdhearth::Battle::group_size($h, $lv)));
            my $e = $b->autoplay; my $r = $b->finish; $f++;
            my $rest = $h->{hp} < derive($h)->{hp} * .5;
            if ($e eq 'dead') { $dead++; $h->{gold} = int $h->{gold} * .75; $rest = 1 }
            my $up = gain_xp($h, int $r->{xp} * 1.35);    # tasks, hoards and events add about a third
            for (1 .. $up) { raise_attr($h, $CLASS{$c}{key}) }
            $h->{gold} += int 6 * $lv if chance(50);
            if ($h->{lvl} >= 9 && !$h->{ret}) { $h->{ret} = { n => 4, xp => 0 } }
            if (chance(30)) { my $it = make_item($lv, roll_rarity($lv), hero => $h); if (is_upgrade($h, $it)) { $h->{gear}{ best_slot($h, $it) } = $it } else { $h->{gold} += sell_price($h, $it) } }
            if ($h->{lvl} >= 8 && $h->{gear}{body}{r} < 4) { $h->{gear}{body} = make_garb($h) }
            if ($h->{lvl} >= 10 && !$hit{relic}++) { $h->{gear}{weapon} = make_relic($h) }
            if ($rest) { party_rest($h); my $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)}; $h->{gold} -= 3 + 2 * $lv if $h->{gold} > 40; $h->{gold} -= wages($h); $h->{gold} = 0 if $h->{gold} < 0;
                while (($h->{con}{heal1} || 0) < 3 && $h->{gold} > 40) { $h->{gold} -= 18; add_con($h, 'heal1') }
                if ($h->{ret}) { while ($h->{gold} > 300 && join_retinue($h)) { $h->{gold} -= 18 + 6 * $lv } } }
            for (5, 9, 15, 20) { if ($h->{lvl} >= $_ && !$hit{$_}++) { $t{$_}[0] += $f; $t{$_}[1] += $dead; $t{$_}[2] += $h->{gold} } }
        }
    }
    return sprintf "%-12s %s\n", $c, join ' ', map { sprintf '%20s', sprintf '%d/%.1f/%d', map { $_ / $runs } @{ $t{$_} } } 5, 9, 15, 20;
}
