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
my ($vaults, $chests, $bad) = (0, 0, 0);
for my $i (1 .. 250) {    # vaults open only through their secret door; nothing on the floor blocks the way
    my $f = new_floor(pick(sort keys %DTHEME), 5, 1, 0, $hero);
    my $flood = sub { my %on; my $ok = sub { d_tile($f, @_) !~ /[# \$]/ && !$f->{traps}{"$_[0],$_[1]"} }; bfs_path($f->{x}, $f->{y}, sub { $on{"$_[0],$_[1]"} = 1 if $ok->(@_); 0 }, $ok, $Wyrdhearth::World::DW, $Wyrdhearth::World::DH); \%on };
    my $on = $flood->();
    for my $k (sort keys %{ $f->{secret} }) { my ($x, $y) = split /,/, $k; $bad++ if d_tile($f, $x, $y) ne '#'; $vaults++; }
    for my $k (keys %{ $f->{chest} }) { my ($x, $y) = split /,/, $k; $chests++; $bad++ if d_tile($f, $x, $y) ne '$';
        my $near = grep { my $d = $_; grep { $on->{ ($x + $d) . ',' . ($y + $_) } } -1 .. 1 } -1 .. 1; $bad++ if $f->{chest}{$k}{rich} ? $near : !$near }
    for my $k (keys %{ $f->{secret} }) { my ($x, $y) = split /,/, $k; substr($f->{map}[$y], $x, 1) = '+' }
    $on = $flood->();
    for my $y (0 .. $Wyrdhearth::World::DH - 1) { for my $x (0 .. $Wyrdhearth::World::DW - 1) { $bad++ if d_tile($f, $x, $y) =~ /[.>+~]/ && !$on->{"$x,$y"} && !$f->{traps}{"$x,$y"} && "$x,$y" ne "$f->{x},$f->{y}" } }
}
is($bad, 0, 'vaults are sealed, chests can be reached, no floor is cut off'); cmp_ok($vaults, '>', 100, "$vaults vaults, $chests chests on 250 floors");
done_testing;
