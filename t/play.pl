# Plays the real game with a random player on an in-memory screen. Any warning, crash,
# or text drawn outside the screen is a failure. WYRD_KEYS sets keys per run.
use strict; use warnings; use Test::More; use FindBin; use lib "$FindBin::Bin/../lib";
use File::Temp qw(tempdir);
use Wyrdhearth::Data; use Wyrdhearth::Rules; use Wyrdhearth::World; use Wyrdhearth::Battle; use Wyrdhearth::Game; use Wyrdhearth::UI; use List::Util qw(max min);
my $N = $ENV{WYRD_KEYS} || 2500;
my $X = $ENV{WYRD_SEED} || 0;    # added to every seed, for longer hunts
$SIG{__WARN__} = sub { die "warning: @_" };

my @bag = (('ENTER') x 14, ('UP', 'DOWN', 'LEFT', 'RIGHT') x 5, qw(h j k l y u b n) x 2, ('a') x 10, 1 .. 6, ('x') x 8, ('>') x 4, qw(d e e i c c c C a a p f o g g g m r t s v B S E A L TAB PGUP PGDN < ?), ('ESC') x 6, ' ');
sub game { my ($r, $c, $dir) = @_; my $left = $N; Wyrdhearth::Game->new(dir => $dir, pause => 0, ui => Wyrdhearth::UI::Fake->new($r, $c, sub { die { out => 1 } if $left-- <= 0; $bag[rand @bag] })) }
sub hero {
    my ($g, $race, $cls, $lv, $hard) = @_;
    my $h = new_hero(name => 'Test', race => $race, cls => $cls, hard => $hard, attr => { map { $_ => 14 } @ATTR });
    my $w = new_world(1 + int rand 1000);
    my $home = $w->{at}{"$w->{start}[0],$w->{start}[1]"};
    $g->{S} = { h => $h, w => $w, x => $w->{start}[0], y => $w->{start}[1], day => 1, hour => 8, id => 'test', log => [], quests => [], shop => {}, board => {}, home => $home, calm => 0, ms => {}, dun => undef };
    reveal_around($w, @{ $w->{start} }, 8);
    $h->{gold} = 500 * $lv;
    $h->{pet} = new_pet($h, pick(sort keys %PET)) if $lv > 2 && chance(60);
    while ($h->{lvl} < $lv) { $h->{lvl}++; $h->{attr}{ $CLASS{$cls}{key} }++; if ($h->{lvl} == $CALLING_LEVEL) { $h->{ret} = { n => 5, xp => 20 } }
        for (1 .. 4) { my $it = make_item($h->{lvl}, roll_rarity($h->{lvl}), hero => $h); $h->{gear}{ best_slot($h, $it) } = $it if is_upgrade($h, $it) } }
    $g->{S}{ms}{$_} = 1 for grep { $_ <= $lv } $GARB_LEVEL, $CALLING_LEVEL, $RELIC_LEVEL, $HOLD_LEVEL;
    my $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)};
    return $h;
}
sub claim {    # the land, won already, under the hero's feet
    my $g = shift; my $S = $g->{S}; my $h = $g->h;
    $S->{y}++ while site_at($S->{w}, @$S{qw(x y)});
    $h->{found} = { biome => (Wyrdhearth::Game::homeland($h))[0], step => 7, wild => [0, 1, 2], kin => 2, got => 12, need => 12, heart => 1, done => 1, site => scalar @{ $S->{w}{sites} } };
    add_site($S->{w}, t => 'C', x => $S->{x}, y => $S->{y}, n => 'Testland', lv => 14, known => 1);
}
sub drive {    # run code until the keys run out; true if nothing went wrong
    my ($g, $code) = @_;
    my $ok = eval { $code->(); 1 };
    my $e = $@;
    return 1 if $ok || (ref $e eq 'HASH' && ($e->{out} || $e->{dead} || $e->{quit}));
    diag(ref $e ? explain($e) : $e); diag($g->ui->text); return 0;
}
sub neat { my ($g, $what) = @_; my $o = $g->ui->{over}; ok(!%$o, "$what: nothing drawn off screen") or diag(explain($o)) }

