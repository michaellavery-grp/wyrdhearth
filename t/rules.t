use strict; use warnings; use Test::More; use FindBin; use lib "$FindBin::Bin/../lib"; use List::Util qw(max);
use Wyrdhearth::Data; use Wyrdhearth::Rules; use Wyrdhearth::Battle;
srand 1;
my %aff = map { $_ => 1 } keys %AFFIX;

subtest 'tables agree with each other' => sub {
    for my $r (@RACES) { for my $c (@CLASSES) { is(scalar @{ $CALLING{$r}{$c} || [] }, 4, "$r $c has a calling") } }
    for my $c (@CLASSES) {
        ok($HOLD{ $CLASS{$c}{hold} }, "$c favours a real hold"); ok($STYLE{ $CLASS{$c}{style} }, "$c style");
        ok(!(grep { !$WEAPON{$_} } @{ $CLASS{$c}{weap} }), "$c weapons"); is(scalar @{ $CLASS{$c}{ab} }, 6, "$c has 6 skills");
        for my $a (@{ $CLASS{$c}{ab} }) { for my $k (qw(fx self)) { ok($STATUS{ $a->[4]{$k}[0] }, "$a->[1] $k") if $a->[4]{$k} } }
    }
    for my $u (@UNIQUE) { ok(!(grep { !$aff{$_} } @{ $u->[3] }), "$u->[0] bonuses") }
    for my $b (keys %MONSTER) { for my $m (@{ $MONSTER{$b} }) { ok($FAMILY{ $m->[3] } && $ART{ $m->[3] }, $m->[0]); ok($STATUS{ $m->[4][3][0] }, "$m->[0] special") if $m->[4] && $m->[4][3] } }
    my %fx = map { $_ => 1 } qw(gold xp hp fp item con fight reveal attr follower bless hours);
    for my $e (@EVENTS) {
        ok($e->{b} eq '' || $BIOME{ $e->{b} }, 'event biome');
        for my $c (@{ $e->{c} }) { for my $o (grep { $_ } @$c[3, 4]) { my (undef, %x) = @$o; ok(!(grep { !$fx{$_} } keys %x), "outcome keys: $c->[0]"); ok($CONSUM{ $x{con} }, 'con') if $x{con} } }
    }
    for my $f (keys %ART) { ok(!(grep { length != 9 } @{ $ART{$f} }), "$f art is 9 wide") }
    for my $h (@HOLDS) { ok(!(grep { length != 22 } @{ $HOLD{$h}{art} }), "$h art is 22 wide") }
};
subtest 'companions' => sub {
    for my $k (keys %PET) { my $p = $PET{$k}; ok($PET_ART{ $p->{art} } && $p->{verb} && (!$p->{fx} || $STATUS{ $p->{fx}[0] }) && !(grep { !$aff{$_} } keys %{ $p->{b} || {} }), "$k is complete") }
    ok(!(grep { !$PET{$_} } map { @$_ } values %PET_FROM), 'every table names real animals');
    my %got; $got{ roll_pet('mage') }++ for 1 .. 400; is(join(' ', sort keys %got), 'bat cat crow rat', 'familiars');
    for my $hard (0, 1) {
        my $h = new_hero(name => 'T', race => 'elf', cls => 'ranger', hard => $hard, attr => { map { $_ => 14 } @ATTR });
        $h->{lvl} = 5; $h->{pet} = new_pet($h, 'owl'); $h->{hp} = derive($h)->{hp};
        my $sight = derive($h)->{sight}; $h->{pet}{stay} = 1; is(derive($h)->{sight}, $sight - 2, 'an owl helps only at your side'); $h->{pet}{stay} = 0;
        my $b = Wyrdhearth::Battle->new($h, Wyrdhearth::Battle::random_foes('hills', 3, 2)); $h->{pet}{hp} = 0; $b->autoplay; my $r = $b->finish;
        if ($hard) { ok(!$h->{pet} && $r->{petlost}, 'hardcore pets die') } else { ok($h->{pet}{down} && !pet_up($h), 'others are knocked out'); pet_rest($h); ok(pet_up($h) && $h->{pet}{hp} == pet_max($h), 'and rest mends them') }
    }
};
subtest 'rolling' => sub {
    my ($lo, $hi, $sum) = (99, 0, 0);
    for (1 .. 2000) { for my $v (values %{ roll_attrs() }) { $lo = $v if $v < $lo; $hi = $v if $v > $hi; $sum += $v } }
    cmp_ok($lo, '>=', 3); cmp_ok($hi, '==', 18); cmp_ok(abs($sum / 12000 - 12.24), '<', .2, '4d6 drop lowest averages 12.24');
};
for my $r (@RACES) { for my $c (@CLASSES) {
    my $h = new_hero(name => 'T', race => $r, cls => $c, attr => { map { $_ => 10 } @ATTR });
    my $d = derive($h);
    ok($h->{hp} > 15 && $h->{hp} == $d->{hp}, "$r $c starts healthy");
    ok(!(grep { !can_use($h, $_) } values %{ $h->{gear} }), "$r $c can use the starting kit");
    ok(can_use($h, make_relic($h)) && can_use($h, make_garb($h)) && can_use($h, random_unique($h, 12)), "$r $c can use what fate brings");
} }
subtest 'levels' => sub {
    my $h = new_hero(name => 'T', race => 'elf', cls => 'mage', attr => { map { $_ => 10 } @ATTR });
    is(gain_xp($h, xp_need(1)), 1); is($h->{lvl}, 2);
    is(gain_xp($h, 1e7), 12, 'nobody passes level 14 without land'); ok(land_due($h) && $h->{xp} > 1e6, 'but what they earn is kept');
    $h->{found} = { done => 1 }; is(gain_xp($h, 0), 6, 'and then it counts'); is($h->{lvl}, 20, 'stops at 20'); is($h->{lvl}, 20); is($h->{xp}, 0);
    is(gain_xp($h, 100), 0);
};
subtest 'gear' => sub {
    my $h = new_hero(name => 'T', race => 'human', cls => 'warrior', attr => { map { $_ => 10 } @ATTR });
    my $s = make_item(10, 3, slot => 'weapon', type => 'sword');
    push @{ $h->{pack} }, $s, make_item(10, 3, slot => 'weapon', type => 'wand');
    ok(is_upgrade($h, $s)); ok(!is_upgrade($h, $h->{pack}[1]), 'an unusable item is never an upgrade'); ok(!equip($h, 1));
    ok(equip($h, 0)); is($h->{gear}{weapon}, $s); is(scalar @{ $h->{pack} }, 2, 'the old weapon went to the pack');
    for (1 .. 3000) { my $lv = 1 + int rand 20; my $i = make_item($lv, roll_rarity($lv), hero => $h); die unless length $i->{n} && $i->{slot}; cmp_ok(sell_price($h, $i), '<', item_value($i)) if $_ % 300 == 0 }
};
subtest 'followers and holds' => sub {
    my $h = new_hero(name => 'T', race => 'orc', cls => 'shaman', attr => { map { $_ => 10 } @ATTR });
    is(join_retinue($h), 0, 'nobody follows before the calling'); is(wages($h), 0);
    $h->{lvl} = 15; $h->{ret} = { n => 0, xp => 0 };
    is(join_retinue($h, 99), calling_cap($h)); is(join_retinue($h), 0, 'the cap holds'); is(wages($h), 0, 'cultists work for free');
    my $cap = calling_cap($h);
    $h->{hold} = { type => 'castle', name => 'X', rooms => { hall => 2 }, garrison => 0 };
    is(calling_cap($h), $cap + 5 + 4, 'castle and hall make room');
    is(hold_cost($h, 'lodge'), int(1800 * .6), 'favoured hold is cheaper');
    for my $i (0 .. $#EXPED) { for (1 .. 200) { my $r = expedition_result($h, { i => $i, n => 4 }); cmp_ok($r->{lost}, '<=', 4) if $_ == 1 } }
};
subtest 'fights end and settle' => sub {
    for my $c (@CLASSES) { for my $lv (1, 9, 20) {
        my $h = new_hero(name => 'T', race => 'halfling', cls => $c, attr => { map { $_ => 12 } @ATTR });
        $h->{lvl} = $lv; $h->{ret} = { n => 5, xp => 40 } if $lv > 8; $h->{hp} = derive($h)->{hp};
        for (1 .. 12) {
            my $b = Wyrdhearth::Battle->new($h, Wyrdhearth::Battle::random_foes((sort keys %MONSTER)[ rand keys %MONSTER ], $lv, 1 + int rand 4));
            my $e = $b->autoplay;
            die "$c $lv stalled" if $e eq 'stall';
            my $r = $b->finish;
            die if $h->{ret} && $h->{ret}{n} < 0;
            die 'xp without victory' if $e ne 'won' && $r->{xp};
            $h->{hp} = derive($h)->{hp}; $h->{ret}{n} = 5 if $h->{ret};
        }
        pass("$c at $lv");
    } }
};
{    # the ^ mark, thorns, elements and prices
    my $h = new_hero(name => 'V', race => 'orc', cls => 'warrior', attr => { map { $_ => 14 } @ATTR });
    $h->{lvl} = 7;
    my $mk = sub { my %o = @_; return { n => 'x', lv => 7, r => 1, plus => 0, b => {}, %o } };
    $h->{gear}{ring} = $mk->(slot => 'ring', wt => 0, b => { ward => 9 });
    my $barbed = $mk->(slot => 'ring', wt => 0, b => { thorn => 8 });
    ok(is_upgrade($h, $barbed), 'thorns count for something');
    is(item_mark($h, $barbed), '^');
    is(item_mark($h, $h->{gear}{ring}), '=', 'an item is about even with itself');
    $h->{gear}{weapon} = $mk->(slot => 'weapon', type => 'mace', dmg => 18, el => 'phys');
    ok(is_upgrade($h, { %{ $h->{gear}{weapon} }, el => 'holy' }), 'an element many foes fear is better than none');
    is(item_mark($h, $mk->(slot => 'weapon', type => 'wand', dmg => 90)), 'x');
    ok(item_value($mk->(slot => 'body', wt => 3)) > item_value($mk->(slot => 'body', wt => 0)), 'plate costs more than cloth');
    ok(item_value($mk->(slot => 'ring', b => { hp => 18 })) > item_value($mk->(slot => 'ring', b => { fp => 7 })), 'better bonuses cost more');
    ok((grep { /Strong against: .*undead/ } item_lines({ %{ $h->{gear}{weapon} }, el => 'holy' })), 'elements are explained');
}
{    # a menu keeps its size while the cursor moves over long and short descriptions
    require Wyrdhearth::UI;
    for my $size ([24, 80], [30, 100]) {
        my (@seen, $ui);
        my @k = (('DOWN') x 5, 'ESC');
        $ui = Wyrdhearth::UI::Fake->new(@$size, sub { push @seen, join ' ', grep { $ui->{buf}[$_] =~ /-{10}/ } 0 .. $size->[0] - 1; shift @k });
        $ui->menu(title => 'Buying', items => [map { my $n = $_; { t => "item $n " . 'x' x 40, d => sub { [map { "line $_" } 1 .. $n] } } } 3, 16, 1, 40, 14]);
        is(scalar(@seen), 6);
        is(scalar(grep { $_ ne $seen[0] } @seen), 0, 'the box does not move');
        is(scalar(split ' ', $seen[-1]), 2, 'one outline only');
    }
}
{    # gold and gear in the stash at home
    require Wyrdhearth::Game;
    my ($ui, @k);
    my $h = new_hero(name => 'S', race => 'orc', cls => 'warrior', attr => { map { $_ => 12 } @ATTR });
    $h->{gold} = 1000;
    $h->{hold} = { type => 'castle', name => 'X', rooms => {}, garrison => 0, stash => [], coffer => 50 };    # as in older saves: no gold key
    $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { @k ? shift @k : 'ESC' });
    my $g = bless { S => { h => $h }, ui => $ui }, 'Wyrdhearth::Game';
    is($g->h, $h);
    my $go = sub { @k = @_; $g->_stash($h->{hold}); [$h->{gold}, $h->{hold}{gold} || 0] };
    is_deeply($go->('ESC'), [1000, 0], 'an empty pack still opens the stash');
    is_deeply($go->('ENTER', split(//, '300'), 'ENTER'), [700, 300], 'some gold in');
    is_deeply($go->('ENTER', split(//, 'abc'), 'ENTER'), [700, 300], 'nonsense moves nothing');
    is_deeply($go->('ENTER', split(//, '5'), 'ESC'), [700, 300], 'Esc moves nothing');
    is_deeply($go->('ENTER', split(//, '999999'), 'ENTER'), [0, 1000], 'never more than you have');
    is_deeply($go->('DOWN', 'ENTER', split(//, '250'), 'ENTER'), [250, 750], 'some gold out');
    is_deeply($go->('DOWN', 'ENTER', 'ENTER'), [1000, 0], 'all of it out');
    push @{ $h->{pack} }, make_item(5, 1, slot => 'ring');
    $go->('DOWN', 'DOWN', 'ENTER'); is(@{ $h->{hold}{stash} } . @{ $h->{pack} }, '10', 'gear in');
    $go->('DOWN', 'DOWN', 'ENTER'); is(@{ $h->{hold}{stash} } . @{ $h->{pack} }, '01', 'and out');
}
{    # travel list, tasks and hunting
    require Wyrdhearth::World; Wyrdhearth::World->import(qw(new_world nearest_regions nearest_town));
    my $fought = 0;
    no warnings 'redefine';
    local *Wyrdhearth::Fight::run = sub { my ($g, $foes) = @_; $fought++; $_->{hp} = 0 for @$foes; return Wyrdhearth::Battle->new($g->h, $foes) };
    local *Wyrdhearth::Game::encounter = sub { };
    for my $seed (1 .. 4) {
        my $w = Wyrdhearth::World::new_world($seed);
        my $h = new_hero(name => 'Q', race => 'orc', cls => 'warrior', attr => { map { $_ => 14 } @ATTR });
        $h->{lvl} = 12;
        my ($rows, @k);
        my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { @k ? shift @k : 'ESC' });
        my $S = { h => $h, w => $w, x => $w->{start}[0], y => $w->{start}[1], day => 1, hour => 8, log => [], quests => [], shop => {}, board => {}, home => 1, calm => 0, ms => { map { $_ => 1 } 1 .. 20 }, dun => undef };
        my $g = bless { S => $S, ui => $ui, pause => 0, save => bless({}, 'NoSave') }, 'Wyrdhearth::Game';
        *NoSave::save = sub { };
        $_->{known} = 1 for @{ $w->{sites} };
        $w->{seen} = [map { '1' x length } @{ $w->{map} }];
        my $menu = Wyrdhearth::UI->can('menu');
        local *Wyrdhearth::UI::menu = sub { my ($s, %o) = @_; $rows = $o{items} if $o{title} =~ /^Travel/; $menu->($s, %o) };
        $g->travel;
        my @t = map { $_->{t} } @$rows;
        is(scalar(grep { /^O/ } @t), (grep { $_->{t} eq 'T' } @{ $w->{sites} }) - 1, 'every other town is listed');
        ok(!(grep { my ($c, $n) = /^([>?+]).* (\d+) steps/; $c && $n > { '>' => 10, '?' => 5, '+' => 15 }->{$c} } @t), 'nothing small is listed from afar');
        like($t[-1], qr/Everywhere else/, 'the rest is one step away');
        @k = (('UP'), 'ENTER', 'ESC'); $g->travel;
        is(scalar @$rows, (grep { !($_->{x} == $S->{x} && $_->{y} == $S->{y}) } @{ $w->{sites} }) + 0, 'and lists everything');
        my $r = Wyrdhearth::World::nearest_regions($w, $S->{x}, $S->{y}, 12);
        for my $b (grep { $r->{$_} && !/road/ } @BIOMES) {
            my $q = { k => 'slay', biome => $b, need => 4, got => 0, lv => 3, gold => 1, xp => 0, t => "Cull 4 foes: $BIOME{$b}{n}" };
            $S->{quests} = [$q]; $S->{x} = $w->{start}[0]; $S->{y} = $w->{start}[1]; $h->{hp} = derive($h)->{hp};
            my $n = 0;
            until ($g->task_done($q) || ++$n > 30) { @k = ('ENTER', '1'); $h->{lvl} = 12; $h->{xp} = 0; $g->travel; @k = () }
            ok($g->task_done($q), "world $seed: $b culled in $n choices");
            @k = (); is($g->task_aim($q)->{n}, Wyrdhearth::World::nearest_town($w, @$S{qw(x y)})->{n}, 'then to a notice board');
        }
        $S->{quests} = [map { { k => 'slay', biome => $_, need => 6, got => 1, lv => 3, gold => 1, xp => 0, t => "Cull 6 foes: $BIOME{$_}{n}" } } qw(blight mountain hills)];
        $S->{x} = $w->{start}[0]; $S->{y} = $w->{start}[1];
        for my $size ([24, 80], [30, 100], [50, 180]) {
            @$ui{qw(r c)} = @$size; $ui->clear; $ui->{over} = {};
            $g->world_map;
            my $t = $ui->text;
            is(scalar(grep { index($t, $BIOME{$_}{n}) < 0 } @BIOMES), 0, "the map names every region at @$size");
            ok(!%{ $ui->{over} }, 'and stays on the screen');
        }
    }
}
{    # what each family leaves behind
    my $h = new_hero(name => 'L', race => 'human', cls => 'warrior', attr => { map { $_ => 12 } @ATTR });
    my %fam = map { $_->[3] => 1 } map { @$_ } values(%MONSTER), [map { ['', 1, 1, $_->{fam}] } values %WARDEN];
    is_deeply([sort keys %HAUL], [sort keys %FAMILY], 'every family has a table');
    is(scalar(grep { !$HAUL{$_} } keys %fam), 0, 'and every monster a family');
    my %slot;
    for my $fam (sort keys %HAUL) {
        my ($items, $bad) = (0, 0);
        for my $lv (1, 9, 20) { for (1 .. 300) {
            my $r = Wyrdhearth::Battle::haul($h, [Wyrdhearth::Battle::make_foe(['x', 1, 1, $fam], $lv, plain => 1)]);
            for my $it (@{ $r->{items} }) { $items++; $slot{$fam}{ $it->{slot} }++; $bad++ unless grep { $_ eq $it->{slot} } @{ $HAUL{$fam}{slots} } }
            $bad++ for grep { !$CONSUM{$_} } @{ $r->{brews} };
            $bad++ for grep { !length $_->[0] || $_->[1] < 1 || $_->[1] > 70 } @{ $r->{shiny} };
        } }
        ok($items && !$bad, "$fam: $items items, all from its table");
    }
    ok($slot{folk}{weapon} && !$slot{beast}{weapon}, 'people carry weapons, beasts do not');
    ok($slot{beast}{ring} && !$slot{folk}{ring}, 'beasts swallow rings');
}
{    # where the followers are
    my $h = new_hero(name => 'M', race => 'orc', cls => 'warrior', attr => { map { $_ => 12 } @ATTR });
    $h->{lvl} = 17; $h->{ret} = { n => 6, xp => 86 };
    is(muster($h)->{all}, 6, 'no hold: all of them are with you');
    $h->{hold} = { type => 'castle', name => 'Home', rooms => { hall => 1 }, garrison => 5, stash => [], coffer => 0, raids => 0, exp => { i => 1, n => 4, back => 68 } };
    my $m = muster($h);
    is_deeply([@$m{qw(with home out back all)}], [6, 5, 4, 0, 15]);
    $h->{hold}{exp}{ready} = 1;
    is_deeply([@{ muster($h) }{qw(out back all)}], [0, 4, 15], 'back, but not yet greeted');
    my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { 'ESC' });
    (bless { S => { h => $h }, ui => $ui }, 'Wyrdhearth::Game')->followers;
    like($ui->text, qr/$_/) for '15 red reavers of a possible', '6 with you', '5 on guard at Home', '4 back from an expedition, waiting at Home';
}
{    # what finds you matches the land level on the panel, however strong you are
    my $h = new_hero(name => 'M', race => 'dwarf', cls => 'paladin', attr => { map { $_ => 12 } @ATTR });
    my $g = bless { S => { h => $h, x => 0, y => 0, w => { lvl => [''] } } }, 'Wyrdhearth::Game';
    my $range = sub { my ($land, $me, $journey) = @_;
        $g->{S}{w}{lvl}[0] = chr(64 + $land); $h->{lvl} = $me;
        local $g->{journey} = $journey;
        my @l = sort { $a <=> $b } map { map { $_->{lv} } @{ $g->foes('road') } } 1 .. 300;
        return @l[0, -1];
    };
    for my $j (0, 1) {
        my ($lo, $hi) = $range->(7, 20, $j);
        ok($lo >= 5 && $hi <= 8, "level 7 land at level 20, journey $j: foes $lo to $hi");
    }
    cmp_ok(($range->(15, 5, 1))[1], '<=', 6, 'a journey still avoids what is far too strong');
    cmp_ok(($range->(15, 5, 0))[1], '>=', 14, 'on foot the land is as hard as it says');
}
{    # wounded followers, and healing away from a bed
    my $h = new_hero(name => 'M', race => 'dwarf', cls => 'paladin', attr => { map { $_ => 12 } @ATTR });
    $h->{lvl} = 20; $h->{ret} = { n => 6, xp => 50 }; $h->{pet} = new_pet($h, 'dog');
    @$h{qw(hp fp)} = @{ derive($h) }{qw(hp fp)};
    my ($hurt, $lost) = (0, 0);
    for (1 .. 400) {
        $h->{ret} = { n => 6, xp => 50 };
        my $b = Wyrdhearth::Battle->new($h, Wyrdhearth::Battle::random_foes('hills', 1, 1));
        $b->{al}{n} = 2; my $r = $b->finish;
        die unless $r->{lost} + $r->{hurt} == 4 && $h->{ret}{n} == 2 && band_size($h) == 6 - $r->{lost};
        $hurt += $r->{hurt}; $lost += $r->{lost};
    }
    cmp_ok(abs($hurt / ($hurt + $lost) - .75), '<', .05, 'about three in four of the fallen are only wounded');
    my @k;
    my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { @k ? shift @k : 'ESC' });
    my $g = bless { S => { h => $h, log => [], hour => 8, day => 2 }, ui => $ui }, 'Wyrdhearth::Game';
    my $use = sub { my $c = shift; @k = ('ENTER', @_); $h->{con} = { $c => 1 }; $g->use_item; $h->{con}{$c} };
    $h->{ret} = { n => 1, hurt => 5, xp => 50 };
    my $w = wages($h); my $cap = calling_cap($h);
    is(muster($h)->{all}, 6, 'the wounded are still yours');
    is(join_retinue($h, 99), max(0, $cap - 6), 'and still take up room'); $h->{ret}{n} = 1;
    is($use->('band'), 0, 'a kit is used'); is_deeply([@{ $h->{ret} }{qw(n hurt)}], [3, 3], 'on two followers');
    is($w, wages($h), 'pay is the same, wounded or not');
    $h->{pet}{hp} = 0; $h->{pet}{down} = 1;
    is($use->('band', 'ESC'), 1, 'Esc keeps the kit');
    is($use->('band', 'ENTER'), 0); ok(pet_up($h) && $h->{pet}{hp} == int(pet_max($h) / 2), 'a companion is up at half health');
    is($use->('heal1', 'DOWN', 'ENTER'), 0, 'a draught can be shared'); is($h->{ret}{hurt}, 2, 'with one follower');
    @k = ('ENTER', 'DOWN', 'ENTER'); my $fp = $h->{fp}; $g->cast;
    ok($h->{ret}{hurt} == 1 && $h->{fp} < $fp, 'a paladin can heal others');
    $g->{S}{hour} = 8; $g->pass(8, .1);
    ok(!$h->{ret}{hurt} && $h->{ret}{n} == 6 && !pet_ails($h), 'a night of rest heals everyone');
    is($use->('heal1'), 1, 'nothing is wasted on the healthy'); like($g->{S}{log}[-1][0], qr/Nobody needs/);
    my $o = new_hero(name => 'O', race => 'orc', cls => 'warrior', attr => { map { $_ => 12 } @ATTR });
    $o->{lvl} = 20; $o->{ret} = { n => 1, hurt => 5, xp => 50 }; @$o{qw(hp fp)} = @{ derive($o) }{qw(hp fp)};
    $g->{S}{h} = $o; @k = ('ENTER') x 3; $g->cast; is($o->{ret}{hurt}, 5, 'a warrior cannot');
    my %b; for (1 .. 3000) { $b{$_}++ for @{ Wyrdhearth::Battle::haul($_ % 2 ? $o : new_hero(name => 'N', race => 'elf', cls => 'mage', attr => $o->{attr}), [{ fam => 'plant', lv => 5 }])->{brews} } }
    ok($b{band}, 'plants leave bandages');
    $o->{ret} = undef; my @none = grep { $_ eq 'band' } map { @{ Wyrdhearth::Battle::haul($o, [{ fam => 'plant', lv => 5 }])->{brews} } } 1 .. 1000;
    is(@none, 0, 'but not for those who travel alone');
}
{    # the picture of the hold
    for my $r (grep { $_ ne 'walls' } @ROOMS) { is(@{ $YARD{$r} }, 3, "$r has three looks"); for (@{ $YARD{$r} }) { my (undef, @a) = @$_; ok(@a <= 6 && !(grep { length != 10 } @a), "$r fits") } }
    is(@WALLS, 4); for (@WALLS) { ok(!(grep { length != 12 } @{ $_->[1] }) && !(grep { length != 14 } @{ $_->[2] }), 'walls and gate fit') }
    my $h = new_hero(name => 'V', race => 'elf', cls => 'mage', attr => { map { $_ => 12 } @ATTR });
    my ($ui, %seen);
    $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { 'ESC' });
    my $g = bless { S => { h => $h, hour => 12, day => 9, log => [] }, ui => $ui }, 'Wyrdhearth::Game';
    for my $t (@HOLDS) { for my $l (0 .. 3) { for my $won (0, 1) { for my $hour (2, 12) {
        $h->{hold} = { type => $t, name => 'V', rooms => { map { $_ => $l } @ROOMS }, garrison => 0, stash => [], coffer => 0, raids => 0 };
        $h->{won} = $won; $g->{S}{hour} = $hour; $ui->clear; $g->hold_view(0, $_) for @ROOMS; $g->hold_view(0);
        $seen{"$l|" . $ui->{buf}[7] . $ui->{buf}[6]}++;
    } } } }
    ok(!%{ $ui->{over} }, 'all of it on the screen');
    $h->{hold} = { type => 'temple', name => 'V', rooms => { walls => 3 }, garrison => 0, stash => [], coffer => 0, raids => 0 };
    my $look = sub { $h->{won} = shift; $ui->clear; my $x = ''; local $ui->{next} = sub { $x .= $ui->text; 'ESC' }; no warnings 'redefine'; local *Wyrdhearth::Game::store = sub { }; $g->hold_menu; $x };
    unlike($look->(0), qr/First Fire/, 'no fire before the end'); like($look->(1), qr/First Fire/, 'and one after'); like($look->(1), qr/\+{6}/, 'a portcullis');
    $h->{embers} = { map { $_ => 1 } grep { $_ ne 'king' } keys %WARDEN }; $h->{hp} = 1;
    $g->first_fire; is($h->{hp}, derive($h)->{hp}, 'the fire heals'); is($h->{bless}, 5, 'and blesses');
    $h->{hp} = 1; $g->first_fire; is($h->{hp}, 1, 'once a day');
}
{    # two lists: the fallen, and those who finished
    require File::Temp; require Wyrdhearth::Save;
    my $s = Wyrdhearth::Save->new(File::Temp::tempdir(CLEANUP => 1));
    my %e = (race => 'elf', cls => 'mage', lvl => 20, kills => 1, hard => 0, title => '', day => 3);
    $s->record({ %e, name => 'Old', score => 5, won => 1, fate => 'Rekindled the First Hearth on day 3.' });    # as version 1.0 wrote it
    $s->record({ %e, name => 'New', score => 9, won => 1, keeper => 1, fate => 'Rekindled the First Hearth on day 4.' });
    $s->record({ %e, name => 'Dead', score => 1, won => 1, hard => 1, fate => 'Slain by a goose.' });
    $s->record({ %e, name => "D$_", score => 100, fate => 'Slain by a goose.' }) for 1 .. 60;
    is(join(' ', map { $_->{name} } @{ $s->keepers }), 'New Old', 'winners have a list of their own, and the dead never push them out');
    is(scalar @{ $s->hall }, 50, 'the fifty best of the fallen');
    my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { 'ESC' });
    my $g = bless { ui => $ui, save => $s }, 'Wyrdhearth::Game';
    $g->keepers; like($ui->text, qr/New .*day 3/, 'shown');
}
{    # skills of followers and companions
    my $h = new_hero(name => 'K', race => 'dwarf', cls => 'paladin', attr => { map { $_ => 12 } @ATTR });
    $h->{lvl} = 20; $h->{ret} = { n => 6, xp => 4 }; $h->{pet} = new_pet($h, 'dog');
    @$h{qw(hp fp)} = @{ derive($h) }{qw(hp fp)};
    is(skill_level($h, 'ret') . skill_free($h, 'ret'), '10', 'everyone starts at level 1 with nothing to spend');
    ok(!skill_learn($h, 'ret', 'smite'), 'no point, no skill');
    my (@k, $saw);
    my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { $saw .= $_[0]->text; @k ? shift @k : 'ESC' });
    my $g = bless { S => { h => $h, log => [], hour => 8, day => 2 }, ui => $ui }, 'Wyrdhearth::Game';
    $g->grow('ret'); ok(!defined $saw, 'nothing is asked before a level is gained');
    $h->{ret}{xp} = 5; @k = ('DOWN') x 3; push @k, 'ENTER'; $saw = ''; $g->grow('ret');
    is_deeply([$h->{ret}{sk}, $h->{ret}{on}], [{ smite => 1 }, ['smite']], 'a new level asks, and the skill is used at once');
    like($saw, qr/Learn Shield Wall/); $saw = ''; $g->grow('ret'); is($saw, '', 'asked once');
    $h->{pet}{bond} = 200; @k = ('ENTER') x 3; $g->grow('pet');
    is($h->{pet}{sk}{growl}, 3, 'a skill improves to 3'); is(skill_free($h, 'pet'), 6, 'and points can be kept for later');
    skill_learn($h, 'pet', $_) for qw(protect slash slash throat);
    is_deeply($h->{pet}{on}, [qw(growl protect slash)], 'three at once from level 7');
    skill_set($h, 'pet', 'a'); is_deeply($h->{pet}{on}, [qw(slash throat growl)], 'an aggressive set');
    is(skill_val($h->{pet}, 'pet', 'protect'), 0, 'a resting skill does nothing'); is(skill_val($h->{pet}, 'pet', 'slash'), 32);
    $h->{ret}{xp} = 60; skill_learn($h, 'ret', $_) for qw(wall medic prayer);
    @k = ('DOWN', 'ENTER'); $g->skills('ret'); is($h->{order}, 'guard', 'a defensive set also guards'); is_deeply($h->{ret}{on}, [qw(medic prayer wall)]);
    @k = ('DOWN', 'DOWN', 'ENTER'); $g->skills('ret'); is($h->{order}, 'strike'); is($h->{ret}{on}[0], 'smite');
    @k = (('DOWN') x 6, 'ENTER'); $g->skills('ret'); ok(!(grep { $_ eq 'smite' } @{ $h->{ret}{on} }), 'one can be rested');
    for my $w (sort keys %SKILL) { for (@{ $SKILL{$w} }) { ok(length skill_text($w eq "pet" ? "pet" : "ret", $_->[0], 3), "$w: $_->[1] has a text") } }
    my %log;    # every skill shows up in real fights
    for my $kind (qw(d a)) { for my $n (1 .. 60) {
        $h->{ret} = { n => 6, xp => 200, sk => { map { $_->[0] => 3 } @{ $SKILL{paladin} } } }; $h->{pet} = new_pet($h, 'dog'); $h->{pet}{sk} = { map { $_->[0] => 3 } @{ $SKILL{pet} } }; $h->{pet}{bond} = 200;
        skill_set($h, $_, $kind) for qw(ret pet); $h->{hp} = int(derive($h)->{hp} * .8);
        my $b = Wyrdhearth::Battle->new($h, Wyrdhearth::Battle::random_foes('hills', 21, 3)); $b->autoplay; my $r = $b->finish; $log{up} += $r->{up};
        my $t = join "\n", @{ $b->{log} }; for my $w ('growls', 'throat', 'pray', 'smite', 'volley', 'slowed', 'stunned', 'bleeding') { $log{$w}++ if $t =~ /$w/ }
        die if $h->{ret}{n} < 0 || band_size($h) + $r->{lost} != 6;
    } }
    is(join(' ', grep { !$log{$_} } 'up', 'growls', 'throat', 'pray', 'smite', 'volley', 'slowed', 'stunned', 'bleeding'), '', 'every skill does something');
}
{    # every class has followers with skills of their own
    ok(!(grep { @$_ != 6 || (grep { $_->[2] eq 'd' } @$_) != 3 } values %SKILL), 'three to defend, three to attack');
    my %key; for my $w (sort keys %SKILL) { for (@{ $SKILL{$w} }) { ok(!$key{ $_->[0] } || $key{ $_->[0] } eq $_->[1], "$_->[0] means one thing"); $key{ $_->[0] } = $_->[1] } }
    my %seen = (weak => 'is weakened', slow => 'is slowed', stun => 'is stunned', poison => 'is poisoned', evade => 'and misses', prayer => 'you recover');
    for my $c (@CLASSES) {
        my %log;
        for my $n (1, 8) { for my $kind (qw(d a)) { for (1 .. 45) {
            my $h = new_hero(name => 'K', race => pick(@RACES), cls => $c, attr => { map { $_ => 12 } @ATTR });
            $h->{lvl} = 20;
            $h->{ret} = { n => $n, xp => 200, sk => { map { $_->[0] => 3 } @{ skill_list($h, 'ret') } } };
            skill_set($h, 'ret', $kind); $h->{hp} = int(derive($h)->{hp} * .9);
            my $b = Wyrdhearth::Battle->new($h, Wyrdhearth::Battle::random_foes('hills', 19, 3)); $b->autoplay; my $r = $b->finish;
            die if $h->{ret}{n} < 0 || band_size($h) + $r->{lost} - $r->{raised} != $n;
            my $t = join "\n", @{ $b->{log} };
            $log{medic}++ if $r->{up}; $log{$_}++ for grep { $t =~ $seen{$_} } keys %seen; $log{ $_->[7] }++ for grep { $_->[9] && $t =~ /\Q$_->[9]/ } @{ $SKILL{$c} };
            die $t if $t =~ /\$|ARRAY|  /;
        } } }
        is(join(', ', map { $_->[1] } grep { !$log{ $_->[7] } && $_->[7] !~ /wall|cover/ } @{ $SKILL{$c} }), '', "each $c skill does something");
    }
    my $h = new_hero(name => 'K', race => 'orc', cls => 'warrior', attr => { map { $_ => 12 } @ATTR });
    my $hits = sub { my ($on) = @_; my $n = 0; for (1 .. 300) { $h->{lvl} = 20; $h->{ret} = { n => 6, xp => 200, sk => { guard => 3, lock => 3 }, on => $on }; $h->{hp} = 9999;
        my $b = Wyrdhearth::Battle->new($h, Wyrdhearth::Battle::random_foes('hills', 10, 4)); $b->_foes; $n += grep { / your doom-reavers/ } @{ $b->{log} } } $n };
    cmp_ok($hits->(['guard']), '>', 1.15 * $hits->([]), 'bodyguards take more of the blows');
    $h->{ret} = { n => 3, xp => 20, sk => { smite => 2, wall => 1, lock => 1 }, on => ['smite', 'lock'] };
    skill_tidy($h); is_deeply([$h->{ret}{sk}, $h->{ret}{on}, skill_free($h, 'ret')], [{ lock => 1 }, ['lock'], 2], 'skills of another craft are given back as points');
}
{    # names that rise
    for my $r (@RACES) { for my $c (@CLASSES) {
        my $h = new_hero(name => 'K', race => $r, cls => $c, attr => { map { $_ => 12 } @ATTR });
        my @n = map { $h->{ret} = { n => 3, xp => $_ }; (calling($h))[2] } 0, 30, 110;
        ok((grep { length } @n) == 3 && $n[0] ne $n[1] && $n[1] ne $n[2] && !(grep { length > 15 } @n[1, 2]), join ', then ', @n);
    } }
    my $h = new_hero(name => 'K', race => 'dwarf', cls => 'paladin', attr => { map { $_ => 12 } @ATTR });
    my $saw = ''; my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { $saw .= $_[0]->text; 'ESC' });
    my $g = bless { S => { h => $h, log => [] }, ui => $ui }, 'Wyrdhearth::Game';
    $h->{ret} = { n => 3, xp => 30 }; $g->grow('ret'); like($saw, qr/Your oathsworn are now known as.*oathkeepers/s, 'a new name is announced');
    $saw = ''; $g->grow('ret'); is($saw, '', 'once');
}
{    # skills open one after another
    my $h = new_hero(name => 'K', race => 'goblin', cls => 'mage', attr => { map { $_ => 12 } @ATTR });
    my $open = sub { my ($w, $xp) = @_; $h->{ret} = { n => 3, xp => $xp }; $h->{pet} = new_pet($h, 'cat'); $h->{pet}{bond} = $xp;
        join ' ', map { $_->[0] } grep { my $k = $_->[0]; my $r = $h->{$w}; delete $r->{sk}; my $ok = skill_learn($h, $w, $k); $ok } @{ skill_list($h, $w) } };
    is($open->('ret', 5), 'shield grasp', 'the first of each kind at the first gain'); is($open->('pet', 5), 'growl slash');
    is($open->('ret', 20), 'shield armour grasp', 'level 4'); is($open->('ret', 30), 'shield armour grasp lightning', 'level 5');
    is($open->('ret', 85), 'shield armour blur grasp lightning fireball', 'level 8 has them all');
    $h->{ret} = { n => 3, xp => 9999 }; is(skill_level($h, 'ret'), 10, 'ten is the highest');
    $h->{ret} = { n => 3, xp => 5, sk => { fireball => 1 }, on => ['fireball'] }; ok(skill_val($h->{ret}, 'ret', 'fireball'), 'what is known stays known');
    my $saw = ''; my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { $saw .= $_[0]->text; 'ESC' });
    my $g = bless { S => { h => $h, log => [] }, ui => $ui }, 'Wyrdhearth::Game';
    $h->{ret} = { n => 3, xp => 5 }; $g->learn('ret'); like($saw, qr/Fireball \(level 8\)/, 'and the rest are shown with their level');
}
{    # lasting spells
    for my $c (@CLASSES) {
        my $h = new_hero(name => 'K', race => 'human', cls => $c, attr => { map { $_ => 12 } @ATTR }); $h->{lvl} = 20;
        my @l = lasting($h); is(scalar @l, $c =~ /mage|cleric|shaman|necro/ ? 2 : 0, "$c lasting spells");
        for my $a (@l) {
            my $k = $a->[4]{boon}; my $d = derive($h); $h->{fp} = 100;
            boon_cast($h, $a); my $e = derive($h);
            is($h->{fp}, 100 - $a->[2], "$a->[1] costs focus"); ok($e->{$_} > $d->{$_}, "$a->[1] raises $_") for keys %{ $BOON{$k}{b} };
            ok(length boon_text($h, $k)); is_deeply([boon_tick($h, $BOON{$k}{h} - 1)], []); is_deeply([boon_tick($h, 1)], [$BOON{$k}{n}], 'and it ends');
            is_deeply([@{ derive($h) }{qw(pow arm thorn)}], [@$d{qw(pow arm thorn)}], 'leaving nothing behind');
        }
    }
    my $h = new_hero(name => 'K', race => 'human', cls => 'mage', attr => { map { $_ => 12 } @ATTR }); $h->{lvl} = 5; $h->{fp} = 99;
    my $b = Wyrdhearth::Battle->new($h, Wyrdhearth::Battle::random_foes('hills', 3, 1)); my $thorn = $b->{d}{thorn};
    ok($b->act('skill', ab => (lasting($h))[1])); cmp_ok($b->{d}{thorn}, '>', $thorn, 'cast in a fight, it works at once'); is($h->{boon}{runes}, 12);
}
{    # two blades
    my $mk = sub { my ($cls, $lv) = @_; my $h = new_hero(name => 'K', race => 'human', cls => $cls, attr => { map { $_ => 12 } @ATTR }); $h->{lvl} = $lv; $h };
    my %it = map { $_->[0] => { make_item(3, 0, slot => 'weapon', type => $_->[1])->%*, n => ucfirst $_->[0], el => 'fire' } } ['dirk', 'dagger'], ['shortsword', 'sword'], ['longsword', 'sword'], ['bow', 'bow'];
    my $r = $mk->('rogue', 3);
    is(join(' ', grep { off_hand($r, $it{$_}) } sort keys %it), 'dirk shortsword', 'small blades only');
    ok(!off_hand($mk->('rogue', 2), $it{dirk}) && !off_hand($mk->('warrior', 9), $it{shortsword}), 'rogues only, from level 3');
    my $before = derive($r);
    push @{ $r->{pack} }, $it{dirk}; ok(equip($r, 0, 'off')); my $d = derive($r);
    ok($r->{gear}{off} == $it{dirk} && $r->{gear}{weapon} && $d->{twin} > 0 && $d->{power} == $before->{power}, 'the off hand strikes on its own');
    my $n = 0; for (1 .. 40) { $r->{hp} = 999; my $b = Wyrdhearth::Battle->new($r, Wyrdhearth::Battle::random_foes('hills', 4, 2)); $b->act('attack'); $n++ if grep { /off hand/i } @{ $b->{log} } } cmp_ok($n, '>', 30, 'after each attack');
    unequip($r, 'off'); is(derive($r)->{twin}, 0); is(best_slot($r, $it{bow}), 'weapon');
    my $g = bless { S => { h => $r } }, 'Wyrdhearth::Game';
    my $t = join "\n", map { ref $_ ? $_->[0] : $_ } $g->item_page($it{dirk});
    like($t, qr/Wielded in the/); like($t, qr/worn +this/); like($t, qr/Damage +\S+ +\d+/); ok(!(grep { length > 30 } grep { /^(?:Damage|Level|Armour)/ } split /\n/, $t), 'columns fit');
    for (1 .. 300) { my $i = make_item(10, 1 + int rand 4); my @p = $g->item_page($i); die unless (item_lines($i))[1] =~ /^(?:Worn|Wielded|Held)/ && @p > 5 }
    pass('every item says where it goes');
}
use Wyrdhearth::World qw(d_light);
{    # dungeon craft
    my %h = map { my ($r, $c) = split / /; $_ => new_hero(name => 'K', race => $r, cls => $c, attr => { map { $_ => 12 } @ATTR }) } 'human warrior', 'elf mage', 'dwarf cleric', 'human rogue', 'elf rogue';
    my @s = map { find_chance($h{$_}, 'secret') } 'human warrior', 'human rogue', 'dwarf cleric', 'elf mage'; is_deeply([sort { $a <=> $b } @s], \@s, 'elves see most, then dwarves, then rogues');
    cmp_ok(find_chance($h{'human rogue'}, 'traps'), '>', 2 * find_chance($h{'dwarf cleric'}, 'traps'), 'rogues find traps');
    my $W = $Wyrdhearth::World::DW;
    my $room = sub {
        my ($hero, $chest, $keys, %f) = @_; my $saw = '';
        my $ui = Wyrdhearth::UI::Fake->new(24, 80, sub { $saw .= $_[0]->text; shift @$keys // 'ESC' });
        my $f = { n => 1, lv => 3, last => 0, traps => {}, mon => [], x => 2, y => 2, map => [map { my $t = $_ =~ /^[1-3]$/ ? '#' . '.' x 20 . '#' : '#' x 22; $t . ' ' x ($W - 22) } 0 .. $Wyrdhearth::World::DH - 1], seen => [('0' x $W) x $Wyrdhearth::World::DH], %f };
        substr($f->{map}[2], 10, 1) = '$', $f->{chest} = { '10,2' => $chest } if $chest;
        my $g = bless { S => { h => $hero, log => [], dun => { f => $f, site => 0, floors => 2, col => 'grey' }, w => { sites => [{ n => 'Hole', t => 'D', lv => 3 }] }, turns => 0, hour => 8, day => 1, quests => [] }, ui => $ui, pause => 0 }, 'Wyrdhearth::Game';
        $hero->{hp} = derive($hero)->{hp};
        return ($g, $f, \$saw);
    };
    my ($g, $f, $saw) = $room->($h{'human warrior'}, {}, []);
    $g->explore; ok(abs($f->{x} - 10) == 1 && $f->{map}[2] =~ /\$/, 'x stops beside a chest and leaves it shut'); like($g->{S}{log}[-1][0], qr/Step onto it/);
    my $gold = $h{'human warrior'}{gold}; $g->dungeon_use; ok($f->{map}[2] !~ /\$/ && $h{'human warrior'}{gold} > $gold, 'Enter opens it from there');
    ($g, $f, $saw) = $room->($h{'human warrior'}, {}, []); $g->explore; $g->explore; ok($f->{map}[2] =~ /\$/, 'x again walks on'); like($g->{S}{log}[-2][0], qr/leaving a chest/);
    ($g, $f, $saw) = $room->($h{'human warrior'}, { lock => 1 }, []); $g->explore; $g->dungeon_use; like($$saw, qr/Force it open/); ok($f->{map}[2] =~ /\$/, 'left alone, it stays locked');
    ($g, $f, $saw) = $room->($h{'human warrior'}, { lock => 1 }, []);
    { my ($open, $jam, $told, $again) = (0, 0, 0, 0);
      for (1 .. 150) { my $w = $h{'human warrior'}; my $gold = $w->{gold}; $w->{pack} = []; ($g, $f, $saw) = $room->($w, { lock => 1 }, [('ENTER') x 200]); $g->explore; $g->dungeon_use;
        die if $f->{map}[2] =~ /\$/ || %{ $f->{chest} }; my $j = $$saw =~ /Jammed/; $j ? $jam++ : $open++; die if $j && $w->{gold} != $gold || !$j && $w->{gold} <= $gold;
        if ($$saw =~ /more bent/) { $again++; $told++ if $$saw =~ /The chest wins this round. You lose \d+/ } }
      ok($open > 30 && $jam > 15, "force opens some chests ($open) and jams others ($jam)"); ok($again && $told == $again, 'a failure is told in the menu'); }
    for my $w (qw(head body hands feet)) { my @l = item_lines(make_item(5, 2, slot => $w, wt => 1)); is($l[0], 'Magic leather, level 5', "$w is named once"); like($l[1], qr/$w/) }
    is((item_lines(make_item(5, 2, slot => 'weapon', type => 'sword')))[0], 'Magic sword, level 5', 'weapons are as they were');
   
    ($g, $f, $saw) = $room->($h{'human rogue'}, { lock => 1, trap => 1 }, [('ENTER') x 200]); $g->explore; $g->dungeon_use; like($$saw, qr/Pick the lock/); ok($f->{map}[2] !~ /\$/, 'a rogue picks it');
    my ($found, $hurt) = (0, 0);
    for (1 .. 60) { $h{'human rogue'}{xp} = 0; ($g, $f, $saw) = $room->($h{'human rogue'}, undef, ['ENTER'], traps => { '6,2' => 1 }); $g->_notice(d_light($f), 1); my $n = 0; $f->{x} = 4; $g->_notice(d_light($f)); $found++ if $$saw =~ /Disarm it/; $hurt++ if $h{'human rogue'}{hp} < derive($h{'human rogue'})->{hp}; die if $$saw && $f->{traps}{'6,2'} }
    cmp_ok($found, '>', 30, 'a rogue sees most traps in time'); cmp_ok($hurt, '<', $found, 'and disarms many');
    ($g, $f, $saw) = $room->($h{'human warrior'}, undef, ['ESC'], armed => { '3,2' => 1 }); substr($f->{map}[2], 3, 1) = '^'; $g->dungeon_step(1, 0); is($f->{x}, 2, 'nobody walks into a known trap without being asked');
    $found = 0; for (1 .. 40) { ($g, $f, $saw) = $room->($h{'elf mage'}, undef, [], secret => { '3,0' => 1 }); $g->_notice(d_light($f)); $found++ if $f->{map}[0] =~ /\+/ } cmp_ok($found, '>', 28, 'elves see secret doors');
    ok(casts($h{'elf mage'}) && !casts($h{'human warrior'})); ($g, undef, $saw) = $room->($h{'elf mage'}, undef, []); Wyrdhearth::Fight::choose($g, abilities($h{'elf mage'})); like($$saw, qr/Spells/, 'casters have spells');
}
for my $c (@CLASSES) { for (grep { $_->[4]{self} } @{ $CLASS{$c}{ab} }) { like(self_text($_), qr/^\w+: \S.*\S for \d turns$/, "$_->[1] says what it does and for how long") } }
done_testing;
