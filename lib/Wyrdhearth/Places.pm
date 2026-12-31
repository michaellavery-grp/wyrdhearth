package Wyrdhearth::Game;    # the rest of the Game class: places you can walk into
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use List::Util qw(max min first shuffle);
use Wyrdhearth::Data;
use Wyrdhearth::Realm;
use Wyrdhearth::Rules;
use Wyrdhearth::Battle;
use Wyrdhearth::World;

our %ELCOL;    # set in Game.pm

sub visit ($g, $s) {
    my $t = $s->{t};
    return $g->log('Nothing is left here.', 'grey') if $s->{done} && $t ne 'H';
    return $g->land($s) if $t eq 'C';
    return $g->host_camp($s) if $t eq 'X';
    return $g->keep_visit($s) if $t eq 'L';
    if ($t eq 'T') { $g->town($s) } elsif ($t eq 'H') { $g->hold_menu } elsif ($t eq '+') { $g->shrine($s) } elsif ($t eq '?') { $g->curiosity($s) }
    elsif ($t eq 'D') {
        $g->enter_dungeon($s) if $g->ui->confirm($s->{n}, "A dungeon of level $s->{lv}, " . plural($s->{floors}, 'floor') . ' deep' . (($s->{deep} || 1) > 1 ? "; you had reached floor $s->{deep}" : '') . '. ' . $g->_warn($s->{lv}) . ' Go in?');
    } elsif ($t eq 'W') {
        my $w = $WARDEN{ $s->{warden} };
        $g->enter_dungeon($s) if $g->ui->confirm($s->{n}, "$w->{d}\n\nThe lair of $w->{n}, a Warden of level $s->{lv}. " . $g->_warn($s->{lv}) . ' Go in?');
    } elsif ($t eq 'K') {
        my $e = keys %{ $g->h->{embers} };
        return $g->ui->say($s->{n}, "The door is as tall as a hill and has no handle. Six hollows are carved in it, each the size of a coal. You could fill $e of them.") if $e < 6;
        $g->enter_dungeon($s) if $g->ui->confirm($s->{n}, "$WARDEN{king}{d}\n\nThe six Embers rise from your pack and settle into the door. It opens inward, onto dark. Go in?");
    }
}
sub _warn ($g, $lv) { my $d = $lv - $g->h->{lvl}; $d >= 4 ? 'Every instinct says no.' : $d >= 2 ? 'This will be hard.' : $d >= -2 ? 'You feel ready.' : 'It should fear you.' }