my $only = $ENV{WYRD_PART};
my @sizes = ([24, 80], [30, 100], [50, 180]);
if (!$only || $only eq 'title') { srand($X + 11); for (@sizes) { my $g = game(@$_, tempdir(CLEANUP => 1)); ok(drive($g, sub { $g->title }), "title and new heroes at @$_"); neat($g, "title @$_") } }
if (!$only || $only eq 'wild') {
    srand($X + 12);
    for my $c (@CLASSES) { my $lv = pick(1, 7, 8, 14, 19); my $g = game(@{ pick(@sizes) }, tempdir(CLEANUP => 1)); hero($g, pick(@RACES), $c, $lv, 0); ok(drive($g, sub { $g->play while 1 }), "$c of level $lv in the wild"); neat($g, "wild $c") }
}
if (!$only || $only eq 'deep') {
    srand($X + 13);
    for my $t (qw(D D D W W K)) {
        my $g = game(@{ pick(@sizes) }, tempdir(CLEANUP => 1));
        my $h = hero($g, pick(@RACES), pick(@CLASSES), $t eq 'D' ? pick(3, 12) : 20, 0);
        $h->{embers} = { map { $_ => 1 } qw(forest mire desert tundra mountain ash) } if $t eq 'K';
        my ($s) = grep { $_->{t} eq $t } @{ $g->{S}{w}{sites} };
        ok(drive($g, sub { while (1) { $g->enter_dungeon($s); $h->{hp} = derive($h)->{hp}; $g->play } }), "dungeon $t"); neat($g, "dungeon $t");
    }
}
if (!$only || $only eq 'places') {
    srand($X + 14);
    for my $t (@HOLDS) {
        my $g = game(@{ pick(@sizes) }, tempdir(CLEANUP => 1));
        my $h = hero($g, pick(@RACES), pick(@CLASSES), 17, 0);
        my $S = $g->{S};
        $h->{hold} = { type => $t, name => 'Testhold', x => $S->{x}, y => $S->{y} - 1, rooms => {}, garrison => 3, stash => [], coffer => 900, raids => 2, next => 4 };
        add_site($S->{w}, t => 'H', x => $S->{x}, y => $S->{y} - 1, n => 'Testhold', lv => 1, known => 1); $S->{y}--;
        my $town = $S->{w}{sites}[ $S->{home} ];
        ok(drive($g, sub { while (1) { $h->{gold} += 2000; $g->hold_menu; $g->pass(24); $S->{raid} = 1 if chance(20); $g->town($town); $h->{hp} = derive($h)->{hp}; $g->guild; $g->event(pick(@EVENTS)) } }), "a $t and a town"); neat($g, $t);
        cmp_ok($h->{ret}{n}, '>=', 0, 'follower count is sane'); cmp_ok($h->{hold}{garrison}, '>=', 0);
    }
    my $g = game(30, 100, tempdir(CLEANUP => 1)); hero($g, 'elf', 'mage', 15, 0); $g->h->{gold} = 9000; claim($g);
    ok(drive($g, sub { $g->build_hold until $g->h->{hold} }), 'building a hold'); ok($g->h->{hold}, 'it stands');
}
if (!$only || $only eq 'lands') {    # the Founding, then armies, by a player who presses anything
    srand($X + 16);
    for my $r (@RACES) {
        my $g = game(@{ pick(@sizes) }, tempdir(CLEANUP => 1));
        my $h = hero($g, $r, pick(@CLASSES), 14, 0);
        $h->{lvl} = 9;
        ok(drive($g, sub { $g->found_check; $h->{found}{charter} = 1; my $n = 0; while ($g->found_on) { my $S = $g->{S}; my $f = $h->{found}; $h->{lvl} = max($h->{lvl}, 9 + min(5, $f->{step})); $h->{hp} = derive($h)->{hp}; $h->{gold} = 3000; $S->{dun} = undef;
            if (!defined $f->{site}) { my $a = $g->found_aim; @$S{qw(x y)} = @$a{qw(x y)}; $g->found_go } else { $g->land($S->{w}{sites}[ $f->{site} ]) }
            if ($f->{step} == 3) { $g->_found_next(.1) } } $g->build_hold until $h->{hold} }), "a $r $h->{cls} claims land"); neat($g, "founding $r");
    }
    for my $c (@CLASSES) {
        my $g = game(@{ pick(@sizes) }, tempdir(CLEANUP => 1)); $g->{pause} = 1 if chance(50);
        my $h = hero($g, pick(@RACES), $c, 20, 0); claim($g); my $S = $g->{S};
        $h->{hold} = { type => 'lodge', name => 'Testhold', x => $S->{x}, y => $S->{y}, rooms => { walls => 1 }, garrison => 0, stash => [], coffer => 900, raids => 2, next => 400, tent => 1, bolt => 1 }; $h->{found}{site} = undef; site_at($S->{w}, @$S{qw(x y)})->{t} = 'H';
        ok(drive($g, sub { while (1) { $h->{gold} += 9000; $g->barracks; $g->march; $g->war_daily; $S->{day} += 4; $h->{army}{ pick(qw(t1 t2 t3 cls)) } += 9; $h->{fp} = 60;
            my ($s) = grep { $_->{t} eq 'X' && !$_->{done} } @{ $S->{w}{sites} }; $g->host_camp($s) if $s; $g->raid_battle if chance(30); $g->travel if chance(20); $g->world_map if chance(10) } }), "a $c leads an army"); neat($g, "army $c");
        ok(!(grep { $_ < 1 } values %{ $h->{army} }, values %{ $h->{hold}{army} }), 'no empty stacks') or diag(explain($h->{army}, $h->{hold}{army}));
        cmp_ok($h->{gold}, '>=', 0, 'no debts');
    }
}
if (!$only || $only eq 'lords') {    # four rivals, met by a player who presses anything
    srand($X + 17 + ($ENV{WYRD_HALF} || 0));
    for my $c ($ENV{WYRD_HALF} ? @CLASSES[$ENV{WYRD_HALF} == 1 ? (0 .. 3) : (4 .. 7)] : @CLASSES) {
        my $g = game(@{ pick(@sizes) }, tempdir(CLEANUP => 1)); $g->{pause} = 1 if chance(40);
        my $keep = chance(70);
        my $h = hero($g, pick(@RACES), $c, $keep ? 18 : 11, chance(20)); my $S = $g->{S}; my $w = $S->{w};
        if ($keep) { claim($g); site_at($w, @$S{qw(x y)})->{t} = 'H'; $h->{hold} = { type => 'lodge', name => 'Testhold', x => $S->{x}, y => $S->{y}, rooms => { walls => 2, hall => 1 }, garrison => 2, stash => [], coffer => 900, raids => 2, next => 400, tent => 1 }; $g->war_state }
        ok(drive($g, sub { $g->lords_daily; while (1) {
            $g->pass(6); $h->{gold} += 3000; $h->{hp} = derive($h)->{hp}; $h->{fp} = 60; $S->{dun} = undef;
            $h->{army}{$_} += 12 for pick(qw(t1 t2)), pick(qw(t3 cls)); $h->{ret}{n} = max(4, $h->{ret}{n});
            my $l = pick($g->lords) or next; my $r = int rand 7;
            if ($r == 0) { $g->meet($l, chance(50)) }
            elsif ($r == 1 && $l->{hold}) { $g->keep_visit($w->{sites}[ $l->{hold}{site} ]) }
            elsif ($r == 2 && $keep && $g->at_war($l)) { @$S{qw(x y)} = @{ $h->{hold} }{qw(x y)}; $S->{siege} = $l->{i}; $g->hold_menu }
            elsif ($r == 3) { $g->lords_screen } elsif ($r == 4) { $g->chase($l) } elsif ($r == 5) { $g->world_map } else { $g->_turn for 1 .. 8 }
        } }), "a $c among lords"); neat($g, "lords $c");
        ok(!(grep { $_ < 1 } values %{ $h->{army} }, values %{ ($h->{hold} || {})->{army} || {} }), 'no empty stacks');
        cmp_ok($h->{gold}, '>=', 0, 'no debts'); ok(!(grep { $_->{gold} < 0 || $_->{str} < 1 } $g->lords), 'nor for them');
    }
}
if (!$only || $only eq 'far') {    # a long bare corridor with one foe in it
    srand 15;
    my $k = '';
    my $range = sub {
        my ($cls, $dist, $foes) = @_;
        my @q; my $g = Wyrdhearth::Game->new(dir => tempdir(CLEANUP => 1), pause => 0, ui => Wyrdhearth::UI::Fake->new(24, 80, sub { @q ? shift @q : 'ENTER' }));
        my $h = hero($g, 'elf', $cls, 3, 0);
        $h->{gear}{weapon} = make_item(3, 0, slot => 'weapon', type => $CLASS{$cls}{start});
        my $W = $Wyrdhearth::World::DW;
        my $f = { n => 1, lv => 3, last => 0, traps => {}, x => 5, y => 2, map => [map { my $t = $_ == 2 ? '.' : '#'; $t x $W } 1 .. $Wyrdhearth::World::DH], seen => [('0' x $W) x $Wyrdhearth::World::DH] };
        $f->{map}[1] = '#' x $W; $f->{map}[2] = '#' . '.' x ($W - 2) . '#';
        $f->{mon} = [{ x => 5 + $dist, y => 2, g => 'B', awake => 0, foes => $foes || Wyrdhearth::Battle::random_foes('meadow', 3, 1) }];
        $_->{hp} = $_->{mhp} = 5000 for $foes ? () : @{ $f->{mon}[0]{foes} };
        my ($i) = grep { $g->{S}{w}{sites}[$_]{t} eq 'D' } 0 .. $#{ $g->{S}{w}{sites} };
        $g->{S}{dun} = { site => $i, f => $f, col => 'grey', floors => 2 };
        return ($g, $h, $f, $f->{mon}[0], \@q);
    };
    my $shoots = sub { my ($g, $m, $q, @keys) = @_; for (1 .. 6) { @$q = @keys; $g->dungeon_turn; last if $m->{foes}[0]{hp} < 5000 } $m->{foes}[0]{hp} < 5000 };
    my ($g, $h, $f, $m, $q) = $range->('ranger', 7);
    ok($shoots->($g, $m, $q, 'a', 'RIGHT'), 'an arrow hits from seven paces'); ok($m->{awake} && $m->{x} < 12 && $f->{x} == 5, 'it comes running; you have not moved');
    ($g, $h, $f, $m, $q) = $range->('ranger', 7);
    @$q = ('a', 'LEFT'); $g->dungeon_turn; ok($m->{foes}[0]{hp} == 5000 && !$m->{awake}, 'shooting the wrong way hits nothing');
    ($g, $h, $f, $m, $q) = $range->('mage', 6); my $fp = $h->{fp};
    ok($shoots->($g, $m, $q, 'c', '1', 'l'), 'a spell hits from six paces'); cmp_ok($h->{fp}, '<', $fp, 'and costs focus');
    ($g, $h, $f, $m, $q) = $range->('rogue', 7);
    @$q = ('a', 'RIGHT'); $g->dungeon_turn; is($m->{foes}[0]{hp}, 5000, 'a thrown dagger does not reach seven paces');
    ($g, $h, $f, $m, $q) = $range->('warrior', 5);
    @$q = ('a', 'RIGHT'); $g->dungeon_turn; is($m->{foes}[0]{hp}, 5000, 'a sword does not reach at all');
    ($g, $h, $f, $m, $q) = $range->('ranger', 25);
    $f->{seen}[2] = '1' x $Wyrdhearth::World::DW; $g->walk_to(sub { $_[0] == 25 }, 'no');
    ok($f->{x} > 5 && $m->{x} - $f->{x} >= 6 && $g->{S}{log}[-1][0] =~ /You see .*a shoots/, 'a long walk stops while a foe is still far off');
    my $pack = Wyrdhearth::Battle::random_foes('meadow', 3, 2);
    ($g, $h, $f, $m, $q) = $range->('warrior', 6, $pack); $g->dungeon_draw(d_light($f));
    like($g->ui->text, qr/In sight:.*\n.*B 2 /, 'the panel counts a pack'); like($g->ui->{buf}[2 + 0], qr/B/, 'a pack is a capital');
    $pack->[0]{hp} = 0; $g->dungeon_draw(d_light($f)); like($g->ui->{buf}[2], qr/b/, 'a lone foe is a small letter');
    is((Wyrdhearth::Battle::size_up($h, Wyrdhearth::Battle::random_foes('meadow', 6, 2)))[1], 'DEADLY', 'a stronger pack looks deadly');
    for my $c (qw(ranger mage)) {
        ($g, $h) = $range->($c, 9); $g->{S}{dun} = undef; $h->{pet} = undef;
        for (1 .. 30) { $h->{fp} = 99; my @k = ('UP', 'ENTER', 'ENTER', 'ENTER'); local $g->{ui} = Wyrdhearth::UI::Fake->new(24, 80, sub { shift @k // 'ENTER' }); $g->companion; last if $h->{pet} }
        ok($h->{pet} && (grep { $_ eq $h->{pet}{k} } @{ $PET_FROM{$c} }), "a $c finds a companion from the right table");
    }
    ($g, $h) = $range->('warrior', 9); $h->{pet} = undef; my $gold = $h->{gold};
    ok($g->animals($PET_FROM{shop}, 1) && $h->{pet}{k} eq 'dog' && $h->{gold} < $gold, 'a warrior buys a dog');
    ok(!$g->animals($PET_FROM{shop}, 1), 'one at a time');
    push @{ $h->{pack} }, make_item(3, 2, hero => $h) for 1 .. 3; my $saw = '';
    { my @k = (('DOWN') x 9, 'ESC'); local $g->{ui} = Wyrdhearth::UI::Fake->new(24, 80, sub { $saw .= $g->ui->text; shift @k }); $g->inventory }
    like($saw, qr/Worth \d+ gold/, 'items in the pack are described');
    $g->{S}{dun} = undef; my ($hi) = sort { $b->{lv} <=> $a->{lv} } grep { $_->{t} eq 'D' } @{ $g->{S}{w}{sites} }; @{ $g->{S} }{qw(x y)} = @$hi{qw(x y)};
    { local $g->{journey} = 1; my @l = map { $_->{lv} } map { @{ $g->foes('hills') } } 1 .. 200; ok(!(grep { $_ > 4 || $_ < 1 } @l), 'foes met on a journey suit your level') }
    ok((grep { $_->{lv} > 6 } map { @{ $g->foes('hills') } } 1 .. 50), 'but the land itself is as dangerous as ever');
    my $weak = Wyrdhearth::Battle::random_foes('meadow', 3, 1); $weak->[0]{hp} = 1;
    ($g, $h, $f, $m, $q) = $range->('ranger', 6, $weak); my $xp = $h->{xp};
    for (1 .. 6) { @$q = ('a', 'RIGHT'); $g->dungeon_turn; last unless @{ $f->{mon} } }
    ok(!@{ $f->{mon} } && $h->{xp} > $xp && $h->{kills} == 1, 'a kill from afar pays like any other');
    ($g, $h, $f, $m, $q) = $range->('cleric', 12); $g->{S}{dun} = undef; $h->{hp} = 5; @$q = ('c', '1'); $g->_turn;
    cmp_ok($h->{hp}, '>', 5, 'healing can be cast on the road');
}
if (!$only || $only eq 'fate') {
    my $dir = tempdir(CLEANUP => 1);
    my $g = Wyrdhearth::Game->new(dir => $dir, pause => 0, ui => Wyrdhearth::UI::Fake->new(24, 80, sub { 'ENTER' }));
    my $h = hero($g, 'orc', 'shaman', 9, 1);
    $g->store; my @l = $g->{save}->list; is(scalar @l, 1, 'saved');
    is_deeply($l[0][1]{h}, $h, 'the hero survives the round trip'); is_deeply($l[0][1]{w}, $g->{S}{w}, 'so does the world');
    ok($g->_death('slain by a goose'), 'hardcore death ends the chronicle');
    is(scalar(my @x = $g->{save}->list), 0, 'the save is gone'); is($g->{save}->hall->[0]{name}, 'Test', 'the hall remembers');
    $g->store; is(scalar(@x = $g->{save}->list), 0, 'and it cannot be saved again');
    $h = hero($g, 'dwarf', 'cleric', 5, 1);    # quitting in a fight is no escape in hardcore
    my $q = Wyrdhearth::Game->new(dir => $dir, pause => 0, ui => Wyrdhearth::UI::Fake->new(24, 80, sub { die { hangup => 1 } }));
    $q->{S} = $g->{S}; my $full = $h->{hp}; eval { $q->fight(Wyrdhearth::Battle::random_foes('hills', 5, 2)) };
    ok($g->continue_game && $g->h->{hp} <= $full / 4 && !$g->{S}{infight}, 'leaving a hardcore fight costs you'); $g->{save}->remove($g->{S});
    $h = hero($g, 'human', 'warrior', 5, 0); $g->{S}{dun} = {};
    ok(!$g->_death('slain by a goose'), 'ordinary death does not'); ok($h->{hp} > 0 && !$g->{S}{dun} && $h->{gold} == 1875, 'you wake poorer');
    $h = hero($g, 'human', 'warrior', 1, 0); $g->xp(1e7);
    ok($h->{lvl} == 14 && $h->{found} && !$h->{found}{done}, 'the land comes before level 15'); $h->{found}{done} = 1; $g->xp(0);
    ok($h->{lvl} == 20 && $h->{ret} && $h->{gear}{weapon}{n} eq 'Oathcleaver', 'level 20 passed every milestone') or diag($h->{gear}{weapon}{n});
}
done_testing;
