# The battlefield screen at every size: nothing drawn outside it, no warnings, and what happens shown on the field and not in a log.
use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib";
use Test::More;
use File::Temp 'tempdir';
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules;
use Wyrdhearth::War qw(make_host lord_host);
use Wyrdhearth::Field;
use Wyrdhearth::Game;
use Wyrdhearth::UI;
srand($ENV{WYRD_SEED} || 5);
local $SIG{__WARN__} = sub { fail("warning: @_") };

for my $k (sort keys %SPRITE) {
    my @s = @{ $SPRITE{$k} };
    is(join(' ', map { length } @s), '5 5 1 6 6 6', "$k is drawn small, as a letter, and large");
    ok(!(grep { /[^\x20-\x7e]/ } @s), 'in ASCII');
}
my $n = 0;
for my $size (grep { !$ENV{WYRD_COLS} || $_->[1] == $ENV{WYRD_COLS} } [24, 80], [25, 92], [30, 100], [36, 124], [44, 178], [60, 220]) {
    for my $wall ('', 'walls', 'fwalls') {
        my ($keys, $seen, $log) = (0, 0, 0);
        my ($g, $w);
        my $ui = Wyrdhearth::UI::Fake->new(@$size, sub {
            my ($s, $ms) = @_;
            if ($w && $w->{round}) { $seen++; my $t = $s->text; $log++ if grep { length > 12 && index($t, $_) >= 0 && !/ for \d+ rounds|^Nobody needs/ } @{ $w->{log} }[1 .. $#{ $w->{log} }] }
            return '' if $ms >= 0;
            return 'ENTER' if $w && $w->over;
            return ++$keys % 2 ? 'a' : 'ESC' if $keys > 40;    # ESC in case a menu is open
            ++$keys;
            return pick(qw(ENTER ENTER ENTER TAB d w v g UP LEFT c ?));
        });
        $g = Wyrdhearth::Game->new(dir => tempdir(CLEANUP => 1), pause => 1, ui => $ui);
        my $h = new_hero(name => 'Test', race => pick(@RACES), cls => pick(@CLASSES), attr => { map { $_ => 14 } @ATTR });
        $h->{lvl} = 16;
        $h->{ret} = { n => 6, xp => 4 };
        $h->{hold} = { type => 'lodge', name => 'X', tent => 1, bolt => 1, dw => {}, rooms => {} };
        @$h{qw(hp fp)} = @{ derive($h) }{qw(hp fp)};
        $g->{S} = { h => $h, log => [] };
        my $b = (sort keys %WILD)[ $n++ % keys %WILD ];
        my $host = $wall ? lord_host({ name => 'Foe', race => 'orc', cls => pick(@CLASSES), lvl => 15 }, 700) : make_host($b, 900);
        $host->{ground} = $b;
        $w = Wyrdhearth::War->new(h => $h, army => { t1 => 50, t2 => 20, t4 => 3 }, host => $host, $wall ? ($wall => 2) : ());
        $w->say('They are coming.');
        my $name = "$size->[1]x$size->[0]" . ($wall ? " $wall" : '');
        like(Wyrdhearth::Field::run($g, $w), qr/^(?:won|lost|fled)$/, "$name: a battle is played to its end");
        is_deeply($ui->{over}, {}, 'nothing is drawn off the screen');
        cmp_ok($seen, '>', 20, 'it was watched');
        cmp_ok($log, '<=', $keys, 'no log beside the field, only when asked for with g');
    }
}
{    # outside the walls, Tab finds the gate and Enter batters it
    my ($w, $left, @did);
    my $ui = Wyrdhearth::UI::Fake->new(30, 100, sub {
        my ($s, $ms) = @_;
        return '' if $ms >= 0;
        return 'ENTER' if $w->over;
        my ($gate) = Wyrdhearth::Field::gate($w);
        die "enough\n" if !$gate;
        $left //= $w->{brick}{"$gate->{x},$gate->{y}"};
        die "enough\n" if !$gate || $w->{brick}{"$gate->{x},$gate->{y}"} < $left || @did > 60;
        push @did, $s->text =~ /The gate: it can take/ ? 'ENTER' : 'TAB';
        return $did[-1];
    });
    my $g = Wyrdhearth::Game->new(dir => tempdir(CLEANUP => 1), pause => 0, ui => $ui);
    my $h = new_hero(name => 'Test', race => 'orc', cls => 'warrior', attr => { map { $_ => 14 } @ATTR });
    $h->{lvl} = 16;
    $g->{S} = { h => $h, log => [] };
    $w = Wyrdhearth::War->new(h => $h, army => { t1 => 900 }, host => lord_host({ name => 'Foe', race => 'dwarf', cls => 'cleric', lvl => 15 }, 300), fwalls => 3);
    my ($gate) = Wyrdhearth::Field::gate($w);
    my ($me) = $w->all(0);
    @$me{qw(x y)} = ($gate->{x} - 2, $gate->{y});
    delete $w->{rock}{ ($gate->{x} - 1) . ",$_" } for 0 .. 5; delete $w->{rock}{ ($gate->{x} - 2) . ",$_" } for 0 .. 5;
    eval { Wyrdhearth::Field::run($g, $w); 1 } or $@ eq "enough\n" or die $@;
    ok(!$w->{brick}{"$gate->{x},$gate->{y}"} || $w->{brick}{"$gate->{x},$gate->{y}"} < $left, 'Tab and Enter are enough to attack the gate');
    cmp_ok(scalar @did, '<', 60, 'without hunting for it');
}
done_testing();
