#!/usr/bin/env perl
# Plays thousands of fights with a simple bot and prints, per class and level:
# win % / % of health left after an ordinary fight, with typical gear.
use strict; use warnings;
use FindBin; use lib "$FindBin::Bin/../lib";
use Wyrdhearth::Data; use Wyrdhearth::Rules; use Wyrdhearth::Battle;
my $n = shift || 200;
my @only = @ARGV;   # modes to run; default all
sub hero {
    my ($cls, $lv) = @_;
    my $h = new_hero(name => 'T', race => 'human', cls => $cls, attr => { map { $_ => 11 } @ATTR });
    $h->{attr}{ $CLASS{$cls}{key} } += 3;
    for my $l (2 .. $lv) {
        $h->{lvl} = $l; raise_attr($h, $l % 3 ? $CLASS{$cls}{key} : 'vig');
        for (1 .. 5) { my $it = make_item($l, roll_rarity($l), hero => $h); $h->{gear}{ best_slot($h, $it) } = $it if is_upgrade($h, $it) }
        $h->{gear}{body} = make_garb($h) if $l == $GARB_LEVEL;
        $h->{gear}{weapon} = make_relic($h) if $l == $RELIC_LEVEL;
    }
    if ($lv >= $CALLING_LEVEL) { $h->{ret} = { n => 0, xp => ($lv - 9) * 8 }; $h->{ret}{n} = int(.7 * calling_cap($h)) }
    my $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)};
    $h->{con} = { heal1 => 1 };
    return $h;
}
sub row {
    my ($mode, $c, @lv) = @_;
    my $line = sprintf '%-12s', $c;
    for my $lv (@lv) {
        my ($w, $hp, $rd) = (0, 0, 0);
        for (1 .. $n) {
            my $h = hero($c, $lv);
            $h->{con} = { heal2 => 3, heal3 => 1, focus => 2 } if $mode !~ /normal|open|pet/;
            $h->{pet} = new_pet($h, roll_pet($PET_FROM{$c} ? $c : 'shop')) if $mode eq 'pet' && $lv > 2;
            my $foes = $mode =~ /normal|open|pet/
                ? Wyrdhearth::Battle::random_foes((sort keys %MONSTER)[ rand keys %MONSTER ], $lv, Wyrdhearth::Battle::group_size($h, $lv))
                : [Wyrdhearth::Battle::make_warden($mode eq 'king' ? 'king' : 'forest', $mode eq 'king' ? 20 : $lv)];
            my $bt = Wyrdhearth::Battle->new($h, $foes, open => $mode eq 'open');
            $w++ if $bt->autoplay eq 'won';
            $rd += $bt->{round};
            $hp += ($h->{hp} > 0 ? $h->{hp} : 0) / $bt->{d}{hp};
        }
        $line .= sprintf ' %3d/%2d/%2d', 100 * $w / $n, 99 * $hp / $n, $rd / $n;
    }
    return "$line\n";
}
# One process per class, so a run takes seconds; output is printed in class order.
for my $mode (@only ? @only : ('normal', 'open', 'pet', 'warden', 'king')) {
    my @lv = $mode =~ /normal|open|pet/ ? (1, 2, 4, 7, 10, 14, 18, 20) : $mode eq 'warden' ? (10, 13, 16, 18) : (18, 20);
    printf "%-12s%s\n", $mode, join '', map { sprintf '%10s', "L$_" } @lv;
    my @kids;
    for my $c (@CLASSES) {
        my $pid = open(my $out, '-|') // die "fork: $!";
        if (!$pid) { srand(7 + length $c); print row($mode, $c, @lv); exit }
        push @kids, $out;
    }
    for my $k (@kids) { print <$k>; close $k }
}
