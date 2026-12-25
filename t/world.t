use strict; use warnings; use Test::More; use FindBin; use lib "$FindBin::Bin/../lib";
use Wyrdhearth::Data; use Wyrdhearth::Rules; use Wyrdhearth::Battle; use Wyrdhearth::World;
my $hero = new_hero(name => 'T', race => 'human', cls => 'rogue', attr => { map { $_ => 12 } @ATTR });
is_deeply(new_world(99)->{map}, new_world(99)->{map}, 'a seed always makes the same world');
for my $seed (1 .. 30) {
    my $w = new_world($seed);
    my %n; $n{ $_->{t} }++ for @{ $w->{sites} };
    my @dry = grep { tile($w, @$_{qw(x y)}) eq '~' } @{ $w->{sites} };
    my %reach; my @q = ($w->{start}); $reach{"@{$w->{start}}"} = 1;
    while (my $c = shift @q) { for my $dx (-1 .. 1) { for my $dy (-1 .. 1) { my ($x, $y) = ($c->[0] + $dx, $c->[1] + $dy); next if $reach{"$x $y"}++ || tile($w, $x, $y) eq '~'; push @q, [$x, $y] } } }
    my @lost = grep { !$reach{"$_->{x} $_->{y}"} } @{ $w->{sites} };
    ok($n{K} == 1 && $n{W} == 6 && $n{T} >= 4 && $n{D} >= 7 && !@dry && !@lost, "world $seed: " . join ' ', map { "$_$n{$_}" } sort keys %n);
    ok(danger_at($w, @{ $w->{start} }) == 1, 'home is safe');
}
srand 5;
for my $i (1 .. 150) {
    my $th = pick(sort keys %DTHEME);
    my $last = $i % 2;
    my $f = new_floor($th, 5, 1, $last, $hero, $last ? Wyrdhearth::Battle::make_foe(['Boss', 1, 1, 'undead'], 6, boss => 1) : undef);
    my $goal = $last ? 'B' : '>';
    my $p = bfs_path($f->{x}, $f->{y}, sub { d_tile($f, @_) eq $goal }, sub { d_tile($f, @_) !~ /[# ]/ }, $Wyrdhearth::World::DW, $Wyrdhearth::World::DH);
    die "floor $i has no way to $goal\n" . join "\n", @{ $f->{map} } unless $p;
    die 'boss missing' if $last && !grep { $_->{foes}[0]{boss} } @{ $f->{mon} };
    die 'monster in a wall' if grep { d_tile($f, $_->{x}, $_->{y}) =~ /[# ]/ } @{ $f->{mon} };
}
pass('150 dungeon floors can all be completed');
done_testing;
