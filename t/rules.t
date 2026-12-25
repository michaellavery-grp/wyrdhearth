use strict; use warnings; use Test::More; use FindBin; use lib "$FindBin::Bin/../lib";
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
    is(gain_xp($h, xp_need(1)), 1); is($h->{lvl}, 2); is(gain_xp($h, 1e7), 18, 'stops at 20'); is($h->{lvl}, 20); is($h->{xp}, 0);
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
done_testing;