# ================================================================ towns
sub town ($g, $s) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $id = $S->{w}{at}{"$s->{x},$s->{y}"};
    if ($S->{home} != $id) { $S->{home} = $id; $g->log("$s->{n} will take you in if you fall.", 'grey') }
    $s->{mood} ||= pick('Smoke, geese, gossip. The gate guard waves you in with a turnip.', 'Lamps in every window, and every one of them guttering.', 'A market town with more dogs than people, and more opinions than dogs.',
        'The well is dressed with ribbons. Nobody will say why.', 'Every door has a horseshoe. Every horseshoe has been turned twice.', 'Tall houses lean together as if to hear better.');
    $g->_letters($id);
    $g->store;
    my $cur = 0;
    while (1) {
        my $d = derive($h);
        my $inn = 3 + 2 * $h->{lvl};
        my $hire = 18 + 6 * $h->{lvl};
        my $c = $CLASS{ $h->{cls} };
        my (undef, $one, $many) = calling($h);
        my $room = $h->{ret} ? calling_cap($h) - band_size($h) - Wyrdhearth::Rules::garrison($h) : 0;
        my @m = (["Rest at the inn ($inn gold)", 'inn', 'A bed, a bath and a hot supper. Restores health and focus, and heals companion and followers.'], ['Market: buy', 'buy', 'Weapons, armour, draughts and tools. New stock every few days.'], ['Market: sell', 'sell', 'Turn spare gear into gold.'],
            ['Smith: temper gear', 'temper', 'Each step adds 6% to damage or armour. A town smith can manage +3.'], ['Notice board', 'board', 'Paid work.'], ['Temple: blessing (' . (12 * $h->{lvl}) . ' gold)', 'bless', '+8% power and +3% dodge for five days.'],
            ['Tavern: buy a rumour (' . (8 + 4 * $h->{lvl}) . ' gold)', 'rumour', 'Learn of a place you have not seen.']);
        push @m, ["Hire " . ($one =~ /^[aeiou]/ ? 'an' : 'a') . " $one ($hire gold)", 'hire', "Room for $room more $many."] if $h->{ret} && $c->{join} eq 'hire';
        push @m, ["Guild: $GUILD{ $h->{cls} }[0]" . (guild_due($h) || ($g->found_on && !$h->{found}{charter}) ? ' *' : ''), 'guild', 'Your own craft. Ranks, trials, and the great undertakings that nobody pins to a notice board.'];
        push @m, ['Kennels: buy an animal', 'pets', 'A dog, a cat or a hawk, looking for someone to look after.'] if buys_pets($h) && !$h->{pet};
        push @m, ['Look over your gear', 'gear', 'Open your pack.'], ['Leave', 'leave', 'Back to the road.'];
        $ui->clear;
        my ($i) = $ui->menu(title => "$s->{n}", text => "$s->{mood}\nGold $h->{gold}   Health $h->{hp}/$d->{hp}   Focus $h->{fp}/$d->{fp}   " . ($g->night ? 'Night' : 'Day') . " $S->{day}", cur => $cur, items => [map { { t => $_->[0], d => [$_->[2]] } } @m]);
        last unless defined $i;
        $cur = $i;
        my $a = $m[$i][1];
        last if $a eq 'leave';
        if ($a eq 'inn') {
            next unless $g->_pay($inn, $h->{lvl} < 3 ? 'The innkeeper looks at your purse, then at you, and points to the hayloft.' : undef);
            my $wait = $S->{hour} < 7 ? 7 - $S->{hour} : 31 - $S->{hour};
            $g->pass($wait, 0);
            party_rest($h); $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)};
            $g->log("You sleep in $s->{n} and wake whole.", 'lime');
            $ui->say('Morning', pick('You wake to bread and bells.', 'You dreamed of a fire with a door in it. The bed was good.', 'Someone has polished your boots. Nobody admits it.', 'Rain on the shutters, and no reason to move. You move.') . ' You are fully restored.');
            $g->store;
        }
        elsif ($a eq 'buy') { my $sh = $S->{shop}{$id}; $sh = $S->{shop}{$id} = { day => $S->{day}, items => shop_stock($h, clamp(max($s->{lv}, $h->{lvl}), 1, 20)) } if !$sh || $S->{day} - $sh->{day} >= 4; $g->market($s, $sh->{items}, 1) }
        elsif ($a eq 'sell') { $g->sell } elsif ($a eq 'temper') { $g->temper(3) } elsif ($a eq 'board') { $g->board($s, $id) } elsif ($a eq 'gear') { $g->inventory }
        elsif ($a eq 'bless') { if ($g->_pay(12 * $h->{lvl})) { $h->{bless} = 5; $ui->say('Temple', 'The priest lights a taper from a taper from a taper. The flame bends toward you. You are blessed for five days.') } }
        elsif ($a eq 'guild') { $g->guild }
        elsif ($a eq 'pets') { $g->animals($PET_FROM{shop}, 1) }
        elsif ($a eq 'rumour') {
            next if $h->{gold} < 8 + 4 * $h->{lvl} && !$g->_pay(8 + 4 * $h->{lvl});
            my $n = $g->reveal_site;
            if ($n) { $g->_pay(8 + 4 * $h->{lvl}); $ui->say('Tavern', pick('"You did not hear it from me,"', '"My cousin went there. Most of him came back,"', '"I will tell you, if you stop humming,"') . " says a drinker. \"$n->{n}: " . site_word($n) . ', level ' . danger_at($S->{w}, $n->{x}, $n->{y}) . ' country." It is now on your map.') }
            else { $ui->say('Tavern', 'You have heard all of these before.') }
        }
        elsif ($a eq 'hire') { if ($room < 1) { $ui->say('Hiring', 'You cannot lead any more for now. Levels, Presence and a hold of your own all help.') } elsif ($g->_pay($hire)) { join_retinue($h); $g->log("A $one joins you.", 'orange') } }
    }
}
sub _pay ($g, $n, $free = undef) {
    my $h = $g->h;
    if ($h->{gold} < $n) { if ($free) { $g->ui->say('Charity', $free); return 1 } $g->ui->say('Purse', "That costs $n gold. You have $h->{gold}."); return 0 }
    $h->{gold} -= $n;
    return 1;
}
sub market ($g, $s, $stock, $f) {
    my ($h, $ui) = ($g->h, $g->ui);
    $f *= 1 - clamp(mod(derive($h)->{pre}) * .02, -.04, .12);
    my $cur = 0;
    while (1) {
        my @con = grep { $CONSUM{$_}[4] <= max($s->{lv}, $h->{lvl}) } sort { $CONSUM{$a}[3] <=> $CONSUM{$b}[3] } keys %CONSUM;
        my $cp = sub ($k) { int($CONSUM{$k}[3] * $f + .5) };
        my $ip = sub ($it) { int(item_value($it) * 1.25 * $f) };
        my @rows = ((map { { t => sprintf('%-32s %5d', "$CONSUM{$_}[0] (have " . ($h->{con}{$_} || 0) . ')', $cp->($_)), c => $cp->($_) > $h->{gold} ? 'grey' : 'white', d => [[$CONSUM{$_}[0], 'yellow'], $CONSUM{$_}[5]] } } @con),
            (map { my $it = $_; { t => sprintf('%s %-30s %5d', item_mark($h, $it), substr(item_name($it), 0, 30), $ip->($it)), c => $ip->($it) > $h->{gold} ? 'grey' : $RARITY[ $it->{r} ][1], d => sub { [$g->item_page($it)] } } } @$stock));
        $ui->clear;
        my ($i) = $ui->menu(title => "$s->{n}: buying   Gold $h->{gold}", nonum => 1, cur => $cur, items => \@rows, help => 'Enter buys. ^ better, = about even, x unusable. Esc leaves');
        return unless defined $i;
        $cur = $i;
        if ($i < @con) { add_con($h, $con[$i]) if $g->_pay($cp->($con[$i])) }
        else { my $it = $stock->[$i - @con]; if (@{ $h->{pack} } >= 40) { $ui->say('Pack', 'Your pack is full.') } elsif ($g->_pay($ip->($it))) { splice @$stock, $i - @con, 1; $g->loot($it) } }
    }
}
sub sell ($g) {
    my ($h, $ui) = ($g->h, $g->ui);
    my $cur = 0;
    while (1) {
        my $p = $h->{pack};
        return $ui->say('Selling', 'You have nothing to sell.') unless @$p;
        $ui->clear;
        my ($i, $k) = $ui->menu(title => "Selling   Gold $h->{gold}", nonum => 1, cur => $cur, keys => 'A', help => 'Enter sells, A sells all that is no better than worn. Esc', items => [map { my $it = $_;
            { t => sprintf('%s %-30s %5d', item_mark($h, $it), substr(item_name($it), 0, 30), sell_price($h, $it)), c => $RARITY[ $it->{r} ][1], d => sub { [$g->item_page($it)] } } } @$p]);
        return unless defined $i;
        if ($k eq 'A') {
            my @s = grep { !is_upgrade($h, $_) } @$p;
            my $t = 0; $t += sell_price($h, $_) for @s;
            next unless @s && $ui->confirm('Sell', 'Sell ' . plural(scalar @s, 'item') . " for $t gold?");
            my %s = map { $_ => 1 } @s;
            @$p = grep { !$s{$_} } @$p;
            $h->{gold} += $t;
        } else { $h->{gold} += sell_price($h, $p->[$i]); splice @$p, $i, 1; $cur = min($i, $#$p) }
    }
}
sub temper ($g, $max) {
    my ($h, $ui) = ($g->h, $g->ui);
    my $cur = 0;
    while (1) {
        my @s = grep { $h->{gear}{$_} && ($h->{gear}{$_}{dmg} || $h->{gear}{$_}{arm}) } @SLOTS;
        return $ui->say('Smith', 'You are wearing nothing a smith could improve.') unless @s;
        $ui->clear;
        my ($i) = $ui->menu(title => "Tempering, to +$max   Gold $h->{gold}", cur => $cur, items => [map { my $it = $h->{gear}{$_}; my $full = $it->{plus} >= $max;
            { t => sprintf('%-32s %6s', substr(item_name($it), 0, 32), $full ? 'done' : temper_cost($h, $it)), off => $full, d => [[item_name($it), $RARITY[ $it->{r} ][1]], item_lines($it)] } } @s]);
        return unless defined $i;
        $cur = $i;
        my $it = $h->{gear}{ $s[$i] };
        $it->{plus}++ if $g->_pay(temper_cost($h, $it));
    }
}

# ================================================================ companions
sub buys_pets ($h) { $h->{cls} !~ /^(?:ranger|mage)$/ }
sub _pet_card ($h, $p, $new = 0) {
    my $k = $PET{ $p->{k} };
    return ((map { [$_, 'tan'] } @{ $PET_ART{ $k->{art} } }), '', [ucfirst(pet_title($p)), 'yellow'], $k->{d}, ($h->{cls} eq 'mage' ? 'As a familiar: +' . (3 + $h->{lvl}) . ' focus.' : ()),
        'Health ' . ($new ? '' : "$p->{hp} of ") . pet_max($h, $p) . sprintf(', damage about %.0f', pet_dmg($h, $p)));
}
sub _adopt ($g, $p) {
    my $h = $g->h;
    my $n = $g->ui->prompt('A name', 'What will you call the ' . pet_title($p) . '?', $p->{n}, 12);
    $p->{n} = $n if defined $n && length $n;
    $h->{pet} = $p;
    $g->log("$p->{n} the $PET{$p->{k}}{n} joins you. (e: companion)", 'orange');
    $g->store;
}
sub offer_pet ($g, $k) {    # something wild has come; returns true if it stays
    my $h = $g->h;
    my $p = new_pet($h, $k);
    my ($i) = $g->ui->menu(title => $h->{cls} eq 'mage' ? 'Something answers' : 'Eyes in the undergrowth', items => [{ t => $h->{cls} eq 'mage' ? 'Accept the bond' : 'Hold out your hand', d => [_pet_card($h, $p, 1)] }, { t => 'Let it go', d => ['You can always try again.'] }]);
    if (!defined $i || $i) { $g->log("The $PET{$k}{n} looks at you a moment longer, and goes.", 'grey'); return 0 }
    $g->_adopt($p);
    return 1;
}
sub animals ($g, $kinds, $f) {    # buying one; returns true if you did
    my ($h, $ui) = ($g->h, $g->ui);
    if ($h->{pet}) { $ui->say('Animals', "$h->{pet}{n} looks at the cage, then at you. Perhaps not."); return 0 }
    my @p = map { new_pet($h, $_) } @$kinds;
    my $cost = sub ($p) { int(pet_price($h, $p->{k}) * $f) };
    my ($i) = $ui->menu(title => "Animals   Gold $h->{gold}", items => [map { { t => sprintf('%-24s %4d', ucfirst pet_title($_), $cost->($_)), c => $cost->($_) > $h->{gold} ? 'grey' : 'white', d => [_pet_card($h, $_, 1)] } } @p]);
    return 0 unless defined $i && $g->_pay($cost->($p[$i]));
    $g->_adopt($p[$i]);
    return 1;
}
sub companion ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $p = $h->{pet};
    if (!$p) {
        return $ui->say('Companion', 'You travel alone. Towns sell dogs, cats and hawks, and so do some wandering traders.') if buys_pets($h);
        my $mage = $h->{cls} eq 'mage';
        my $skill = $mage ? 'Find Familiar' : 'Tame Animal';
        return $ui->say('Companion', "You travel alone. At level $PET_LEVEL you will learn $skill.") if $h->{lvl} < $PET_LEVEL;
        return $g->log("$skill needs open sky.", 'grey') if $S->{dun};
        my $fp = int(derive($h)->{fp} / 2);
        return unless $ui->confirm($skill, $mage ? "Draw the circle and light the candle? It takes 6 hours and $fp focus. Something will come, but you do not choose what." : "Find a quiet place and wait? It takes 4 hours and $fp focus. You do not choose what comes, and it may not like you.");
        return $g->log("You need $fp focus.", 'red') if $h->{fp} < $fp;
        $h->{fp} -= $fp;
        $g->pass($mage ? 6 : 4, 0);
        my $k = roll_pet($h->{cls});
        if (!$mage && !(check($h, 'spi', -3))[0]) {
            my $wild = $PET{$k}{hp} >= 1;
            $h->{hp} = max(1, $h->{hp} - int(derive($h)->{hp} * .1)) if $wild;
            return $g->log("A $PET{$k}{n} comes close, sniffs, " . ($wild ? 'bites you, and leaves.' : 'thinks better of it, and is gone.') . ' Try again.', $wild ? 'red' : 'grey');
        }
        return $g->offer_pet($k);
    }
    my $b = pet_bond($p);
    my @card = (_pet_card($h, $p), "It is $b->[0] ($p->{bond} fights together).", $g->skill_line('pet'), $p->{down} ? ['Badly hurt. A night of rest heals it, and so does a bandage kit or a draught (p)' . ($CLASS{ $h->{cls} }{healer} ? ', or your own healing (c)' : '') . '.', 'red'] : ());
    my ($i) = $ui->menu(title => $p->{n}, items => [map { { t => $_, d => \@card } } ($p->{stay} ? 'Fight beside me' : 'Stay out of fights'), 'Skills' . (skill_free($h, 'pet') > 0 ? ' (' . plural(skill_free($h, 'pet'), 'point') . ' to spend)' : ''), 'Rename', 'Part ways']);
    return unless defined $i;
    if ($i == 0) { $p->{stay} = $p->{stay} ? 0 : 1; $g->log($p->{stay} ? "$p->{n} will keep back, and keeps its talents to itself." : "$p->{n} is at your side.", 'tan') }
    elsif ($i == 1) { $g->skills('pet') }
    elsif ($i == 2) { my $n = $ui->prompt('A name', 'What will you call it?', $p->{n}, 12); $p->{n} = $n if defined $n && length $n }
    elsif ($ui->confirm('Part ways', "Let $p->{n} go? It will not come back.")) { $h->{pet} = undef; $g->log("$p->{n} looks back once.", 'grey') }
}
sub _fetch ($g) {    # some companions bring you things after a fight
    my $h = $g->h;
    my $p = $h->{pet};
    my $k = $PET{ $p->{k} };
    return unless $k->{fetch} && chance($k->{fetch});
    if ($k->{rat} && chance(65)) { my $n = 1 + $h->{lvl}; $h->{gold} += $n; return $g->log("$p->{n} lays a dead rat on your boot and waits to be thanked. The bounty is $n gold.", 'tan') }
    my $c = weighted({ heal1 => 4, focus => 3, salve => 2, bomb => 1 });
    add_con($h, $c);
    $g->log("$p->{n} brings you something: $CONSUM{$c}[0].", 'lime');
}

# ---------------------------------------------------------------- tasks
sub board ($g, $s, $id) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    for my $q (grep { $g->task_done($_) } @{ $S->{quests} }) { $g->_reward($q) }
    @{ $S->{quests} } = grep { !$_->{paid} } @{ $S->{quests} };
    my $b = $S->{board}{$id};
    $b = $S->{board}{$id} = { day => $S->{day}, offers => [$g->_offers($s, $id)] } if !$b || $S->{day} - $b->{day} >= 4;
    while (1) {
        my $o = $b->{offers};
        return $ui->say('Notice board', 'Nothing new. Someone has lost a cat. Come back in a few days.') unless @$o;
        $ui->clear;
        my ($i) = $ui->menu(title => 'Notice board', text => 'You carry ' . scalar(@{ $S->{quests} }) . ' of 5 tasks. Any notice board or guild hall pays for finished work. Greater undertakings are given out at your guild.', items => [map { { t => $_->{t}, d => [[$_->{t}, 'yellow'], $_->{d}, '', "Reward: $_->{gold} gold" . ($_->{item} ? ' and a ' . lc($RARITY[ $_->{item} ][0]) . ' item' : ''), "About level $_->{lv}"] } } @$o]);
        return unless defined $i;
        if (@{ $S->{quests} } >= 5) { $ui->say('Notice board', 'You have enough to do already.'); next }
        my $q = splice @$o, $i, 1;
        push @{ $S->{quests} }, $q;
        if (defined $q->{site}) { my $t = $S->{w}{sites}[ $q->{site} ]; reveal_around($S->{w}, $t->{x}, $t->{y}, 2); $t->{known} = 1 }
        $g->log("Task taken: $q->{t}", 'tan');
    }
}
sub _offers ($g, $s, $id) {
    my ($h, $S) = ($g->h, $g->{S});
    my $w = $S->{w};
    my %has = map { ($_->{site} // -1) => 1 } @{ $S->{quests} };
    my @o;
    my %seen;
    for (1 .. 60) {    # what roams near this town
        last if keys %seen >= 2;
        my ($x, $y) = (clamp($s->{x} + int(rand 25) - 12, 0, $W - 1), clamp($s->{y} + int(rand 17) - 8, 0, $H - 1));
        my $b = biome_at($w, $x, $y);
        next if $b =~ /sea|road/ || $seen{$b}++;
        my $n = 3 + int rand 4;
        my $lv = max(danger_at($w, $x, $y), int($h->{lvl} * .65));
        push @o, { k => 'slay', biome => $b, need => $n, got => 0, lv => $lv, gold => int((9 + 4 * $lv) * $n * .7), xp => .28, t => "Cull $n foes: $BIOME{$b}{n}", d => pick('Travellers are going in and not coming out.', 'The shepherds have begun counting each other.', 'Whatever is out there has learned to use door handles.') . " Defeat $n creatures in $BIOME{$b}{n}." };
    }
    my @t = sort { danger_at($w, @{ $w->{sites}[$a] }{qw(x y)}) <=> danger_at($w, @{ $w->{sites}[$b] }{qw(x y)}) } grep { $w->{sites}[$_]{t} eq 'T' && $_ != $id && !$has{$_} } 0 .. $#{ $w->{sites} };
    if (@t) { my $i = (first { !$w->{sites}[$_]{known} } @t) // pick(@t); my $t = $w->{sites}[$i]; my $lv = danger_at($w, $t->{x}, $t->{y}); push @o, { k => 'letter', site => $i, lv => $lv, gold => 25 + 12 * $lv, xp => .3, t => "Letter to $t->{n}", d => pick('It is sealed with black wax and warm to the touch.', 'A love letter, by the smell of it.', 'A bill, long overdue.') . " Carry it to $t->{n}. The road goes there." } }
    return @o;
}
sub task_done ($g, $q) { $q->{k} eq 'slay' ? $q->{got} >= $q->{need} : $q->{k} eq 'clear' ? $g->{S}{w}{sites}[ $q->{site} ]{done} : 0 }
sub task_line ($g, $q) { ($g->task_done($q) ? '* ' : '- ') . $q->{t} . ($q->{k} eq 'slay' ? " $q->{got}/$q->{need}" : '') }
sub task_short ($g, $q) { $q->{k} eq 'slay' ? "Cull $q->{got}/$q->{need} $BIOME{ $q->{biome} }{n}" : $q->{t} }
sub _reward ($g, $q) {
    my $h = $g->h;
    $q->{paid} = 1;
    $h->{gold} += $q->{gold};
    $g->ui->say('Task done', [[$q->{t}, 'yellow'], "You are paid $q->{gold} gold."]);
    $g->log("Done: $q->{t}. +$q->{gold} gold.", 'lime');
    $g->loot(make_item(max($q->{lv}, $h->{lvl}), max($q->{item}, roll_rarity($h->{lvl})), hero => $h)) if $q->{item};
    $g->xp(int(xp_need(min($h->{lvl}, $q->{lv} + 3)) * $q->{xp}));
}
sub _letters ($g, $id) {
    my $S = $g->{S};
    for my $q (grep { $_->{k} eq 'letter' && $_->{site} == $id } @{ $S->{quests} }) { $g->_reward($q) }
    @{ $S->{quests} } = grep { !$_->{paid} } @{ $S->{quests} };
}
sub tasks ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $e = keys %{ $h->{embers} };
    my @w = map { my $s = $_; my $w = $WARDEN{ $s->{warden} }; { t => sprintf('%s %s', $s->{done} ? '*' : '&', $s->{known} ? $w->{n} : 'A Warden you have not found'), c => $s->{done} ? 'lime' : 'red', off => 1, d => $s->{known} ? [[$w->{n}, 'red'], $w->{d}, "$s->{n}, level $s->{lv}", $s->{done} ? 'Defeated. ' . $w->{boon}[1] . ' taken.' : ()] : ['Search the far country. Rumours help.'] } } grep { $_->{t} eq 'W' } @{ $S->{w}{sites} };
    my $land = $g->found_on ? 1 : 0;
    my ($i, $k) = $ui->menu(title => "Tasks   Embers $e/6", nonum => 1, keys => 'd', help => 'Enter goes there, d gives up a task', items => [($land ? { t => 'Your land: ' . $g->found_short, c => 'yellow', d => [[ucfirst((homeland($h))[3]), 'yellow'], $g->found_text] } : ()), (map { { t => $g->task_line($_), c => $g->task_done($_) ? 'lime' : 'white', d => [[$_->{t}, 'yellow'], $_->{d}, $g->task_done($_) ? ['Done! Any notice board or guild hall will pay.', 'lime'] : (), "Reward: $_->{gold} gold"] } } @{ $S->{quests} }), @w]);
    return unless defined $i;
    if ($land && !$i--) { return $k eq 'd' ? undef : $g->found_go }
    return unless $i < @{ $S->{quests} };
    if ($k eq 'd') { splice @{ $S->{quests} }, $i, 1 if $ui->confirm('Give up', 'Tear up this notice?') } else { $g->go_task($S->{quests}[$i]) }
}

# ================================================================ small places
sub shrine ($g, $s) {
    my ($h, $ui) = ($g->h, $g->ui);
    $s->{done} = 1;
    pet_rest($h);
    my $d = derive($h);
    @$h{qw(hp fp)} = @$d{qw(hp fp)};
    $h->{bless} = max(0, $h->{bless}) + 3;
    my $n = $g->reveal_site;
    $ui->say($s->{n}, ['A niche, a stub of candle, and a carved hand held out. You put yours in it. It is warm.', '', ['You are healed and blessed for a while.', 'lime'], ($n ? ["You see, briefly and from above, " . site_word($n) . " $n->{n}.", 'pink'] : ())]);
    $g->xp(int(xp_need($h->{lvl}) * .06));
}
sub curiosity ($g, $s) {
    my $S = $g->{S};
    $s->{done} = 1;
    my $b = biome_at($S->{w}, $s->{x}, $s->{y});
    my @e = grep { $_->{b} eq $b || $_->{b} eq '' } @EVENTS;
    my @m = grep { $_->{b} } @e;
    $g->event(pick(@m ? @m : @e));
    return if $S->{x} != $s->{x} || $S->{y} != $s->{y} || !chance(60);
    $g->log('Nearby, half buried, something glints.', 'yellow');
    $g->loot(make_item(max($s->{lv}, 1), max(1, roll_rarity($s->{lv}, 30)), hero => $g->h));
}

# ================================================================ dungeons
sub enter_dungeon ($g, $s) {
    my ($S) = $g->{S};
    $S->{dun} = { site => $S->{w}{at}{"$s->{x},$s->{y}"} };
    $g->_floor($s->{deep} || 1);
    $g->log("You enter $s->{n}.", 'tan');
    $g->store;
}
sub _floor ($g, $n) {
    my ($S, $h) = ($g->{S}, $g->h);
    my $s = $S->{w}{sites}[ $S->{dun}{site} ];
    my $t = $s->{t};
    my $floors = $t eq 'W' ? 2 : $t eq 'K' ? 3 : $s->{floors};
    $n = min($n, $floors);
    $s->{deep} = $n;
    my $theme = $t eq 'D' ? $s->{theme} : $BIOME{ $t eq 'K' ? 'blight' : $s->{warden} }{site};
    my $lv = $t eq 'D' ? $s->{lv} : $s->{lv} - 1;
    my $boss;
    if ($n == $floors) {
        if ($t eq 'D') {
            my $row = pick(@{ $MONSTER{ $DTHEME{$theme}{pool}[0] } });
            $s->{boss} ||= rnd_name() . ' the ' . pick(qw(Unburied Gnawer Tallow-Eyed Crowned Bellringer Unkind Flayed Hoarder Whisperer Lantern-Eater Sour Twice-Dead));
            $boss = Wyrdhearth::Battle::make_foe([$s->{boss}, @$row[1 .. 4]], $s->{lv}, boss => 1);
        } else { $boss = Wyrdhearth::Battle::make_warden($t eq 'K' ? 'king' : $s->{warden}, $s->{lv}) }
    }
    $S->{dun}{f} = new_floor($theme, max(1, $lv), $n, $n == $floors, $h, $boss);
    $S->{dun}{col} = $DTHEME{$theme}{col};
    $S->{dun}{floors} = $floors;
    $g->log('The stone sounds hollow somewhere on this floor.', 'tan') if $h->{race} eq 'dwarf' && %{ $S->{dun}{f}{secret} };
}
# A capital letter is a pack, a small one a lone foe, & a master.
sub _glyph ($m) { $m->{g} eq '&' ? '&' : (grep { $_->{hp} > 0 } @{ $m->{foes} }) > 1 ? uc $m->{g} : lc $m->{g} }
sub dungeon_draw ($g, $lit) {
    my ($S, $ui) = ($g->{S}, $g->ui);
    my ($f, $dn) = ($S->{dun}{f}, $S->{dun});
    my ($DW, $DH) = ($Wyrdhearth::World::DW, $Wyrdhearth::World::DH);
    my ($R, $C) = $ui->size;
    $ui->clear;
    my ($vw, $vh) = ($C - 29, $R - 6);
    my $ox = $vw >= $DW ? -int(($vw - $DW) / 2) : clamp($f->{x} - int($vw / 2), 0, $DW - $vw);
    my $oy = $vh >= $DH ? -int(($vh - $DH) / 2) : clamp($f->{y} - int($vh / 2), 0, $DH - $vh);
    $g->{view} = [$ox, $oy];
    my %gl = ('$' => 'yellow', '~' => 'ice', '>' => 'white', '<' => 'white', '^' => 'red', 'B' => 'orange', '+' => 'tan');
    for my $r (0 .. $vh - 1) { for my $c (0 .. $vw - 1) {
        my ($x, $y) = ($ox + $c, $oy + $r);
        next unless d_seen($f, $x, $y);
        my $t = d_tile($f, $x, $y);
        my $on = $lit->{"$x,$y"};
        if ($t eq '^' && !($f->{armed} || {})->{"$x,$y"}) { $ui->put($r, $c, '^', $on ? 'grey' : 'dim'); next }    # already sprung
        $ui->put($r, $c, $t, $gl{$t} || ($t eq '#' ? ($on ? $dn->{col} : 'dim') : $on ? 'white' : 'dim'), $gl{$t} ? 1 : 0);
    } }
    for my $m (@{ $f->{mon} }) {
        my ($r, $c) = ($m->{y} - $oy, $m->{x} - $ox);
        $ui->put($r, $c, _glyph($m), $m->{g} eq '&' ? 'purple' : $m->{awake} ? 'red' : 'orange', 1) if $lit->{"$m->{x},$m->{y}"} && $r >= 0 && $c >= 0 && $r < $vh && $c < $vw;
    }
    $ui->put($f->{y} - $oy, $f->{x} - $ox, '@', 'white', 3);
    my $s = $S->{w}{sites}[ $dn->{site} ];
    $g->{sight} = [map { my ($t, $w, $c) = Wyrdhearth::Battle::size_up($g->h, $_->{foes}); [_glyph($_) . " $t", $w . ($_->{awake} ? '' : ', unaware'), $c] }
        sort { max(abs($a->{x} - $f->{x}), abs($a->{y} - $f->{y})) <=> max(abs($b->{x} - $f->{x}), abs($b->{y} - $f->{y})) } grep { $lit->{"$_->{x},$_->{y}"} } @{ $f->{mon} }];
    $g->panel($C - 28, $R, [$s->{n}, 'yellow'], ["Floor $f->{n} of $dn->{floors}, level $f->{lv}", $f->{lv} > $g->h->{lvl} + 1 ? 'red' : 'lime']);
    $g->draw_log($R - 6, $C, 5);
    $ui->flush;
}
our %DMOVE = (UP => [0, -1], DOWN => [0, 1], LEFT => [-1, 0], RIGHT => [1, 0], k => [0, -1], j => [0, 1], h => [-1, 0], l => [1, 0], y => [-1, -1], u => [1, -1], b => [-1, 1], n => [1, 1]);
sub dungeon_turn ($g) {
    my $S = $g->{S};
    my $f = $S->{dun}{f};
    $g->dungeon_draw(d_light($f));
    my $k = $g->ui->key;
    if (my $m = $DMOVE{$k}) { return $g->dungeon_step(@$m) }
    if ($k eq 'x') { return $g->explore }
    if ($k eq '>') { return $g->walk_to(sub ($x, $y) { d_seen($f, $x, $y) && d_tile($f, $x, $y) =~ /[>B]/ }, 'You have not found the way down yet.') if d_tile($f, @$f{qw(x y)}) !~ /[>B]/; return $g->dungeon_use }
    if ($k eq '<') { return $g->walk_to(sub ($x, $y) { d_seen($f, $x, $y) && d_tile($f, $x, $y) eq '<' }, 'You cannot find the stairs.') if d_tile($f, @$f{qw(x y)}) ne '<'; return $g->dungeon_use }
    if ($k eq '.') { $g->_notice(d_light($f), 1); return $g->dungeon_step(0, 0) }
    return $g->dungeon_use if $k eq 'ENTER' || $k eq ' ';
    $g->common_key($k);
}
sub _set ($f, $x, $y, $c) { substr($f->{map}[$y], $x, 1) = $c }
sub dungeon_step ($g, $dx, $dy) {    # returns true if a longer walk should stop
    my ($S, $h) = ($g->{S}, $g->h);
    my $f = $S->{dun}{f};
    my ($x, $y) = ($f->{x} + $dx, $f->{y} + $dy);
    my $t = d_tile($f, $x, $y);
    return 1 if $t =~ /[# ]/;
    if (my $m = monster_at($f, $x, $y)) { $g->_clash($m, !$m->{awake}); return 1 }
    if ($t eq '$') { $g->_open($x, $y); return 1 }
    if ($t eq '^' && ($f->{armed} || {})->{"$x,$y"}) {
        if ($h->{cls} eq 'rogue') { $g->_disarm($x, $y); return 1 }
        return 1 unless $g->ui->confirm('Trap', 'There is a trap there, and you know it. Step on it anyway?');
        delete $f->{armed}{"$x,$y"};
        $f->{traps}{"$x,$y"} = 1;
    }
    my $before = d_light($f);    # who was in sight before this step
    my $calm = !grep { $before->{"$_->{x},$_->{y}"} } @{ $f->{mon} };
    @$f{qw(x y)} = ($x, $y);
    $S->{turns}++;
    $g->pass(1, .02) if $S->{turns} % 12 == 0;
    my $stop = 0;
    if (delete $f->{traps}{"$x,$y"}) {
        _set($f, $x, $y, '^');
        $stop = 1;
        $g->_spring('Darts!', 'A pit!', 'A swinging log!', 'The floor bites.');
    }
    if ($t =~ /[~<>B]/) {
        $stop = 1;
        if ($t eq 'B') { $g->dungeon_use }
        else { $g->log({ '~' => 'A fountain, faintly luminous. Enter drinks.', '<' => 'Stairs up to the daylight. Enter leaves.', '>' => 'Stairs down. Enter descends.' }->{$t}, 'grey') }
        return 1 unless $S->{dun} && $S->{dun}{f} == $f;
    }
    my $lit;
    return 1 if $g->_others_move;
    $lit = d_light($f);
    $stop = 1 if $g->_notice($lit);
    return 1 unless $S->{dun} && $S->{dun}{f} == $f;
    if ($calm && (my $m = first { $lit->{"$_->{x},$_->{y}"} } @{ $f->{mon} })) {
        my ($t, $w, $c) = Wyrdhearth::Battle::size_up($h, $m->{foes});
        my $how = join ', ', reach($h) ? 'a shoots' : (), far_skills($h) ? 'c casts' : ();
        $g->log("You see $t. It looks $w." . ($how ? " ($how)" : ''), $c);
    }
    return 1 if $stop || ($calm && grep { $lit->{"$_->{x},$_->{y}"} } @{ $f->{mon} });
    return 0;
}
sub _others_move ($g) {    # everything else takes its turn; true if a fight broke out
    my ($h, $f) = ($g->h, $g->{S}{dun}{f});
    my $m = step_monsters($f, $h->{cls} =~ /rogue|ranger/ || $h->{race} eq 'halfling' ? 28 : 0) or return 0;
    $g->dungeon_draw(d_light($f));
    $g->_clash($m, 0);
    return 1;
}
sub _fallen ($g, $m) {
    my $f = $g->{S}{dun}{f};
    @{ $f->{mon} } = grep { $_ != $m } @{ $f->{mon} };
    $g->_boss_down($m->{foes}[0]) if $m->{foes}[0]{boss};
}
# ---------------------------------------------------------------- striking from afar
our $CAST_RANGE = 9;
sub shoot ($g) {
    my $h = $g->h;
    return $g->log('Nobody is in sight. Fights in the open begin by themselves.', 'grey') unless $g->{S}{dun};
    my $n = reach($h) or return $g->log('Your weapon has no reach. Walk into a foe to attack' . (far_skills($h) ? ', or c to cast.' : '.'), 'grey');
    my $m = $g->_aim($n, 'Shoot') or return;
    $g->_volley($m, undef);
}
sub cast ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my @ab = ($S->{dun} ? far_skills($h) : (), mending($h), lasting($h));
    return $g->log($S->{dun} || !far_skills($h) ? 'You have no skill that works from here.' : 'Nobody is in sight to cast at.', 'grey') unless @ab;
    my $a = Wyrdhearth::Fight::choose($g, @ab) or return;
    return $g->log("You need $a->[2] focus for $a->[1].", 'red') if $h->{fp} < $a->[2];
    if (my $k = $a->[4]{boon}) {
        boon_cast($h, $a);
        $g->log("$a->[1]: " . boon_text($h, $k) . " for $BOON{$k}{h} hours.", 'ice');
        $g->_others_move if $S->{dun};
        return;
    }
    if (!$a->[4]{mul}) {
        my $who = $g->_whom($a->[1], self => 1, party => $CLASS{ $h->{cls} }{healer}) or return;
        $h->{fp} -= $a->[2];
        $g->_mend($who, $a->[1], $a->[4]{heal}, $a->[4]{heal} >= .4 ? 2 : 1);
        $g->log("$STATUS{ $a->[4]{self}[0] }[0] only works in a fight.", 'grey') if $a->[4]{self};
        $g->_others_move if $S->{dun};
        return;
    }
    my $m = $g->_aim($CAST_RANGE, $a->[1]) or return;
    $g->_volley($m, $a);
}
# Healing outside a fight: who is it for? 'self', 'pet', 'ret', or nothing. %o: self, party (may it
# be given to others), ask (always ask before giving it to somebody else)
sub _whom ($g, $title, %o) {
    my $h = $g->h;
    my $d = derive($h);
    my (@w, @i);
    if ($o{self} && $h->{hp} < $d->{hp}) { push @w, 'self'; push @i, { t => "You ($h->{hp}/$d->{hp})" } }
    if ($o{party} && pet_ails($h)) { my $p = $h->{pet}; push @w, 'pet'; push @i, { t => "$p->{n} the $PET{ $p->{k} }{n} (" . ($p->{down} ? 'down' : "$p->{hp}/" . pet_max($h)) . ')' } }
    if ($o{party} && $h->{ret} && $h->{ret}{hurt}) { push @w, 'ret'; push @i, { t => 'Followers (' . $h->{ret}{hurt} . ' wounded)' } }
    if (!@w) { $g->log($o{party} && has_party($h) ? 'Nobody needs healing.' : $o{self} ? 'You are not hurt.' : 'You have nobody to tend.', 'grey'); return }
    return $w[0] if @w == 1 && ($w[0] eq 'self' || !$o{ask});
    my ($i) = $g->ui->menu(title => "$title: for whom?", items => \@i);
    return defined $i ? $w[$i] : undef;
}
sub _mend ($g, $who, $by, $part, $n) {    # $part of their health, or $n followers back on their feet
    my $h = $g->h;
    my $d = derive($h);
    if ($who eq 'self') { my $was = $h->{hp}; $h->{hp} = min($d->{hp}, int($was + $d->{hp} * $part)); return $g->log("$by: you recover " . ($h->{hp} - $was) . ' health.', 'lime') }
    if ($who eq 'pet') { my $p = $h->{pet}; my $up = $p->{down}; pet_mend($h, $part); return $g->log("$by: $p->{n} " . ($up ? 'is back up' : 'feels better') . " ($p->{hp}/" . pet_max($h) . ').', 'lime') }
    my (undef, $one, $many) = calling($h);
    $n = ret_mend($h, $n);
    $g->log("$by: " . plural($n, $one, $many) . ' back on their feet.', 'lime');
}
# Ask for a direction and return the nearest visible foe roughly that way.
sub _aim ($g, $range, $what) {
    my $f = $g->{S}{dun}{f};
    my $lit = d_light($f);
    my $far = sub ($m) { max(abs($m->{x} - $f->{x}), abs($m->{y} - $f->{y})) };
    my @see = sort { $far->($a) <=> $far->($b) } grep { $lit->{"$_->{x},$_->{y}"} } @{ $f->{mon} };
    if (!@see) { $g->log('Nothing in sight to aim at.', 'grey'); return }
    my @m = grep { $far->($_) <= $range } @see;
    if (!@m) { $g->log("Too far away: your reach is $range paces, and it is at " . $far->($see[0]) . '.', 'grey'); return }
    $g->dungeon_draw($lit);
    my ($R, $C) = $g->ui->size;
    $g->ui->put($R - 1, 1, substr("$what: which direction? Enter for the nearest, Esc to stop.", 0, $C - 31), 'yellow', 1);
    $g->ui->flush;
    my $k = $g->ui->key;
    return $m[0] if $k =~ /^(?:ENTER|a|c| )$/;
    my $v = $DMOVE{$k} or return;
    my $len = sqrt($v->[0]**2 + $v->[1]**2);
    my ($t) = grep { my ($x, $y) = ($_->{x} - $f->{x}, $_->{y} - $f->{y}); ($x * $v->[0] + $y * $v->[1]) / ($len * sqrt($x * $x + $y * $y)) > .7 } @m;
    $g->log('Nothing that way within reach.', 'grey') unless $t;
    return $t;
}
sub _volley ($g, $m, $ab) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $f = $S->{dun}{f};
    return $g->_clash($m, !$m->{awake}) if max(abs($m->{x} - $f->{x}), abs($m->{y} - $f->{y})) <= 1;
    $g->_fly($m, $ab) if $g->{pause};
    my $bt = Wyrdhearth::Battle->new($h, $m->{foes}, alone => 1);
    $bt->volley($ab, $m->{awake} ? .5 : 1);    # full force only on the unwary
    $g->log($_, /critical|falls|destroyed|no more|collapses/ ? 'lime' : 'white') for @{ $bt->{log} };
    $m->{awake} = $m->{rush} = 1;
    if ($bt->over eq 'won') { $g->_spoils($bt, $m->{foes}); $g->_fallen($m) }
    return unless $S->{dun} && $S->{dun}{f} == $f;
    $S->{turns}++;
    $g->pass(1, .02) if $S->{turns} % 12 == 0;
    $g->_others_move;
}
sub _fly ($g, $m, $ab) {    # draw the missile on its way
    my $f = $g->{S}{dun}{f};
    my ($dx, $dy) = ($m->{x} - $f->{x}, $m->{y} - $f->{y});
    my $n = max(abs $dx, abs $dy);
    my $bow = !$ab && (($g->h->{gear}{weapon} || $g->h->{gear}{off} || {})->{type} || '') =~ /bow|dagger/;
    my $ch = !$bow ? '*' : abs($dx) > 2 * abs($dy) ? '-' : abs($dy) > 2 * abs($dx) ? '|' : $dx * $dy > 0 ? '\\' : '/';
    my $col = $ELCOL{ $ab && $ab->[4]{el} ? $ab->[4]{el} : derive($g->h)->{el} } || 'white';
    $col = 'pink' if !$bow && $col eq 'white';
    my $lit = d_light($f);
    for my $i (1 .. $n - 1) {
        $g->dungeon_draw($lit);
        $g->ui->put(int($f->{y} + $dy * $i / $n + .5) - $g->{view}[1], int($f->{x} + $dx * $i / $n + .5) - $g->{view}[0], $ch, $col, 1);
        $g->ui->flush;
        select undef, undef, undef, .025;
    }
}
sub _clash ($g, $m, $ambush) {
    my $f = $g->{S}{dun}{f};
    my $r = $g->fight($m->{foes}, $ambush && !$m->{foes}[0]{boss} ? (ambush => 1) : ());
    if ($r eq 'won') { $g->_fallen($m) }
    else {    # step back to the stairs; it stays, wounded and awake
        my ($y) = grep { index($f->{map}[$_], '<') >= 0 } 0 .. $#{ $f->{map} };
        @$f{qw(x y)} = (index($f->{map}[$y], '<'), $y);
        $m->{foes} = [grep { $_->{hp} > 0 } @{ $m->{foes} }];
        $_->{st} = {} for @{ $m->{foes} };
        $m->{awake} = $m->{rush} = 0;
        $g->log('You run, and find yourself back at the stairs.', 'grey');
    }
}
sub _boss_down ($g, $b) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    return $g->log("$b->{n} is dead. The hoard (B) is yours.", 'yellow') unless $b->{warden};
    my $s = $S->{w}{sites}[ $S->{dun}{site} ];
    if ($b->{warden} eq 'king') { $s->{done} = 1; $S->{dun} = undef; $g->victory; $g->store; return }
    my ($attr, $ember) = @{ $WARDEN{ $b->{warden} }{boon} };
    $h->{embers}{ $b->{warden} } = 1;
    $h->{attr}{$attr} += 2;
    my $n = keys %{ $h->{embers} };
    $ui->say($ember, ["$b->{n} lets go at last. Something small and bright rolls to a stop against your boot.", '', ["You take the $ember. $ATTR_NAME{$attr} +2.", 'orange'], $n == 6 ? ['All six Embers are yours. Far away, a door with no handle begins to listen. The First Hearth awaits.', 'yellow'] : "You carry $n of the 6 Embers."]);
    if ($n == 6) { my ($k) = grep { $_->{t} eq 'K' } @{ $S->{w}{sites} }; $k->{known} = 1; reveal_around($S->{w}, $k->{x}, $k->{y}, 4) }
    $g->log("You carry the $ember.", 'orange');
}
# ---------------------------------------------------------------- traps, locks and secret doors
sub _notice ($g, $lit, $again = 0) {    # look for what is hidden nearby; true if something turned up
    my ($h, $f) = ($g->h, $g->{S}{dun}{f});
    my $found = 0;
    for my $w (qw(secret traps)) { for my $k (sort keys %{ $f->{$w} || {} }) {
        my ($x, $y) = split /,/, $k;
        next if !$lit->{$k} || max(abs($x - $f->{x}), abs($y - $f->{y})) > ($w eq 'traps' ? 3 : $h->{race} eq 'elf' ? 8 : 5);
        next if $f->{looked}{$k}++ && !$again;
        next unless chance(find_chance($h, $w));
        delete $f->{$w}{$k};
        $found++;
        if ($w eq 'secret') {
            _set($f, $x, $y, '+');
            $g->log({ elf => 'One of these stones was never part of the wall. A secret door (+)!', dwarf => 'The stone is thin here, and you know it as you know your own name. A secret door (+)!' }->{ $h->{race} } || 'A draught, where there should be none. A secret door (+)!', 'yellow');
            next;
        }
        _set($f, $x, $y, '^');
        $f->{armed}{$k} = 1;
        $g->log('You spot a trap (^) before it spots you.', 'yellow');
        $g->_disarm($x, $y) if $h->{cls} eq 'rogue' && !grep { $_->{awake} && $lit->{"$_->{x},$_->{y}"} } @{ $f->{mon} };
    } }
    return $found;
}
sub _spring ($g, @what) {    # a trap goes off
    my $h = $g->h;
    my ($ok) = check($h, 'agi', 1);
    return $g->log('A trap clicks. You are already elsewhere.', 'lime') if $ok;
    my $n = int(derive($h)->{hp} * (.1 + rand .1));
    $h->{hp} = max(1, $h->{hp} - $n);
    $g->log(pick(@what) . " You lose $n health.", 'red');
}
sub _disarm ($g, $x, $y) {    # rogues only
    my ($h, $f) = ($g->h, $g->{S}{dun}{f});
    my $p = tinker_chance($h);
    my ($i) = $g->ui->menu(title => 'A trap', text => pick('A wire, thin as a hair, at ankle height.', 'One flagstone sits a little too proud.', 'A row of small holes in the wall, all facing you.'), items => [{ t => "Disarm it ($p%)" }, { t => 'Leave it' }]);
    return unless defined $i && $i == 0;
    delete $f->{armed}{"$x,$y"};
    if (chance($p)) {
        _set($f, $x, $y, '.');
        $g->log('Click. It is only furniture now.', 'lime');
        $g->xp(3 + 2 * $f->{lv});
    } else { $g->log('Your hand slips.', 'orange'); $g->_spring('Darts!', 'A blade on a spring!', 'A puff of something green!') }
    $g->_spend;
}
sub _spend ($g) {    # a turn passes on the spot; true if a fight broke out
    my $S = $g->{S};
    $S->{turns}++;
    $g->pass(1, .02) if $S->{turns} % 12 == 0;
    return $g->_others_move;
}
sub _din ($g) {    # noise wakes the neighbours
    my $f = $g->{S}{dun}{f};
    my @up = grep { !$_->{awake} && !$_->{foes}[0]{boss} && max(abs($_->{x} - $f->{x}), abs($_->{y} - $f->{y})) <= 12 && chance(60) } @{ $f->{mon} };
    $_->{awake} = 1 for @up;
    $g->log('Something heard that.', 'orange') if @up;
}
sub _open ($g, $x, $y) {    # the hero stands beside a chest
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $f = $S->{dun}{f};
    my $c = $f->{chest}{"$x,$y"} ||= {};
    my $thief = $h->{cls} eq 'rogue';
    $c->{shown} = 1;
    $c->{known} = 1 if $c->{trap} && !$c->{checked}++ && chance(find_chance($h, 'traps'));
    my $dare = 0;
    my $last;    # the newest line of the log when a menu was last shown
    my $ask = sub ($title, $text, @o) {    # the menu hides the log, so what just happened is repeated in it
        my @new;
        if ($last) { for (reverse @{ $S->{log} }) { last if $_ == $last; unshift @new, $_->[0] } }
        $g->log('You bend over the chest.', 'grey') unless @{ $S->{log} };
        $last = $S->{log}[-1];
        $g->dungeon_draw(d_light($f));
        my ($i) = $ui->menu(title => "$title   Health $h->{hp}", text => join("\n", @new, @new ? '' : (), $text), items => [map { { t => $_ } } @o]);
        return $i;
    };
    while (1) {
        if ($c->{trap} && $c->{known} && !$dare) {
            my $p = tinker_chance($h);
            my @o = (($thief ? ["Disarm it ($p%)", 'try'] : ()), ['Open it and hope', 'dare'], ['Leave it', 'leave']);
            my $i = $ask->('A trapped chest', 'There is a needle beside the hinge, and it is not there for sewing.', map { $_->[0] } @o);
            return if !defined $i || $o[$i][1] eq 'leave';
            if ($o[$i][1] eq 'dare') { $dare = 1; next }
            delete $c->{trap};
            if (chance($p)) { $g->log('The needle comes out clean.', 'lime'); $g->xp(3 + 2 * $f->{lv}) }
            else { $g->log('Your hand slips.', 'orange'); $g->_spring('A needle in the thumb!', 'A puff of something green!') }
        } elsif ($c->{lock}) {
            my $p = $thief ? tinker_chance($h) : force_chance($h);
            my $i = $ask->('A locked chest', $thief ? 'You have picks for this.' : $c->{tries} ? 'It is a little more bent than it was. Much more of this and it will never open.' : 'You have no picks, but you do have a boot. It will be loud, it will hurt, and too many kicks will jam it for good.',
                ($thief ? 'Pick the lock' : 'Force it open') . " ($p%)", 'Leave it');
            return unless defined $i && $i == 0;
            my $ok = chance($p);
            if ($ok) { delete $c->{lock}; $c->{smashed} = 1 unless $thief }
            if ($thief) { $g->log($ok ? 'The lock gives up quietly.' : 'The pick slips. The lock is smug about it.', $ok ? 'lime' : 'grey'); $g->xp(2 + $f->{lv}) if $ok }
            else {
                my $n = $ok ? 0 : max(1, int(derive($h)->{hp} * .03));
                $h->{hp} = max(1, $h->{hp} - $n);
                $g->log($ok ? 'The lid comes off, along with most of one side.' : "The chest wins this round. You lose $n health.", $ok ? 'lime' : 'orange');
                $g->_din;
                if (!$ok && chance(20 * ++$c->{tries})) {    # each failure makes the next one likelier to be the last
                    delete $f->{chest}{"$x,$y"};
                    _set($f, $x, $y, '.');
                    my $t = pick('The lock is broken beyond repair and the lid is jammed fast.', 'Something snaps inside the lock. The lid will never move again.', 'The chest folds in on itself, contents and all.');
                    $g->log("$t Whatever was in there is staying there.", 'red');
                    $g->dungeon_draw(d_light($f));
                    $ui->say('Jammed', ["The chest wins. You lose $n health.", '', [$t, 'orange'], 'Whatever was in there is staying there.']);
                    $g->_spend;
                    return;
                }
            }
        } else {
            $g->_spring('A needle in the thumb!', 'Darts from the lid!', 'A puff of something green!') if delete $c->{trap};
            delete $f->{chest}{"$x,$y"};
            $g->_chest($x, $y, %$c);
            $g->_spend;
            return;
        }
        return if $g->_spend || !$S->{dun} || $S->{dun}{f} != $f;
    }
}
sub _chest ($g, $x, $y, %o) {    # what is inside. rich: a hidden one; smashed: opened by force
    my ($S, $h) = ($g->{S}, $g->h);
    my $f = $S->{dun}{f};
    _set($f, $x, $y, '.');
    my $gold = int((8 + 6 * $f->{lv}) * (.6 + rand .8) * (1 + derive($h)->{gold} / 100) * ($o{rich} ? 1.6 : 1));
    $h->{gold} += $gold;
    $g->log("The chest holds $gold gold.", 'yellow');
    if ($o{smashed} && chance(25)) { $g->log('Something in there was glass.', 'grey') }
    elsif (chance($o{rich} ? 70 : 35)) { my $c = weighted({ ($f->{lv} > 12 ? 'heal3' : $f->{lv} > 6 ? 'heal2' : 'heal1') => 5, focus => 3, bomb => 2, recall => 1, (has_party($h) ? (band => 2) : ()) }); add_con($h, $c); $g->log("Also: $CONSUM{$c}[0].", 'lime') }
    $g->loot(make_item($f->{lv}, max($o{rich} ? 2 : 1, roll_rarity($f->{lv}, $o{rich} ? 45 : 25)), hero => $h)) if $o{rich} || chance(60);
}
sub dungeon_use ($g) {
    my ($S, $h, $ui) = ($g->{S}, $g->h, $g->ui);
    my $f = $S->{dun}{f};
    my $t = d_tile($f, @$f{qw(x y)});
    my $s = $S->{w}{sites}[ $S->{dun}{site} ];
    if ($t eq '<') { if ($ui->confirm('Stairs', 'Climb back to the surface? The dead things here will be replaced by new ones.')) { $S->{dun} = undef; $S->{calm} = 4; $g->log("You leave $s->{n}.", 'tan'); $g->store } }
    elsif ($t eq '>') { $g->_floor($f->{n} + 1); $g->log("You descend to floor " . ($f->{n} + 1) . '.', 'tan'); $g->store }
    elsif ($t eq '~') { pet_rest($h); my $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)}; _set($f, @$f{qw(x y)}, '.'); $g->log('Cold, clear, and older than the stone. You are restored.', 'ice') }
    elsif ($t eq 'B') {
        if (first { $_->{foes}[0]{boss} } @{ $f->{mon} }) { return $g->log('Not while its master lives.', 'red') }
        _set($f, @$f{qw(x y)}, '.');
        $s->{done} = 1;
        my $big = $s->{t} eq 'W';
        my $gold = int((40 + 22 * $s->{lv}) * (.8 + rand .4) * (1 + derive($h)->{gold} / 100) * ($big ? 1.8 : 1));
        $h->{gold} += $gold;
        $ui->say('The hoard', ["$gold gold, in the coins of nine dead kings.", 'And at the bottom, wrapped in oilcloth, something made to last.']);
        $g->loot($big && chance(45) ? random_unique($h, $s->{lv} + 1) : make_item($s->{lv} + 1, max($big ? 4 : $s->{lv} > 5 ? 3 : 2, roll_rarity($s->{lv}, 40)), hero => $h));
        $g->xp(int(xp_need(min($h->{lvl}, $s->{lv} + 1)) * .25));
        $g->log("$s->{n} is cleared.", 'lime');
        $g->win_ground($s->{x}, $s->{y}, $big ? 5 : 2);
        if ($ui->confirm('Leave', 'There is nothing more to fear here. Return to the surface?')) { $S->{dun} = undef; $S->{calm} = 4 }
        $g->store;
    }
    else {    # something within arm's reach?
        for my $dy (-1 .. 1) { for my $dx (-1 .. 1) {
            my ($x, $y) = ($f->{x} + $dx, $f->{y} + $dy);
            return $g->_open($x, $y) if d_tile($f, $x, $y) eq '$' && !monster_at($f, $x, $y);
            return $g->_disarm($x, $y) if $h->{cls} eq 'rogue' && ($f->{armed} || {})->{"$x,$y"};
        } }
        $g->log('Nothing here to use.', 'grey');
    }
}
sub _walk ($g, $goal) {    # follow a path until something interrupts; true if it moved
    my $f = $g->{S}{dun}{f};
    my $open = sub ($x, $y) { d_seen($f, $x, $y) && d_tile($f, $x, $y) !~ /[# ^\$]/ && !monster_at($f, $x, $y) };
    my $p = bfs_path(@$f{qw(x y)}, $goal, $open, $Wyrdhearth::World::DW, $Wyrdhearth::World::DH) or return 0;
    for my $c (@$p) {
        my $stop = $g->dungeon_step($c->[0] - $f->{x}, $c->[1] - $f->{y});
        return 2 if $stop || !$g->{S}{dun} || $g->{S}{dun}{f} != $f;
        if ($g->{pause}) { $g->dungeon_draw(d_light($f)); return 2 if $g->ui->key(12) ne '' }
        last if !$goal->(@{ $p->[-1] });    # the goal was a frontier and is now seen: replan
    }
    return 1;
}
sub walk_to ($g, $goal, $no) { $g->_walk($goal) or $g->log($no, 'grey') }
sub explore ($g) {
    my $f = $g->{S}{dun}{f};
    my $lit = d_light($f);
    if (my $m = first { $lit->{"$_->{x},$_->{y}"} && $_->{awake} } @{ $f->{mon} }) {    # company: go and meet it
        return $g->_walk(sub ($x, $y) { $x == $m->{x} && $y == $m->{y} });
    }
    my $box = $f->{chest} ||= {};
    for my $y (0 .. $#{ $f->{map} }) { my $x = -1; $box->{"$x,$y"} ||= {} while ($x = index $f->{map}[$y], '$', $x + 1) >= 0 }
    my %skip;    # chests in sight that no path leads to yet
    my $chest = sub { first { my ($x, $y) = split /,/; !$skip{$_} && !$box->{$_}{shown} && d_seen($f, $x, $y) } sort keys %$box };
    my $edge = sub ($x, $y) {    # seen floor next to something unseen. A chest in sight comes first
        return 0 if !d_seen($f, $x, $y) || $chest->();
        my $t = d_tile($f, $x, $y);
        return 0 if $t =~ /[# ^\$]/ || monster_at($f, $x, $y);
        for my $d ([0, 1], [1, 0], [0, -1], [-1, 0], [1, 1], [-1, -1], [1, -1], [-1, 1]) { my ($a, $b) = ($x + $d->[0], $y + $d->[1]); return 1 if !d_seen($f, $a, $b) && d_tile($f, $a, $b) ne ' ' }
        return 0;
    };
    for (1 .. 200) {
        if (my $k = $chest->()) {    # stop beside it, and say so once
            my ($x, $y) = split /,/, $k;
            my $by = sub ($p, $q) { max(abs($p - $x), abs($q - $y)) == 1 && d_seen($f, $p, $q) && d_tile($f, $p, $q) !~ /[# ^\$]/ && !monster_at($f, $p, $q) };
            my $near = sub { max(abs($f->{x} - $x), abs($f->{y} - $y)) == 1 };
            my $r = $near->() || $g->_walk($by);
            return if $r == 2 && !$near->();
            if ($near->()) { $box->{$k}{shown} = 1; return $g->log('A chest ($). Step onto it or press Enter to open it; x walks on.', 'yellow') }
            $skip{$k} = 1 unless $r;
            next;
        }
        my $r = $g->_walk($edge);
        return if $r == 2;
        next if $r;
        $g->log('You are leaving a chest behind ($).', 'tan') if grep { my ($x, $y) = split /,/; d_seen($f, $x, $y) } keys %$box;
        return $g->log(@{ $f->{mon} } && !$f->{last} ? 'Explored, except where something is sleeping. > goes to the stairs.' : 'There is nothing left to explore here. > goes on.', 'grey');
    }
}

# ================================================================ holds
sub build_hold ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    return $ui->say('Build', "You own nothing but what you carry. At level $HOLD_LEVEL you may raise a hold of your own.") if $h->{lvl} < $HOLD_LEVEL;
    return $ui->say('Build', "You already have a home: " . hold_name($h->{hold}) . '.') if $h->{hold};
    my $f = $h->{found} || {};
    my $land = (homeland($h))[3];
    return $ui->say('Build', ["Your people will not hear of living anywhere but $land, and it is not yours yet.", '', $g->found_text]) unless $f->{done};
    my $site = site_at($S->{w}, @$S{qw(x y)});
    return $ui->say('Build', "Your hold belongs in $land. Press g and choose it to go there.") unless $site && $site->{t} eq 'C';
    my $b = biome_at($S->{w}, @$S{qw(x y)});
    my ($i) = $ui->menu(title => "Raise a hold in $land?   Gold $h->{gold}", items => [map { my $t = $_; my $k = $HOLD{$t}; { t => sprintf('%-15s %5d%s', $k->{n}, hold_cost($h, $t), kindred($h, $t) ? ' *' : ''), c => hold_cost($h, $t) > $h->{gold} ? 'grey' : kindred($h, $t) ? 'yellow' : 'white',
        d => [(map { [$_, 'tan'] } map { substr $_, 0, 22 } @{ $k->{art} }), [$k->{n}, 'yellow'], $k->{d}, [$k->{perk}, 'lime'], "Followers +$k->{cap}, defence $k->{wall}", kindred($h, $t) ? ['Favoured by your craft', 'yellow'] : ()] } } @HOLDS]);
    return unless defined $i;
    my $t = $HOLDS[$i];
    return $ui->say('Build', 'You need ' . hold_cost($h, $t) . " gold for that. You have $h->{gold}.") if $h->{gold} < hold_cost($h, $t);
    my $n = $ui->prompt('Name your hold', "What will this $HOLD{$t}{n} be called?", pick(qw(Emberwick Lastlight Ravenrest Thornhold Wyrdhearth Greymantle Duskwatch)));
    return unless defined $n && length $n;
    $h->{gold} -= hold_cost($h, $t);
    $g->pass(24 * 7, .1);
    $h->{hold} = { type => $t, name => $n, x => $S->{x}, y => $S->{y}, rooms => {}, garrison => 0, stash => [], coffer => 0, raids => 0, next => $S->{day} + 12 + int rand 6 };
    @$site{qw(t n lv)} = ('H', $n, 1);
    $ui->say($n, [(map { [$_, 'tan'] } @{ $HOLD{$t}{art} }), '', 'A week of hammering, shouting and one memorable argument about windows. Then, one evening, you light the first fire in the grate, and sit down in front of it, and it is yours.', '', [$HOLD{$t}{perk}, 'lime'], '', ['Word travels. By morning there is a queue at the gate, asking where to sign: see "Raise an army".', 'yellow']], w => 60);
    $g->log("You have built $n.", 'yellow');
    $g->tame_land;
    if (my $t = nearest_town($S->{w}, @$S{qw(x y)})) { $g->log("A new road runs from $n to $t->{n}.", 'tan') if lay_road($S->{w}, @$S{qw(x y)}, @$t{qw(x y)}) }
    $g->store;
    $g->hold_menu;
}
sub hold_daily ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my $k = $h->{hold};
    $k->{coffer} += hold_income($h);
    $g->war_daily;
    my $gd = $k->{rooms}{garden} || 0;
    if ($gd && $S->{day} % 3 == 0) { $k->{brew}{ $h->{lvl} > 16 ? 'heal3' : 'heal2' } += $gd; $k->{brew}{focus}++ }
    if ($k->{exp} && $S->{day} >= $k->{exp}{back}) { $k->{exp}{ready} = 1; $g->log("Word from $k->{name}: your expedition is back.", 'orange') if !$k->{exp}{told}++ }
    if ($S->{day} >= $k->{next}) {
        $k->{next} = $S->{day} + 11 + int rand 9;
        my $here = !$S->{dun} && $S->{x} == $k->{x} && $S->{y} == $k->{y};
        if ($here) { $S->{raid} = 1; return }
        my ($a, $dd) = (raid_strength($h), hold_defence($h) + int(army_strength($h, $k->{army}) / 12));
        if (my $x = delete $k->{foe}) { $a = max($a, 30 + int(host_strength($x) / 10)) }
        $k->{raids}++;
        if ($dd >= $a) { my $n = int(40 + $a * 2); $k->{coffer} += $n; $g->log("Raiders broke on the walls of $k->{name} ($a against $dd). $n gold of spoils.", 'lime') }
        else {
            my $n = int($k->{coffer} / 2); $k->{coffer} -= $n;
            my $l = int($k->{garrison} * .3 + rand); $k->{garrison} -= min($l, $k->{garrison}); $h->{ret}{xp}++ if $h->{ret};
            $g->log("$k->{name} was raided ($a against your $dd)! $n gold" . ($l ? " and $l defenders" : '') . ' lost.', 'red');
        }
    }
}
sub _raid_here ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $k = $h->{hold};
    delete $S->{raid};
    $k->{raids}++;
    return $g->raid_battle if army_size($k->{army}) + army_size($h->{army}) > 0;
    delete $k->{foe};
    $ui->say('Raid!', "Torches on the hill, and too many of them. They have come for $k->{name}, and they did not expect you to be in.");
    my $pool = biome_at($S->{w}, $k->{x}, $k->{y});
    my $n = hold_defence($h) >= raid_strength($h) ? 2 : 4;
    $g->log($n == 2 ? 'Your walls thin them out before they reach the door.' : 'They are over the wall!', 'orange');
    $h->{ret}{n} += $k->{garrison} if $h->{ret};    # everyone turns out to fight
    my $g0 = $k->{garrison}; $k->{garrison} = 0;
    my $r = $g->fight(Wyrdhearth::Battle::random_foes($pool, $h->{lvl}, $n));
    if ($h->{ret}) { my $back = min($g0, $h->{ret}{n}); $k->{garrison} = $back; $h->{ret}{n} -= $back }
    if ($r eq 'won') { my $v = 60 + 15 * $h->{lvl}; $k->{coffer} += $v; $ui->say('The hill is quiet', "They leave $v gold in dropped purses, and a very good ladder.") }
    else { $k->{coffer} = int($k->{coffer} / 2); $ui->say('Ashes', 'They take half the coffer while you hide in the root cellar with the turnips.') }
}
# The hold from the road: 10 rows of 78. Each building shows its level, the walls stand in front,
# and once the First Hearth is lit its fire burns on the roof. $pick: a room to point at.
our $VIEW = 10;
our @YARD_X = ([garden => 0], [forge => 11], [hall => 45], [vault => 56], [library => 67]);
our %HOLD_COL = (manor => 'tan', tower => 'purple', castle => 'white', lodge => 'olive', temple => 'ice', barrow => 'night');
sub hold_view ($g, $y0, $pick = '') {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $k = $h->{hold};
    my ($W, $won, $night) = (78, $h->{won}, $g->night);
    my @c = map { [map { [' ', 'white', 0] } 1 .. $W] } 1 .. $VIEW;
    my $put = sub ($y, $x, $t, $col, $f = 0, $glint = 0) {    # spaces are clear
        for my $i (0 .. length($t) - 1) { my $ch = substr $t, $i, 1; $c[$y][$x + $i] = [$ch, $glint && $GLINT{$ch} || $col, $f] if $ch ne ' ' && $x + $i >= 0 && $x + $i < $W }
    };
    if ($night) { $put->($_->[0], $_->[1], $_->[2], 'grey') for [0, 3, '.'], [0, 14, '*'], [1, 9, '.'], [0, 24, '.'], [0, 47, "'"], [0, 54, '.'], [1, 62, '.'], [0, 72, '*'], [0, 65, '.'] }
    my $lit = $won || $night;
    my $art = $HOLD{ $k->{type} }{art};
    for my $i (0 .. 5) { $put->($i + 1, 22, $art->[$i], $won ? 'yellow' : $HOLD_COL{ $k->{type} }, $won ? 1 : 0) }
    for (@YARD_X) {
        my ($r, $x) = @$_;
        my $l = $k->{rooms}{$r} || 0;
        if (!$l) { $put->(6, $x, '  i....i  ', 'dim') }
        else { my ($col, @a) = @{ $YARD{$r}[$l - 1] }; $put->(7 - @a + $_, $x, $a[$_], $col, 0, 1) for 0 .. $#a }
        if ($r eq $pick) { my $n = $ROOM{$r}[0]; my $at = min($W - length $n, max(0, $x + 5 - int(length($n) / 2))); $put->(0, $at, $n, 'yellow', 1) }
    }
    if ($lit) { for my $y (1 .. 6) { for my $x (0 .. $W - 2) { $c[$y][$x] = ['[', 'f4', 1], $c[$y][$x + 1] = [']', 'f4', 1] if $c[$y][$x][0] eq '[' && $c[$y][$x + 1][0] eq ']' } } }
    my ($wc, $wall, $gate) = @{ $WALLS[ $k->{rooms}{walls} || 0 ] };
    for my $i (0 .. 2) {
        $put->(7 + $i, 0, substr($wall->[$i] x 7, 0, $W), $pick eq 'walls' ? 'yellow' : $wc);
        @{ $c[7 + $i] }[26 .. 39] = map { [' ', 'white', 0] } 1 .. 14;
        $put->(7 + $i, 26, $gate->[$i], $pick eq 'walls' ? 'yellow' : $wc, 0, ($k->{rooms}{walls} || 0) > 2);
    }
    if ($won) {    # the First Fire: never the same twice
        my @f = (pick('\  (  ', '\   ) '), pick(' * ', ' ^ ', '(^)', ')*('), pick('  )  /', ' (   /'));
        $put->(0, 23, '. -', 'f2'); $put->(0, 27, $f[0], 'f3'); $put->(0, 32, $f[1], 'f5', 1); $put->(0, 36, $f[2], 'f3'); $put->(0, 43, '- .', 'f2') if $pick ne 'hall';
        $put->(8, 25, pick('*', '^'), 'f3', 1); $put->(8, 40, pick('*', '^'), 'f3', 1);
    }
    my ($R, $C) = $ui->size;
    my $x0 = int(($C - $W) / 2);
    for my $y (0 .. $VIEW - 1) {    # one put for each run of a colour
        my $x = 0;
        while ($x < $W) {
            my ($t, $col, $f) = @{ $c[$y][$x] };
            my $n = $x + 1;
            while ($n < $W && $c[$y][$n][1] eq $col && $c[$y][$n][2] == $f) { $t .= $c[$y][$n++][0] }
            $ui->put($y0 + $y, $x0 + $x, $t, $col, $f);
            $x = $n;
        }
    }
}
# After the ending: once a day the fire at home gives its blessing.
sub first_fire ($g) {
    my ($h, $S) = ($g->h, $g->{S});
    my @w = map { "the $WARDEN{$_}{boon}[1]" } sort keys %{ $h->{embers} };
    my @l = ([pick('It burns without wood, and has not once asked for any.', 'Six colours, if you look long enough. You look long enough.', 'Somebody has left a chair here, and a cup. The cup is warm.', 'Below, in the dark, one window answers it. Then another.'), 'orange'], '',
        'In it are ' . join(', ', @w[0 .. $#w - 1]) . " and $w[-1].");
    if (($h->{hold}{fire} || 0) < $S->{day}) { $h->{hold}{fire} = $S->{day}; $h->{bless} = max($h->{bless}, 0, 5); my $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)}; party_rest($h); push @l, '', ['You and all who follow you are healed, and blessed for five days (+8% power, +3% dodge).', 'ice'] }
    else { push @l, '', ['It has warmed you once today. Come back tomorrow.', 'grey'] }
    $g->ui->say('The First Fire', \@l);
}
sub hold_menu ($g) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my $k = $h->{hold} or return;
    my $cur = 0;
    $g->war_state;
    while (1) {
        $g->_raid_here if $S->{raid};
        $g->siege_due if defined $S->{siege};
        while (my $n = shift @{ $S->{news} || [] }) { $ui->say($n->[0], [@$n[1 .. $#$n]]) }
        my (undef, $one, $many) = calling($h);
        $many //= 'followers';
        my $lib = $k->{exp};
        my $brew = join ', ', map { "$k->{brew}{$_} $CONSUM{$_}[0]" } grep { $k->{brew}{$_} } sort keys %{ $k->{brew} || {} };
        my @m = (['Rest until morning', 'rest', 'Your own bed. Heals everyone with you.'], ["Empty the coffer ($k->{coffer} gold)", 'coffer', 'Income ' . hold_income($h) . ' gold a day.'], ['Improve the hold', 'rooms', map { sprintf '%s %d', $ROOM{$_}[0], $k->{rooms}{$_} || 0 } @ROOMS]);
        push @m, [sprintf('Raise an army (%d)', army_size($k->{army}) + army_size($h->{army})), 'army', 'Build dwellings, hire soldiers of your people and craft, and buy a first-aid tent or a bolt-thrower.'];
        push @m, [sprintf('March or stay (%d with you, %d here)', army_size($h->{army}), army_size($k->{army})), 'march', 'Choose who marches with you against war hosts (X on the map). The rest guard the hold.'] if army_size($k->{army}) + army_size($h->{army});
        push @m, ["Garrison ($k->{garrison} $many)", 'garrison', 'Defence ' . hold_defence($h) . '. Raids so far: ' . $k->{raids}, "The next will be about " . (40 + 6 * $k->{raids}) . '.'] if $h->{ret};
        push @m, [$lib ? $lib->{ready} ? 'Greet your expedition' : "Expedition: back on day $lib->{back}" : 'Send an expedition', 'exp', 'Followers sent abroad come back with gold, maps or treasure. Mostly.'] if $h->{ret};
        push @m, ["Collect draughts ($brew)", 'brew', 'Fresh from the garden.'] if $brew;
        push @m, ['Sit by the First Fire', 'fire', 'It came here by itself the night the Unlit King fell. Once a day it heals and blesses you.'] if $h->{won};
        push @m, ['Smithy: temper gear', 'temper', 'Up to +' . temper_max($h) . ' with your smithy.'], ['Stash (' . plural(scalar @{ $k->{stash} }, 'item') . ', ' . ($k->{gold} || 0) . ' gold)', 'stash', 'Put away gold and gear, or take it out.'], ['Look over your gear', 'gear', ''], ['Leave', 'leave', ''];
        $ui->clear;
        my ($i) = $ui->menu(title => hold_name($k) . "   Day $S->{day}   Gold $h->{gold}   Health $h->{hp}/" . derive($h)->{hp}, cur => $cur, scene => [$VIEW, sub ($y, $c) { $g->hold_view($y) }], live => $h->{won} ? 260 : 0,
            items => [map { my ($t, undef, @d) = @$_; { t => $t, d => \@d } } @m]);
        last unless defined $i;
        $cur = $i;
        my $a = $m[$i][1];
        last if $a eq 'leave';
        if ($a eq 'rest') { $g->pass($S->{hour} < 7 ? 7 - $S->{hour} : 31 - $S->{hour}, 0); party_rest($h); my $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)}; $g->log("You sleep in your own bed at $k->{name}.", 'lime'); $g->store }
        elsif ($a eq 'coffer') { $h->{gold} += $k->{coffer}; $k->{coffer} = 0 }
        elsif ($a eq 'rooms') { $g->_rooms($k) } elsif ($a eq 'temper') { $g->temper(temper_max($h)) } elsif ($a eq 'gear') { $g->inventory } elsif ($a eq 'stash') { $g->_stash($k) }
        elsif ($a eq 'brew') { add_con($h, $_, $k->{brew}{$_}) for keys %{ $k->{brew} }; $k->{brew} = {} }
        elsif ($a eq 'garrison') {
            my ($j) = $ui->menu(title => 'Garrison', text => "$h->{ret}{n} with you, $k->{garrison} here.", items => [{ t => 'Post one here', off => $h->{ret}{n} < 1 }, { t => 'Post half of yours', off => $h->{ret}{n} < 2 }, { t => 'Call them all to march', off => $k->{garrison} < 1 }]);
            next unless defined $j;
            my $n = $j == 0 ? 1 : $j == 1 ? int($h->{ret}{n} / 2) : -$k->{garrison};
            $k->{garrison} += $n; $h->{ret}{n} -= $n;
        }
        elsif ($a eq 'exp') { $g->_expedition($k) }
        elsif ($a eq 'army') { $g->barracks }
        elsif ($a eq 'march') { $g->march }
        elsif ($a eq 'fire') { $g->first_fire }
    }
    $g->store;
}
sub _rooms ($g, $k) {
    my ($h, $ui) = ($g->h, $g->ui);
    my $cur = 0;
    while (1) {
        $ui->clear;
        my ($i) = $ui->menu(title => "Improve $k->{name}   Gold $h->{gold}", cur => $cur, scene => [$VIEW, sub ($y, $c) { $g->hold_view($y, $ROOMS[$c]) }], live => $h->{won} ? 260 : 0, items => [map { my $l = $k->{rooms}{$_} || 0; { t => sprintf('%-15s level %d  %6s', $ROOM{$_}[0], $l, $l >= 3 ? 'done' : room_cost($k, $_)), off => $l >= 3, d => [[$ROOM{$_}[0], 'yellow'], $ROOM{$_}[1], 'Three levels at most.'] } } @ROOMS]);
        return unless defined $i;
        $cur = $i;
        $k->{rooms}{ $ROOMS[$i] }++ if $g->_pay(room_cost($k, $ROOMS[$i]));
    }
}
sub _stash ($g, $k) {    # gold and gear kept at home, safe from raiders and from dying on the road
    my ($h, $ui) = ($g->h, $g->ui);
    my $cur = 0;
    while (1) {
        my $sg = $k->{gold} || 0;
        my $row = sub ($verb, $it) { { t => "$verb " . item_name($it), c => $RARITY[ $it->{r} ][1], d => sub { [$g->item_page($it)] } } };
        my $safe = ['Gold in the stash is safe. Raiders only find the coffer, and dying only costs you gold you carry.', 'tan'];
        my @r = ({ t => 'Put gold in', off => $h->{gold} < 1, c => 'yellow', d => ["You carry $h->{gold}.", "In the stash: $sg.", '', $safe] },
            { t => 'Take gold out', off => $sg < 1, c => 'yellow', d => ["In the stash: $sg.", "You carry $h->{gold}.", '', $safe] },
            (map { $row->('take ', $_) } @{ $k->{stash} }), (map { $row->('store', $_) } @{ $h->{pack} }));
        $ui->clear;
        my ($i) = $ui->menu(title => "Stash   Gold here $sg, carried $h->{gold}", nonum => 1, cur => $cur, items => \@r, help => 'Enter moves it. Take off worn gear to store it. Esc');
        return unless defined $i;
        $cur = $i;
        if ($i < 2) {
            my $have = $i ? $sg : $h->{gold};
            my $n = $ui->prompt($i ? 'Take gold out' : 'Put gold in', "How much, of $have? Enter alone moves it all.", '', 9);
            next unless defined $n;
            $n = length $n ? $n =~ /^\d+$/ ? min($n, $have) : 0 : $have;
            $n = -$n if $i;
            $h->{gold} -= $n;
            $k->{gold} = $sg + $n;
            next;
        }
        $i -= 2;
        my $n = @{ $k->{stash} };
        if ($i < $n) { if (@{ $h->{pack} } < 40) { push @{ $h->{pack} }, splice @{ $k->{stash} }, $i, 1 } else { $ui->say('Pack', 'Your pack is full.') } }
        else { push @{ $k->{stash} }, splice @{ $h->{pack} }, $i - $n, 1 }
    }
}
sub _expedition ($g, $k) {
    my ($h, $S, $ui) = ($g->h, $g->{S}, $g->ui);
    my (undef, $one, $many) = calling($h);
    if (my $e = $k->{exp}) {
        return $ui->say('Expedition', "$e->{n} of your $many are away until day $e->{back}.") unless $e->{ready};
        my $r = expedition_result($h, $e);
        $k->{exp} = undef;
        my $home = $e->{n} - $r->{lost};
        $k->{garrison} += $home;
        $h->{ret}{xp} += 3;
        my @l = ($home ? plural($home, $one, $many) . ' came back' . ($r->{lost} ? ", $r->{lost} did not." : ', every one of them.') : 'Nobody came back. A boot did.');
        if ($r->{gold}) { $h->{gold} += $r->{gold}; push @l, ["$r->{gold} gold.", 'yellow'] }
        if ($r->{con}) { add_con($h, 'heal2', $r->{con}); push @l, [plural($r->{con}, $CONSUM{heal2}[0], 'draughts') . '.', 'lime'] }
        for (1 .. $r->{scout} || 0) { my $s = $g->reveal_site; push @l, ["They found $s->{n}.", 'pink'] if $s }
        push @l, map { [item_name($_), $RARITY[ $_->{r} ][1]] } @{ $r->{items} };
        $ui->say('The expedition returns', \@l);
        $g->loot($_) for @{ $r->{items} };
        return;
    }
    my $max = $k->{garrison} + $h->{ret}{n};
    return $ui->say('Expedition', "You have no $many to send.") if $max < 2;
    my ($i) = $ui->menu(title => 'Send an expedition', items => [map { { t => sprintf('%-24s %d days', @$_[0, 1]), d => [[$_->[0], 'yellow'], "Brings back: $_->[3].", "$_->[1] days. Each traveller runs a risk of about " . int($_->[2] / ret_rank($h->{ret})->[2]) . '%.'] } } @EXPED]);
    return unless defined $i;
    my @n = grep { $_ <= $max } 2, 4, 6, 8, 12;
    my ($j) = $ui->menu(title => 'How many?', items => [map { { t => "Send $_" } } @n]);
    return unless defined $j;
    my $n = $n[$j];
    my $fromg = min($n, $k->{garrison});
    $k->{garrison} -= $fromg; $h->{ret}{n} -= $n - $fromg;
    $k->{exp} = { i => $i, n => $n, back => $S->{day} + $EXPED[$i][1] };
    $g->log("$n $many set out: " . lc($EXPED[$i][0]) . '.', 'orange');
}
1;
