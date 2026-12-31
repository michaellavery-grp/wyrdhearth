package Wyrdhearth::Game;    # the rest of the Game class: claiming the land, raising armies, meeting hosts
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use List::Util qw(max min first shuffle sum0);
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules;
use Wyrdhearth::Battle;
use Wyrdhearth::World;
use Wyrdhearth::War qw(unit army_size army_strength unit_strength make_host host_strength trait_lines dwelling_cost engine_text);
use Wyrdhearth::Field;

# ================================================================ guilds
sub guild ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my ($name, $rank, $who, undef, $door) = @{ $GUILD{ $h->{cls} } };
    for my $q (grep { $g->task_done($_) } @{ $S->{quests} }) { $g->_reward($q) }
    @{ $S->{quests} } = grep { !$_->{paid} } @{ $S->{quests} };
    while (1) {
        my $n = guild_rank($h);
        my $next = $n < $#$rank ? $rank->[$n + 1] : '';
        my $f = $g->found_on;
        my @ladder = map { [sprintf('%s %-19s level %d', $_ <= $n ? '*' : ' ', $rank->[$_], $GUILD_AT[$_]), $_ == $n ? 'yellow' : $_ < $n ? 'lime' : 'grey'] } reverse 0 .. $#$rank;
        my @m;
        push @m, ['land', { t => $f->{charter} ? 'The Founding: ' . $g->found_short : 'Take up the charter of your land', c => 'yellow', d => $f->{charter} ? [$g->found_text] : ['The great undertaking of your life, or at least of the next five levels.'] }] if $f;
        push @m, ['trial', { t => "Stand trial for $next", off => !guild_due($h), c => 'orange', d => [@ladder, '', guild_due($h) ? "One fight, alone, against $who. Nobody dies of it." : ["Open at level $GUILD_AT[$n + 1].", 'orange'], ['+2% power and +5 health.', 'lime']] }] if $next;
        push @m, ['work', { t => 'Commissions', d => ['Dungeons to clear and Wardens to bring down: work for people who can do it.', '', ($n ? "As " . guild_title($h) . ' you are paid ' . 10 * $n . '% more.' : 'Higher ranks are paid more.')] }];
        push @m, ['leave', { t => 'Leave', d => \@ladder }];
        $ui->clear;
        my ($i) = $ui->menu(title => "$name: " . guild_title($h), text => $door, items => [map { $_->[1] } @m], cur => (first { !$m[$_][1]{off} } 0 .. $#m));
        return if !defined $i || $m[$i][0] eq 'leave';
        if ($m[$i][0] eq 'trial') { $g->_trial; next }
        if ($m[$i][0] eq 'work') { $g->_commissions; next }
        if (!$f->{charter}) { $g->_charter } else { $ui->say('The Founding', [$g->found_text]) }
    }
}
sub _commissions ($g) {    # the same offers in every hall: they are kept under the name 'guild'
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $w = $S->{w};
    my $book = $S->{board}{guild};
    if (!$book || $S->{day} - $book->{day} >= 4) {
        my $near = sub ($t) { (sort { abs($w->{sites}[$a]{lv} - $h->{lvl}) <=> abs($w->{sites}[$b]{lv} - $h->{lvl}) || $a <=> $b } grep { $w->{sites}[$_]{t} eq $t && !$w->{sites}[$_]{done} } 0 .. $#{ $w->{sites} }) };
        my @d = $near->('D');
        my @o = map { my $t = $w->{sites}[$_]; { k => 'clear', site => $_, lv => $t->{lv}, gold => 40 + 22 * $t->{lv}, xp => .45, item => $t->{lv} > 7 ? 3 : 2, t => "Clear $t->{n}", d => "Someone should go down into $t->{n} and come back up again, and leave it empty." } } @d[0 .. min(1, $#d)];
        if (my ($i) = grep { $w->{sites}[$_]{lv} <= $h->{lvl} + 3 } $near->('W')) { my $t = $w->{sites}[$i]; push @o, { k => 'clear', site => $i, lv => $t->{lv}, gold => 80 + 40 * $t->{lv}, xp => .5, item => 4, t => "Fell the Warden: $t->{n}", d => "One of the six who keep the Embers. The guild would like it noted who sent you." } }
        $book = $S->{board}{guild} = { day => $S->{day}, offers => \@o };
    }
    while (1) {
        my %has = map { ($_->{site} // -1) => 1 } @{ $S->{quests} };
        my @o = grep { !$has{ $_->{site} } && !$w->{sites}[ $_->{site} ]{done} } @{ $book->{offers} };
        return $ui->say('Commissions', 'Nothing in the book that is not already in hand. Come back in a few days.') unless @o;
        $ui->clear;
        my $more = 1 + .1 * guild_rank($h);
        my ($i) = $ui->menu(title => 'Commissions', text => 'You carry ' . scalar(@{ $S->{quests} }) . ' of 5 tasks. Any notice board or guild hall pays for finished work.', items => [map { { t => $_->{t}, d => [[$_->{t}, 'yellow'], $_->{d}, '', 'Reward: ' . int($_->{gold} * $more) . ' gold and ' . ($_->{item} == 4 ? 'an ' : 'a ') . lc($RARITY[ $_->{item} ][0]) . ' item', "About level $_->{lv}"] } } @o]);
        return unless defined $i;
        if (@{ $S->{quests} } >= 5) { $ui->say('Commissions', 'You have enough to do already.'); next }
        my $q = { %{ $o[$i] }, gold => int($o[$i]{gold} * $more) };
        push @{ $S->{quests} }, $q;
        my $t = $w->{sites}[ $q->{site} ];
        reveal_around($w, $t->{x}, $t->{y}, 2);
        $t->{known} = 1;
        $g->log("Commission taken: $q->{t}", 'tan');
    }
}
sub _trial ($g) {    # one to one, and never to the death
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my ($name, $rank, $who, $verb) = @{ $GUILD{ $h->{cls} } };
    my $title = $rank->[ guild_rank($h) + 1 ];
    return unless $ui->confirm("The trial for $title", ucfirst "$who takes off a coat, folds it, and beckons. Companion and followers must wait outside. Your health is $h->{hp} of " . derive($h)->{hp} . '. Begin?');
    $g->{fighting} = 1;
    my $bt = Wyrdhearth::Fight::run($g, [Wyrdhearth::Battle::make_foe([$who, 1, .9, 'folk', [$verb, 'phys', 1.3]], $h->{lvl}, boss => 2.2)], alone => 1);
    $g->{fighting} = 0;
    my $end = $bt->over;    # no finish: nobody is looted, and nobody is raised
    if ($end ne 'won') {
        $h->{hp} = max(1, $h->{hp}, int(derive($h)->{hp} * .2));
        $g->log("You fail the trial for $title.", 'orange');
        return $ui->say('Not yet', [ucfirst "$who helps you up. \"Better,\" you are told. \"Come back when you have slept.\""]);
    }
    $h->{guild} = guild_rank($h) + 1;
    $ui->say($title, [ucfirst("$who sits down rather suddenly, and starts to laugh. The whole hall gets to its feet."), '', ["You are now $title of $name.", 'yellow'], ['+2% power, +5 health.', 'lime']]);
    $g->log("You are now $title of $name.", 'yellow');
    $g->xp(int(xp_need($h->{lvl}) * .2));
    $g->store;
}
# ================================================================ the map answers
sub win_ground ($g, $x, $y, $r) { my $n = tame($g->{S}{w}, $x, $y, $r); $g->log('The land around it changes. Something has let go.', 'lime') if $n > 4; $n }
sub tame_land ($g) {    # your own country grows with the Founding, and then with the hold
    my ($h, $S) = ($g->h, $g->{S});
    my $f = $h->{found} or return 0;
    my $k = $h->{hold};
    my $at = $k || (defined $f->{site} ? $S->{w}{sites}[ $f->{site} ] : return 0);
    return tame($S->{w}, $at->{x}, $at->{y}, $k ? 5 + int(keys(%{ $k->{dw} || {} }) / 2) : 1 + int($f->{step} * .6));
}
sub tame_past ($g) {    # chronicles from before the map could change
    my $w = $g->{S}{w};
    return if $w->{tame};
    tame($w, $_->{x}, $_->{y}, $_->{t} eq 'W' ? 5 : 2) for grep { $_->{done} && $_->{t} =~ /[DW]/ } @{ $w->{sites} };
    $g->tame_land;
}
# ================================================================ the Founding
# ================================================================ the Founding
# $h->{found}: biome, step (index into @FOUND), wild => three of %WILD, kin => powers won over, got and need
# (foes driven out), tries, site => index, heart => raised, done => the land is yours, old => had a hold already.
sub homeland ($h) { @{ $HOMELAND{ $h->{race} }{ $h->{cls} } } }
sub found_check ($g) {    # heroes who are called, and chronicles from before there was a Founding
    my ($h, $S) = ($g->h, $g->{S});
    return if $h->{found} || !$h->{ret} || $h->{lvl} < $CALLING_LEVEL;
    my ($b, $kind, $heart, $land) = homeland($h);
    if ($h->{hold}) {    # built before this was asked of anyone
        $h->{found} = { biome => $b, step => scalar @FOUND, wild => [], kin => 2, heart => 1, done => 1, old => 1 };
        $g->tame_land;
        return $g->ui->say('Old roots', ["Nobody asked you to prove your claim when you built $h->{hold}{name}. Somebody has been doing it for you, quietly, at night. This morning there is something new in the yard:", '', [ucfirst $heart, 'yellow'], [$HEART{$kind}{perk}, 'lime'], '',
            'People have started arriving at the gate, asking where to sign. Look for "Raise an army" at home.']);
    }
    $h->{found} = { biome => $b, step => 0, wild => [(shuffle 0 .. $#{ $WILD{$b} })[0 .. 2]], kin => 0, got => 0, need => 12, tries => 0 };
    stamp_land($S->{w}, $b) unless seek_land($S->{w}, @$S{qw(x y)}, $b);    # every people has its country, even here
    $g->ui->say('A letter from your guild', ["$GUILD{ $h->{cls} }[0] has heard about your " . (calling($h))[2] . ". A title needs a place to put it, and there is a charter in the archive with your name on it. It has been there for some time. The ink is older than you are.", '', ['Go to your guild, in any town, to take it up.', 'yellow']]);
    $g->log('Your guild has a charter for you. It has a hall in every town.', 'yellow');
}
sub _charter ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my ($b, $kind, $heart, $land) = homeland($h);
    $h->{found}{charter} = 1;
    my $many = (calling($h))[2];
    $g->ui->say('A land of your own', ["Your $many have been talking among themselves. A title needs a place to put it. They all know the name already, though none of them has been there:", '', [ucfirst $land, 'yellow'], "It lies somewhere in $BIOME{$b}{n}.", '',
        "Find it. Make your peace with what lives there, or fight it. $HEART{$kind}{verb} $heart in the middle of it. Only then will it bear a hold of yours." =~ s/(?<=\. )(plant|carve|raise|light|open|dig)/ucfirst $1/er, '',
        ['The Founding runs from level 9 to 14, a step at a time. Nobody passes level 14 until their land is won; experience you earn meanwhile is kept for you.', 'tan'], 'Press g or t to follow it.'], w => 66);
    $g->log("Seek $land, in $BIOME{$b}{n}.", 'yellow');
}
sub found_on ($g) { my $f = $g->h->{found}; $f && !$f->{done} ? $f : undef }
sub found_short ($g) {    # at most 20 letters
    my $f = $g->found_on or return '';
    my $s = $FOUND[ $f->{step} ];
    return 'see your guild' unless $f->{charter};
    return "wait for level $s->[0]" if $g->h->{lvl} < $s->[0];
    return $s->[1] eq 'settle' ? "settle it $f->{got}/$f->{need}" : $s->[2];
}
sub found_text ($g) {    # what the present step asks
    my $h = $g->h;
    my $f = $g->found_on or return;
    my ($b, $kind, $heart, $land) = homeland($h);
    return 'Your guild holds the charter of your land. Go to its hall, in any town.' unless $f->{charter};
    my ($lv, $k) = @{ $FOUND[ $f->{step} ] };
    my $w = $k eq 'power' ? $WILD{$b}[ $f->{wild}[ { 1 => 0, 2 => 1, 4 => 2 }->{ $f->{step} } ] ] : undef;
    my $t = { seek => "Find $land, somewhere in $BIOME{$b}{n}. Go there and search.", power => $w && ucfirst("$w->[0] was here before you. Make peace with it, or fight it."), settle => "Drive out what preys on $land: $f->{got} of $f->{need} foes, anywhere in $BIOME{$b}{n}.",
        raise => ucfirst("$HEART{$kind}{verb} $heart. $HEART{$kind}{need} It takes " . $g->_heart_cost . ' gold.'), claim => 'Somebody says that this land is theirs. They are coming to say it to your face.' }->{$k};
    return ($t, $h->{lvl} < $lv ? ["You must be level $lv.", 'orange'] : ());
}
sub _heart_cost ($g) { 40 * max(13, min(15, $g->h->{lvl})) }
sub found_aim ($g) {    # like task_aim
    my ($h, $S) = ($g->h, $g->{S});
    my $f = $g->found_on or return;
    my $land = (homeland($h))[3];
    if (!$f->{charter}) { my $t = nearest_town($S->{w}, @$S{qw(x y)}); return { x => $t->{x}, y => $t->{y}, n => $t->{n}, steps => $g->steps_to($t), d => [$g->found_text] } }
    if (defined $f->{site}) { my $s = $S->{w}{sites}[ $f->{site} ]; return { x => $s->{x}, y => $s->{y}, n => $s->{n}, steps => $g->steps_to($s), d => [$g->found_text] } }
    my $n = $BIOME{ $f->{biome} }{n};
    my $r = seek_land($S->{w}, @$S{qw(x y)}, $f->{biome}) or return { steps => 999, n => $n, d => ["You know no way to $n."] };
    return { x => $S->{x}, y => $S->{y}, n => $n, steps => 0, hunt => 1, d => ["You are in $n.", '', "Search for $land. It takes some hours, and the place may not be empty."] } unless $r->{steps};
    my ($dx, $dy) = ($r->{x} - $S->{x}, $r->{y} - $S->{y});
    my $way = join('-', (abs $dy * 2 > abs $dx ? $dy < 0 ? 'north' : 'south' : ()), (abs $dx > abs $dy ? $dx < 0 ? 'west' : 'east' : ()));
    return { %$r, n => $n, way => $way, lost => known_at($S->{w}, $r->{x}, $r->{y}) ? 0 : 1, d => [$g->found_text, '', "The nearest wild enough lies about $r->{steps} steps to the $way, in level $r->{lv} country."] };
}
sub found_go ($g) {
    my $S = $g->{S};
    return $g->log('First find your way out of here.', 'grey') if $S->{dun};
    my $a = $g->found_aim or return;
    return $g->found_search if $a->{hunt};
    return $g->log("You know no way to $a->{n}.", 'grey') unless defined $a->{x};
    return $g->visit(site_at($S->{w}, @$S{qw(x y)})) unless $a->{steps};
    return $g->log("Nobody you know has seen $a->{n}. The old songs say: $a->{way}, about $a->{steps} steps. Walk, and look.", 'yellow') if $a->{lost};
    if ($g->journey_to($a->{x}, $a->{y}, $a->{n}) && !defined $g->h->{found}{site}) { $g->log("This is $a->{n}. Press g and choose your land again to search.", 'tan') }
}
sub found_search ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my $f = $h->{found};
    my $land = (homeland($h))[3];
    return $g->log('Search on open ground.', 'grey') if site_at($S->{w}, @$S{qw(x y)});
    $g->pass(3 + int rand 3);
    if (!chance(30 + 30 * $f->{tries}++)) {
        $g->log(pick('An old boundary stone, with your people\'s mark on it. You are close.', 'It is very like the songs, but the stream is on the wrong side.', 'Someone lived here, once, and left in good order. Farther in, then.'), 'tan');
        return $g->fight($g->foes($f->{biome}), open => 1) if chance(60);
        return;
    }
    $f->{site} = scalar @{ $S->{w}{sites} };
    add_site($S->{w}, t => 'C', x => $S->{x}, y => $S->{y}, n => ucfirst $land, lv => 14, known => 1);
    $f->{step} = 1;
    $g->tame_land;
    $g->ui->say(ucfirst $land, [pick('You come over a rise, and stop, because you have been here before. You have not. But your hands know where the door should go.', 'The songs had it nearly right. They left out the light, and how quiet it is, and that it would be waiting.', 'Your followers fall silent one after another. Someone takes off a hat.'), '',
        'It is also occupied. Something very large has just turned its head.', '', ["$land is on your map (C)." =~ s/^(\w)/uc $1/er, 'yellow']]);
    $g->log("You have found $land.", 'yellow');
    $g->xp(int(xp_need($h->{lvl}) * .15));
    $g->store;
}
sub _found_next ($g, $share) {
    my $h = $g->h;
    $h->{found}{step}++;
    $g->log('Look at the map: the land is beginning to know you.', 'lime') if $g->tame_land;
    $g->store;
    $g->xp(int(xp_need($h->{lvl}) * $share));
}
sub land ($g, $s) {    # standing on it
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $f = $h->{found} or return;
    my ($b, $kind, $heart, $land) = homeland($h);
    while (1) {
        my $done = $f->{done};
        my ($lv, $k) = $done ? ($HOLD_LEVEL, 'build') : @{ $FOUND[ $f->{step} ] };
        my $wait = $h->{lvl} < $lv;
        my $act = { power => 'Go and meet it', settle => 'Hunt along the borders', raise => ucfirst("$HEART{$kind}{verb} $heart"), claim => 'Meet the claimant', build => 'Raise your hold here' }->{$k};
        my @art = $f->{heart} ? ((map { [$_, $HEART{$kind}{col}] } @{ $HEART{$kind}{art} }), [ucfirst $heart, 'yellow'], [$HEART{$kind}{perk}, 'lime']) : ();
        my $safe = $f->{step} > 3;
        $ui->clear;
        my ($i) = $ui->menu(title => ucfirst($land) . "   Health $h->{hp}/" . derive($h)->{hp}, text => join("\n", map { ref $_ ? $_->[0] : $_ } $done ? ('This land is yours. Everything on it knows your step.', $wait ? "You must be level $lv to build." : ()) : $g->found_text),
            items => [{ t => $wait ? "$act (level $lv)" : $act, off => $wait, c => 'yellow', d => \@art }, { t => $safe ? 'Rest here (safe, 8 hours)' : 'Camp', d => \@art }, { t => 'Leave', d => \@art }], cur => $wait ? 2 : 0);
        return if !defined $i || $i == 2;
        if ($i == 1) {
            if ($safe) { $g->pass(8, .12); $g->log('You sleep on your own ground, and nothing disturbs you.', 'lime') } else { $g->camp }
            next;
        }
        if ($k eq 'build') { $g->build_hold; return }
        if ($k eq 'settle') { $g->hunt($b); return }
        my $did = $k eq 'power' ? $g->_power : $k eq 'raise' ? $g->_raise_heart : $g->_claimant;
        return unless $did;
        return if $h->{hold} || $S->{x} != $s->{x} || $S->{y} != $s->{y};
    }
}
sub _power ($g) {    # one of the great wild things: make peace or fight. True when settled
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $f = $h->{found};
    my $w = $WILD{ $f->{biome} }[ $f->{wild}[ { 1 => 0, 2 => 1, 4 => 2 }->{ $f->{step} } ] ];
    my ($a1, $how, $yes) = @{ $PARLEY{ $h->{cls} } };
    my $m = mod(derive($h)->{$a1}) + int($h->{lvl} / 4) + ($h->{race} eq 'halfling' ? 2 : 0);
    my $kin = $KIN{ $f->{biome} }[1];
    my ($i) = $ui->menu(title => ucfirst $w->[0], text => "$w->[5]\n\nWon over, it will send its kindred ($kin) to your hold one day. You get one chance, and if it goes badly it attacks. Slain, it leaves you treasure, and nobody.", items => [
        { t => sprintf('%s  [%s, %d%%]', $how, $ATTR_NAME{$a1}, clamp((6 + $m) * 5, 5, 95)) }, { t => 'Fight it', c => 'red' }, { t => 'Not yet' }]);
    return 0 if !defined $i || $i == 2;
    if ($i == 0) {
        my ($ok, $r, undef, $need) = check($h, $a1, 4);
        if ($ok) {
            $f->{kin}++;
            $ui->say(ucfirst $w->[0], [$yes, '', ["$ATTR_NAME{$a1}: rolled $r " . sprintf('%+d', $m) . " against $need. Success.", 'lime'], ["Its kindred will answer you: $kin.", 'orange']]);
            $g->log(ucfirst("$w->[0] is at peace with you."), 'lime');
            $g->_found_next(.25);
            return 1;
        }
        $ui->say(ucfirst $w->[0], ['For a moment you think it has worked.', '', ["$ATTR_NAME{$a1}: rolled $r " . sprintf('%+d', $m) . " against $need. Failure.", 'red']]);
    }
    my $lv = $FOUND[ $f->{step} ][0];
    my $foe = Wyrdhearth::Battle::make_foe([@$w[0 .. 4]], $lv, boss => 2.4);
    return 0 unless $g->fight([$foe]) eq 'won';
    $g->log(ucfirst("$w->[0] will not be seen here again."), 'orange');
    $g->_found_next(.15);
    return 1;
}
sub _raise_heart ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $f = $h->{found};
    my ($b, $kind, $heart, $land) = homeland($h);
    my $H = $HEART{$kind};
    my $cost = $g->_heart_cost;
    return 0 unless $ui->confirm(ucfirst $heart, "$H->{need} The work takes a day and $cost gold, and it will be noticed. Expect two attacks, one after the other. Begin?");
    return 0 if $h->{gold} < $cost && !$g->_pay($cost);
    $g->pass(10, .06);
    for my $wave (1, 2) {
        $ui->say($wave == 1 ? 'Something has noticed' : 'It is not over', $wave == 1 ? 'The work has hardly begun when the birds go up, all of them, all at once. Your people form a ring around the place and look outward.' : 'You have time to drink, and to look at each other. Then the ground begins to shake again, from the other side.');
        return 0 unless $g->fight(Wyrdhearth::Battle::random_foes($b, 13 + $wave, 2 + $wave)) eq 'won';
        if ($wave == 1) { my $d = derive($h); $h->{hp} = min($d->{hp}, int($h->{hp} + $d->{hp} * .4)); $h->{fp} = min($d->{fp}, int($h->{fp} + $d->{fp} * .4)) }
    }
    $h->{gold} = max(0, $h->{gold} - $cost);
    $f->{heart} = 1;
    $ui->say(ucfirst $heart, [(map { [$_, $H->{col}] } @{ $H->{art} }), '', $H->{done}, '', ["$H->{perk}, for good.", 'lime']], w => 66);
    $g->log(ucfirst("$heart stands in $land."), 'yellow');
    $g->_found_next(.25);
    return 1;
}
sub _claimant ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $f = $h->{found};
    my $land = (homeland($h))[3];
    my $c = $CLAIMANT{ $f->{biome} };
    my ($i) = $ui->menu(title => ucfirst $c->[0], text => $c->[5], items => [{ t => '"Then come and take it."', d => ['A hard fight, against one foe of level 14. Rest first, and bring draughts.'] }, { t => 'Ask for a little time', d => ['It is granted, with a smile.'] }]);
    return 0 if !defined $i || $i;
    return 0 unless $g->fight([Wyrdhearth::Battle::make_foe([@$c[0 .. 4]], 14, boss => 3.6)]) eq 'won';
    $f->{done} = 1;
    $f->{step}++;
    $g->tame_land;
    $ui->say('Yours', ["$c->[0] looks surprised, and then looks like nothing at all. The wind changes. Behind you, one after another, your people kneel; you tell them to get up, and they do not." =~ s/^(\w)/uc $1/er, '', [ucfirst("$land is yours."), 'yellow'], '',
        $h->{lvl} >= $HOLD_LEVEL ? 'You can raise your hold here now.' : "At level $HOLD_LEVEL you can raise your hold here. Nothing holds you back any longer: experience you have saved up counts from now."]);
    $g->log(ucfirst("$land is yours."), 'yellow');
    $g->store;
    $g->xp(int(xp_need(14) * .2));
    return 1;
}

# ================================================================ armies
# Home: $k->{army}; marching with you: $h->{army}; both { unit => how many }. $k->{dw}{unit} = { l => 1 or 2,
# stock => ready to hire }. $k->{war} = { grow => day, next => day of the next host, won }.
sub war_state ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my $k = $h->{hold};
    $k->{dw} ||= {}; $k->{army} ||= {}; $h->{army} ||= {};
    $k->{war} ||= { grow => $S->{day} + 7, next => $S->{day} + 3, won => 0 };
    if (!$k->{dw}{kin} && (my $n = unit($h, 'kin')->{grow})) { $k->{dw}{kin} = { l => 1, stock => $n } }
    return $k->{war};
}
sub war_daily ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my $k = $h->{hold};
    my $w = $g->war_state;
    if ($S->{day} >= $w->{grow}) {
        $w->{grow} = $S->{day} + 7;
        for (keys %{ $k->{dw} }) { my $u = unit($h, $_); $k->{dw}{$_}{stock} = min(3 * $u->{grow}, $k->{dw}{$_}{stock} + $u->{grow}) }
        $g->log("A new week: fresh recruits are waiting at $k->{name}.", 'orange') if keys %{ $k->{dw} };
    }
    for my $s (grep { $_->{t} eq 'X' && !$_->{done} && $S->{day} >= $_->{till} } @{ $S->{w}{sites} }) {    # nobody went to meet them
        $g->log("$s->{host}{n} have broken camp, and are marching on $k->{name}!", 'red');
        $k->{next} = $S->{day}; $k->{foe} = $s->{host};
        $g->_host_gone($s);
    }
    my @x = grep { $_->{t} eq 'X' && !$_->{done} } @{ $S->{w}{sites} };
    if ($S->{day} >= $w->{next} && @x < 2) { $w->{next} = $S->{day} + 5 + int rand 4; $g->_new_host }
}
sub host_size ($g) { my $w = $g->war_state; min(8000, 500 * 1.22**$w->{won}) }
sub _new_host ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my ($w, $k) = ($S->{w}, $h->{hold});
    for (1 .. 400) {
        my ($x, $y) = ($k->{x} - 26 + int rand 53, $k->{y} - 15 + int rand 31);
        next if $x < 2 || $y < 2 || $x > $W - 3 || $y > $H - 3 || tile($w, $x, $y) =~ /[~=]/ || site_at($w, $x, $y) || max(abs($x - $k->{x}), abs($y - $k->{y})) < 5;
        next if $x == $S->{x} && $y == $S->{y};
        my $host = make_host(biome_at($w, $x, $y), $g->host_size * (.8 + rand .6));
        my $s = add_site($w, t => 'X', x => $x, y => $y, n => $host->{n}, lv => $h->{lvl}, known => 1, host => $host, till => $S->{day} + 18);
        reveal_around($w, $x, $y, 2);
        $g->log("Smoke on the horizon: $host->{n} are gathering, strength " . host_strength($host) . '. (X on the map)', 'red');
        return $s;
    }
    return undef;
}
sub _host_gone ($g, $s) { my $w = $g->{S}{w}; delete $w->{at}{"$s->{x},$s->{y}"}; delete $s->{host}; $s->{done} = 1; $s->{known} = 0 }
sub host_lines ($host) { map { ["$_->{n} " . ($_->{n} == 1 ? $_->{one} : $_->{many}), $_->{col}] } Wyrdhearth::War::host_units($host) }
sub _odds ($g, %o) {    # what your captains think
    my ($p, $loss) = Wyrdhearth::War::forecast(9, h => $g->h, %o);
    my ($t, $c) = $p > .95 ? ('We will win this', 'lime') : $p > .7 ? ('We should win this', 'yellow') : $p > .35 ? ('It could go either way', 'orange') : $p > .05 ? ('We would probably lose', 'red') : ('This would be the end of us', 'red');
    return [$p > .35 ? sprintf('%s, and lose about %d in 100.', $t, 100 * $loss) : "$t.", $c];
}
sub host_camp ($g, $s) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $host = $s->{host};
    my $a = $h->{army} || {};
    my $can = army_size($a) || ($h->{ret} && $h->{ret}{n} > 0);
    my ($i) = $ui->menu(title => "$host->{n}   strength " . host_strength($host), text => 'Tents to the edge of sight, and cooking fires, and somebody practising the horn. You watch from the ridge.' . (army_size($a) ? '' : " No army marches with you: raise one at $h->{hold}{name}."), items => [
        { t => 'Give battle', off => !$can, c => 'red', d => sub { [host_lines($host), '', 'Your army: strength ' . army_strength($h, $a), $can ? $g->_odds(army => $a, host => $host) : ['You cannot fight this alone.', 'red']] } },
        { t => 'Slip away', d => [host_lines($host), '', "They will march on $h->{hold}{name} on day $s->{till}."] }]);
    return if !defined $i || $i;
    my ($end, $r) = $g->battle($a, $host);
    if ($end eq 'won') { $g->_field_spoils($host, host_strength($host)); $g->win_ground($s->{x}, $s->{y}, 3); $g->_host_gone($s) }
    else { $_->[1] = $r->{left}{ $_->[0] } || 0 for @{ $host->{units} } }    # what is left of them stays
    $g->store;
}
# A battle on the field. Takes losses from the armies given (the first pays first), and returns how it
# ended and War's report. The hero's own life is not at stake, but pride and purse are.
sub battle ($g, $army, $host, %o) {    # o: home => a second army, walls, fwalls
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my @from = ($army, $o{home} || ());
    my %all; for my $a1 (@from) { $all{$_} += $a1->{$_} for keys %$a1 }
    $g->{fighting} = 1;
    if ($h->{hard}) { $S->{infight} = 'field'; $g->store }
    my $w = Wyrdhearth::War->new(h => $h, army => \%all, host => $host, walls => $o{walls} || 0, fwalls => $o{fwalls} || 0);
    $w->{morale} = Wyrdhearth::Field::speech($g, $w) + clamp(int(mod($w->{d}{pre}) / 2), -1, 3);
    my $end = Wyrdhearth::Field::run($g, $w);
    $g->{fighting} = 0;
    delete $S->{infight};
    my $r = $w->finish;
    my @l;
    for my $u (@UNITS, 'ret') {
        my $n = $r->{lost}{$u} || 0;
        my $back = $r->{saved}{$u} || 0;
        next unless $n || $back;
        if ($u eq 'ret') { my (undef, $one, $many) = calling($h); $n += $back; $h->{ret}{n} -= $n; $h->{ret}{hurt} += $n; push @l, [plural($n, $one, $many) . ' wounded', 'orange']; next }
        my $x = unit($h, $u);
        push @l, [($n ? plural($n, $x->{one}, $x->{many}) . ' fell' : ucfirst "all your $x->{many} live") . ($back ? ", $back saved by the first-aid tent" : ''), $n ? 'red' : 'lime'];
        for my $a1 (@from) { my $t = min($n, $a1->{$u} || 0); $a1->{$u} -= $t if $t; $n -= $t; delete $a1->{$u} if defined $a1->{$u} && $a1->{$u} < 1 }
    }
    $h->{ret}{xp} += 2 if $h->{ret} && $end eq 'won';
    push @l, ['Nobody fell.', 'lime'] unless @l;
    if ($end eq 'lost') {
        my $gold = int($h->{gold} * .1);
        $h->{gold} -= $gold;
        $h->{hp} = max(1, int(derive($h)->{hp} * .25));
        $S->{calm} = 6;
        push @l, '', "You get away with an arrow in your saddle, a quarter of your health, and $gold gold less.";
        $g->log("You lose the field to $host->{n}.", 'red');
    }
    elsif ($end eq 'fled') { $S->{calm} = 6; $g->log("You quit the field before $host->{n}.", 'orange') }
    $g->{said} = \@l;
    $ui->say({ won => 'After the battle', lost => 'The day is lost', fled => 'You draw off' }->{$end}, [($end eq 'won' ? pick('The crows wait until you have finished. They are polite, here.', 'Somebody starts a song, and loses the tune, and is helped to find it.', 'It is over. You notice that you are still shouting, and stop.') : ()), '', "$r->{slain} of theirs fell.", @l]);
    return ($end, $r);
}
sub _field_spoils ($g, $host, $s) {
    my ($h, $S) = ($g->h, $g->{S});
    my $k = $h->{hold};
    my $n = $k->{war}{won}++;
    my $gold = int($s * (1.1 + rand .4) * (1 + derive($h)->{gold} / 200));
    $h->{gold} += $gold;
    my @l = (["$gold gold from their baggage train", 'yellow']);
    if ($h->{cls} eq 'necromancer') {    # nothing is wasted
        my $u = unit($h, 't1');
        my $x = 2 + int($s / unit_strength($u) * .06);
        $k->{army}{t1} += $x; push @l, ["$x of the fallen walk to $k->{name} by themselves, and ask to join your $u->{many}", 'orange'];
    }
    $g->ui->say("$host->{n} are broken", \@l);
    $g->log("You break $host->{n}: +$gold gold.", 'lime');
    $g->loot($n % 4 == 3 ? random_unique($h, $h->{lvl} + 1) : make_item($h->{lvl} + 1, max(3, roll_rarity($h->{lvl}, 40)), hero => $h));
    $g->xp(int(xp_need($h->{lvl}) * .4));
}
sub unit_card ($h, $key, @more) {
    my $u = unit($h, $key);
    my $s = $SPRITE{ $u->{art} };
    return ([$s->[0], $u->{col}], [$s->[1], $u->{col}], [ucfirst $u->{many}, 'yellow'], sprintf('%d health, %.0f damage, speed %d', $u->{hp}, $u->{dmg}, $u->{spd}), (map { [$_, 'ice'] } trait_lines($u)), @more);
}
sub barracks ($g) {    # dwellings, recruits and engines
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $k = $h->{hold};
    my $w = $g->war_state;
    my $cur = 0;
    while (1) {
        my @rows;
        for my $u (@UNITS) {
            my $x = unit($h, $u);
            my $dw = $k->{dw}{$u};
            next if $u eq 'kin' && !$dw;
            my $own = ($k->{army}{$u} || 0) + ($h->{army}{$u} || 0);
            my $low = $h->{lvl} < $x->{lv};
            push @rows, $dw ? { t => sprintf('%-17s %4d  +%-3d at %d', ucfirst $x->{many}, $own, $dw->{stock}, $x->{price}), c => $dw->{stock} ? 'lime' : 'white', d => [unit_card($h, $u, "You have $own. $dw->{stock} wait to be hired, at $x->{price} gold each. $x->{home} sends $x->{grow} more a week.", $dw->{l} > 1 ? 'Improved.' : ["U improves it for " . dwelling_cost($h, $u) . " gold: $x->{up}, a third stronger.", 'yellow'])] }
                : { t => sprintf('%-18s %s', ucfirst $x->{many}, $low ? "level $x->{lv}" : 'build ' . dwelling_cost($h, $u)), c => 'grey', off => $low, d => [unit_card($h, $u, "Build $x->{home}: $x->{grow} recruits a week, $x->{price} gold each.", $low ? ["You must be level $x->{lv}.", 'orange'] : ())] };
        }
        my $n = @rows;
        for my $e (qw(tent bolt)) {
            my $l = $k->{$e} || 0;
            my $c = $ENGINE{$e}[2][$l];
            push @rows, { t => sprintf('%-18s %s', $ENGINE{$e}[0], $l >= 3 ? 'finest' : $l ? "improve $c" : "buy $c"), c => $l ? 'ice' : 'grey', off => $l >= 3, d => [[$ENGINE{$e}[0] . ($l ? ", level $l" : ''), 'yellow'], ($l ? engine_text($e, $l) : ()), ($l < 3 ? [($l ? 'Next: ' : '') . engine_text($e, $l + 1), 'ice'] : ()), 'It goes wherever your army goes.'] };
        }
        $ui->clear;
        my ($i, $key) = $ui->menu(title => "Raise an army   Gold $h->{gold}   Strength " . (army_strength($h, $k->{army}) + army_strength($h, $h->{army})), nonum => 1, keys => 'UA', cur => $cur, items => \@rows, help => 'Enter build/hire, U improve, A hire all. New week: day ' . $w->{grow});
        return unless defined $i;
        $cur = $i;
        if ($key eq 'A') {    # the strongest first
            my $got = 0;
            for my $u (reverse @UNITS) { my $dw = $k->{dw}{$u} or next; my $p = unit($h, $u)->{price}; my $c = min($dw->{stock}, int($h->{gold} / $p)); $h->{gold} -= $c * $p; $dw->{stock} -= $c; $k->{army}{$u} += $c if $c; $got += $c }
            $ui->say('The muster roll', $got ? "$got sign their names, or something like them." : 'Nobody to hire, or nothing to pay them with.');
            next;
        }
        if ($i >= $n) { my $e = (qw(tent bolt))[$i - $n]; my $l = $k->{$e} || 0; $k->{$e}++ if $l < 3 && $key eq 'ENTER' && $g->_pay($ENGINE{$e}[2][$l]); next }
        my $u = (grep { $_ ne 'kin' || $k->{dw}{kin} } @UNITS)[$i];
        my $x = unit($h, $u);
        my $dw = $k->{dw}{$u};
        if ($key eq 'U') {
            if (!$dw || $dw->{l} > 1) { $ui->say($x->{home}, $dw ? 'There is no better one.' : 'Build it first.'); next }
            my $c = dwelling_cost($h, $u);
            $dw->{l} = 2 if $ui->confirm($x->{home}, "Improve it for $c gold? All your $x->{many} become $x->{up}.") && $g->_pay($c);
        }
        elsif (!$dw) { if ($g->_pay(dwelling_cost($h, $u))) { $k->{dw}{$u} = { l => 1, stock => $x->{grow} }; $g->log("You build $x->{home} at $k->{name}.", 'yellow'); $g->tame_land } }
        elsif (!$dw->{stock}) { $ui->say($x->{home}, "Nobody is waiting. More will come on day $w->{grow}.") }
        else {
            my $max = min($dw->{stock}, int($h->{gold} / $x->{price}));
            if (!$max) { $ui->say('Purse', "They ask $x->{price} gold each."); next }
            my $v = $ui->prompt(ucfirst $x->{many}, "How many, of $max? $x->{price} gold each. Enter alone hires them all.", '', 4);
            next unless defined $v;
            $v = length $v ? $v =~ /^\d+$/ ? min($v, $max) : 0 : $max;
            $h->{gold} -= $v * $x->{price}; $dw->{stock} -= $v; $k->{army}{$u} += $v if $v;
        }
    }
}
sub march ($g) {    # who comes along and who stays to guard the walls
    my ($h, $ui) = ($g->h, $g->ui);
    my $k = $h->{hold};
    $g->war_state;
    my $cur = 0;
    while (1) {
        my @u = grep { ($k->{army}{$_} || 0) + ($h->{army}{$_} || 0) } @UNITS;
        return $ui->say('Your army', 'You have no army. Raise one first.') unless @u;
        $ui->clear;
        my ($i, $key) = $ui->menu(title => 'With you: strength ' . army_strength($h, $h->{army}) . '   At home: ' . army_strength($h, $k->{army}), keys => 'AL', nonum => 1, cur => $cur, help => 'Enter sets how many march. A all march, L all stay. Esc',
            items => [map { my $x = unit($h, $_); { t => sprintf('%-17s %4d go %4d stay', ucfirst $x->{many}, $h->{army}{$_} || 0, $k->{army}{$_} || 0), c => $h->{army}{$_} ? 'lime' : 'white', d => [unit_card($h, $_)] } } @u]);
        return unless defined $i;
        $cur = $i;
        for my $u ($key eq 'ENTER' ? $u[$i] : @u) {
            my $all = ($k->{army}{$u} || 0) + ($h->{army}{$u} || 0);
            my $n = $key eq 'A' ? $all : 0;
            if ($key eq 'ENTER') { my $v = $ui->prompt(ucfirst unit($h, $u)->{many}, "How many of $all march with you? Enter alone: all of them.", '', 5); next unless defined $v; $n = length $v ? $v =~ /^\d+$/ ? min($v, $all) : 0 : $all }
            for ([$h->{army}, $n], [$k->{army}, $all - $n]) { if ($_->[1]) { $_->[0]{$u} = $_->[1] } else { delete $_->[0]{$u} } }
        }
    }
}
# Raiders while you are at home and have an army there: a battle under your own walls.
sub raid_battle ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $k = $h->{hold};
    my $host = delete $k->{foe} || make_host(biome_at($S->{w}, $k->{x}, $k->{y}), $g->host_size * .8);
    my $wl = $k->{rooms}{walls} || 0;
    $ui->say('Raid!', ["Torches on the hill, in good order, and drums behind them. $host->{n} have come for $k->{name}.", '', host_lines($host), '', $wl ? 'They must break your walls to reach you, and the walls spare your side ' . 6 * $wl . '% of the harm.' : 'You have no walls to stand behind.', $g->_odds(army => { map { $_ => ($h->{army}{$_} || 0) + ($k->{army}{$_} || 0) } @UNITS }, host => $host, walls => $wl)]);
    my ($end) = $g->battle($k->{army}, $host, home => $h->{army}, walls => $wl);
    if ($end eq 'won') { $g->_field_spoils($host, int(host_strength($host) * .8)) }
    else { my $n = int($k->{coffer} / 2); $k->{coffer} -= $n; $ui->say('Ashes', "They take $n gold from the coffer, drink the cellar dry, and go.") }
}
1;
