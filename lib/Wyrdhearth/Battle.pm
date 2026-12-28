package Wyrdhearth::Battle;
# The turn-based fight engine. The screen calls act() once per player turn and prints log lines.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use POSIX qw(ceil);
use List::Util qw(max min first sum0);
use Wyrdhearth::Data;
use Wyrdhearth::Rules;

my %BAD = map { $_ => 1 } qw(poison burn bleed stun chill weak);

sub make_foe ($t, $lv, %o) {    # $t: a row of %MONSTER
    my ($n, $hm, $dm, $fam, $sp) = @$t;
    my $p = $o{boss} ? ['', 1, 1] : pick(@PREFIX);
    my $f = { n => $p->[0] . $n, lv => $lv, fam => $fam, sp => $sp, st => {}, boss => $o{boss} || 0 };
    my $e = !$o{boss} && !$o{plain} && $lv > 2 && chance(7);
    if ($e) { $f->{n} = "champion $n"; $f->{elite} = 1; $hm *= 1.6; $dm *= 1.25 }
    if ($o{boss}) { $hm *= 1 + $o{boss}; $dm *= 1 + .06 * $o{boss} }
    my ($hm0, $dm0) = ($hm, $dm);
    my $late = 1 + .10 * max(0, $lv - 7);    # foes keep pace with magic gear and followers
    if (!$o{boss}) { $hm *= 1 + .015 * max(0, $lv - 9); $dm *= 1 + .015 * max(0, $lv - 9) }    # and with skilled followers
    $f->{hp} = $f->{mhp} = max(4, int((12 + 8.5 * $lv) * $late * $hm * $p->[1] * (.92 + rand .16)));
    $f->{dmg} = (3.2 + 2.0 * $lv) * $late * $dm * $p->[2];
    ($hm, $dm) = ($hm0, $dm0);    # tougher, but worth the same
    $f->{xp} = int((5 + 3 * $lv) * ($e ? 2 : $o{boss} ? 1.5 + 1.5 * $o{boss} : 1) * ($hm + $dm) / 2 / ($o{boss} ? 1.6 : 1));
    $f->{gold} = int((2 + 1.5 * $lv) * $HAUL{$fam}{gold} * (.5 + rand) * ($e ? 3 : $o{boss} ? 5 : 1));
    return $f;
}
sub random_foes ($biome, $lv, $n) {
    my $pool = $MONSTER{$biome} || $MONSTER{meadow};
    my $lead = pick(@$pool);
    return [map { make_foe(chance(60) ? $lead : pick(@$pool), max(1, $lv - ($n > 2)), plain => $_ > 1) } 1 .. $n];
}
# What the fallen leave behind: { shiny => [[name, gold]], items => [], brews => [keys] }
sub haul ($h, $foes) {
    my %r = (shiny => [], items => [], brews => []);
    my $luck = $h->{race} eq 'halfling' ? 25 : 0;
    my $gm = 1 + derive($h)->{gold} / 100;
    for my $f (@$foes) {
        my ($t, $lv) = ($HAUL{ $f->{fam} }, $f->{lv});
        if ($f->{elite} || $f->{boss}) { push @{ $r{items} }, make_item($lv, max(2, roll_rarity($lv, $luck + 30)), hero => $h) }
        elsif (chance($t->{gear} * (1 + $luck / 100))) { push @{ $r{items} }, make_item($lv, min(4, roll_rarity($lv, $luck)), hero => $h, slot => pick(@{ $t->{slots} })) }
        push @{ $r{shiny} }, [pick(@{ $t->{things} }), max(1, int((3 + 1.3 * $lv) * (.6 + rand .9) * $gm))] if chance($t->{shiny});
        if (chance($t->{brew})) { my $c = pick(@{ $t->{brews} }); $c = 'heal' if $c eq 'band' && !has_party($h); push @{ $r{brews} }, $c eq 'heal' ? $lv > 12 ? 'heal3' : $lv > 6 ? 'heal2' : 'heal1' : $c }
    }
    return \%r;
}
sub group_size ($h, $lv) {
    my $n = weighted({ 1 => 40, 2 => $lv < 2 ? 12 : 38, 3 => $lv < 4 ? 0 : 18, 4 => $lv < 8 ? 0 : 6 });
    $n++ if $n < 4 && $h->{ret} && $h->{ret}{n} >= 4 && chance(55);
    return $n;
}
sub make_warden ($key, $lv) {
    my $w = $WARDEN{$key};
    my $f = make_foe([$w->{n}, 1.3, 1, $w->{fam}, $w->{sp}], $lv, boss => $key eq 'king' ? 3.9 : 3);
    $f->{warden} = $key;
    return $f;
}

# What a band looks like from a distance: (text, danger word, colour)
sub size_up ($h, $foes) {
    my @up = grep { $_->{hp} > 0 } @$foes or return ('nothing', 'easy', 'lime');
    my (%n, @names);
    for (@up) { push @names, $_->{n} unless $n{ $_->{n} }++ }
    my $t = @up > 1 && @names > 1 ? scalar(@up) . " foes: $names[0] and others" : @up > 1 ? scalar(@up) . " x $names[0]" : $names[0];
    my $lv = max map { $_->{lv} } @up;
    my $s = $lv - $h->{lvl} + (@up - 1) * ($h->{lvl} < 5 ? 1 : .7) + (grep({ $_->{elite} } @up) ? 1 : 0) + (grep({ $_->{boss} } @up) ? 3 : 0);
    $s -= 1 if $h->{ret} && $h->{ret}{n} > 3 && $h->{order} ne 'hold';
    $s -= .5 if pet_up($h);
    $s += 1 if $h->{hp} < derive($h)->{hp} * .5;
    my ($w, $c) = $s >= 3 ? ('DEADLY', 'red') : $s >= 2 ? ('hard', 'orange') : $s >= 1 ? ('risky', 'yellow') : $s > -2 ? ('fair', 'white') : ('easy', 'lime');
    return ("$t, lv $lv", $w, $c);
}
sub new ($class, $h, $foes, %o) {
    my $bt = bless { h => $h, d => derive($h), foes => $foes, st => {}, log => [], round => 0, ward => 0, lost => 0, %o }, $class;
    my $r = $h->{ret};
    if ($r && $r->{n} > 0 && $h->{order} ne 'hold' && !$o{alone}) {
        my ($hp, $dm) = ret_unit($h);
        $bt->{al} = { n => $r->{n}, start => $r->{n}, each => $hp, pool => $hp * $r->{n}, dmg => $dm, style => $CLASS{ $h->{cls} }{style}, sk => { map { $_->[7] => { n => $_->[1], v => skill_val($r, 'ret', $_->[0]), el => $_->[8], verb => $_->[9] } } grep { skill_val($r, 'ret', $_->[0]) } @{ skill_list($h, 'ret') } } };
    }
    if (!$o{alone} && (my $p = pet_up($h))) { $bt->{pet} = $p; $bt->{pmax} = pet_max($h); $p->{hp} = min($p->{hp}, $bt->{pmax}) }
    if ($o{open} && opens_far($h)) {
        for (@$foes) { $_->{far} = 1 if chance(50) }
        $bt->say('Some of them are still out of reach. You are not.') if grep { $_->{far} } @$foes;
    }
    if ($o{ambush}) { $_->{st}{stun} = [1, 0] for @$foes; $bt->say('You strike before they know you are there!') }
    return $bt;
}
sub say ($bt, $t) { push @{ $bt->{log} }, ucfirst $t }
sub living ($bt) { grep { $_->{hp} > 0 } @{ $bt->{foes} } }
sub over ($bt) { $bt->{h}{hp} <= 0 ? 'dead' : $bt->{fled} ? 'fled' : $bt->living ? '' : 'won' }
sub _the ($f) { $f->{boss} ? $f->{n} : "the $f->{n}" }

sub _status ($bt, $f, $fx, $pow) {    # put a status on a foe
    my ($s, $p, $t) = @$fx;
    my $sturdy = $f->{boss} && $s =~ /stun|chill/;
    return if !chance($sturdy ? $p / 2 : $p) || ($s eq 'poison' && $f->{fam} =~ /undead|construct|spirit/);
    return if $s eq 'stun' && ($f->{steady} || 0) > 0;
    $f->{st}{$s} = [$t, $pow];
    $f->{steady} = 3 if $s eq 'stun';
    $bt->say(_the($f) . ' ' . { poison => 'is poisoned', burn => 'catches fire', bleed => 'is bleeding', stun => 'is stunned', chill => 'is slowed', weak => 'is weakened' }->{$s} . '.');
}
sub _hurt_foe ($bt, $f, $dmg, $verb, $note = '') {
    $dmg = max(1, int($dmg + .5));
    $f->{hp} -= $dmg;
    $f->{flash} = $dmg;
    $bt->say("$verb " . _the($f) . " for $dmg$note.");
    if ($f->{hp} <= 0) { $f->{hp} = 0; $bt->say(_the($f) . ' ' . pick('falls', 'is destroyed', 'is no more', 'collapses') . '.') }
    return $dmg;
}
sub _element ($f, $el) {
    my $F = $FAMILY{ $f->{fam} };
    return (1.45, ' (weak!)') if ($F->{weak} || '') eq $el;
    return (.65, ' (resisted)') if ($F->{res} || '') eq $el || ($f->{sp} && $f->{sp}[1] eq $el && $el ne 'phys');
    return (1, '');
}
sub _strike ($bt, $f, $a, $verb) {    # the hero hits one foe; $a holds the effect keys of an ability
    my ($h, $d) = ($bt->{h}, $bt->{d});
    my $el = $a->{el} || $d->{el};
    my ($m, $note) = _element($f, $el);
    if (chance(4)) { $bt->say("You miss " . _the($f) . '.'); return 0 }
    my $dmg = $d->{power} * ($a->{mul} // 1) * $m * (.87 + rand .26);
    $dmg *= 1.3 if $bt->{st}{might};
    $dmg *= .7 if $bt->{st}{weak};
    $dmg *= 1.25 if $h->{race} eq 'orc' && $h->{hp} < $d->{hp} / 2;
    $dmg *= 1 + $a->{exec} if $a->{exec} && $f->{hp} < $f->{mhp} * .35;
    if (chance($d->{crit})) { $dmg *= 1.75; $note = " - a critical hit$note" }
    $dmg = _hurt_foe($bt, $f, $dmg, $verb, $note);
    my $steal = $dmg * ($d->{leech} / 100 + ($a->{drain} || 0));
    $bt->_heal($steal) if $steal >= 1;
    return $dmg if $f->{hp} <= 0;
    _status($bt, $f, $a->{fx}, $d->{power} * .3) if $a->{fx};
    _status($bt, $f, ['burn', 12, 3], $d->{power} * .25) if $h->{race} eq 'emberkin';
    return $dmg;
}
sub _twin ($bt, $f) {    # the blade in the off hand follows; if the foe is down it finds another
    my $d = $bt->{d};
    return unless $d->{twin};
    ($f) = $bt->living if $f->{hp} <= 0;
    _strike($bt, $f, { mul => $d->{twin} / $d->{power}, el => $d->{twel} }, 'Your off hand hits') if $f;
}
sub _heal ($bt, $n) { my $h = $bt->{h}; my $o = $h->{hp}; $h->{hp} = min($bt->{d}{hp}, int($h->{hp} + $n)); $h->{hp} - $o }

# One player action, then everyone else. action: attack|skill|item|defend|flee
# Returns '' if the action was impossible (no turn is spent), else 1.
sub act ($bt, $kind, %o) {
    my ($h, $d) = ($bt->{h}, $bt->{d});
    my @alive = $bt->living;
    my $f = $o{target} && $o{target}{hp} > 0 ? $o{target} : $alive[0];
    delete $_->{flash} for @{ $bt->{foes} };
    if ($kind eq 'attack') { _strike($bt, $f, {}, 'You hit'); $bt->_twin($f) }
    elsif ($kind eq 'skill') {
        my (undef, $n, $cost, $t, $a) = @{ $o{ab} };
        return '' if $h->{fp} < $cost;
        $h->{fp} -= $cost;
        $bt->say("$n!");
        if ($a->{heal}) { my $g = $bt->_heal($d->{hp} * $a->{heal}); $bt->say("You recover $g health.") }
        if ($a->{boon}) {
            my $k = $a->{boon};
            $h->{boon}{$k} = $BOON{$k}{h};
            $bt->{d} = $d = derive($h);
            $bt->say("It will hold for $BOON{$k}{h} hours: " . boon_text($h, $k) . '.');
        }
        if ($a->{self}) {
            my ($s, $turns) = @{ $a->{self} };
            $bt->{ward} = int($d->{hp} * .22 + $d->{power} * .5) if $s eq 'ward';
            $bt->{st}{$s} = [$turns + 1, int($d->{hp} * .07) + 1];
            $bt->say(self_text($o{ab}) . '.');
        }
        if ($a->{mul}) { _strike($bt, $_, $a, 'It hits') for $t eq 'all' ? @alive : $f; $bt->_twin($f) if $t eq 'one' }
    }
    elsif ($kind eq 'item') {
        my $k = $o{con};
        my ($n, $what, $pow) = @{ $CONSUM{$k} };
        return '' if !$h->{con}{$k} || $what =~ /camp|recall|mend/;
        add_con($h, $k, -1);
        if ($what eq 'heal') { my $g = $bt->_heal($d->{hp} * $pow); $bt->say("You drink the $n and recover $g health.") }
        elsif ($what eq 'focus') { $h->{fp} = min($d->{fp}, int($h->{fp} + $d->{fp} * $pow)); $bt->say("Your mind clears.") }
        elsif ($what eq 'cure') { delete $bt->{st}{$_} for keys %BAD; $bt->say('The ills leave you.') }
        elsif ($what eq 'bomb') { $bt->say('The firebomb bursts!'); for (@alive) { my ($m) = _element($_, 'fire'); _hurt_foe($bt, $_, (14 + 5 * $h->{lvl}) * $m, 'Flame scorches'); _status($bt, $_, ['burn', 50, 3], 3 + $h->{lvl}) if $_->{hp} > 0 } }
    }
    elsif ($kind eq 'defend') { $bt->{st}{brace} = [1, 0]; $h->{fp} = min($d->{fp}, $h->{fp} + 2 + int($d->{fp} * .08)); $bt->say('You brace and gather your focus.') }
    elsif ($kind eq 'flee') {
        my $boss = grep { $_->{boss} } @alive;
        if (chance(clamp(45 + mod($d->{agi}) * 6 + ($bt->{st}{evade} ? 25 : 0) - ($boss ? 20 : 0) + 12 * ($bt->{tries}++ || 0), 10, 95))) {
            $bt->{fled} = 1; $bt->say('You get away!'); return 1;
        }
        $bt->say('You cannot break away!');
    }
    if ($bt->{st}{haste} && !$bt->{second} && $bt->living) { $bt->{second} = 1; $bt->say('You are fast enough to act again.'); return 1 }
    $bt->{second} = 0;
    $bt->_pet if $bt->living;
    $bt->_allies if $bt->living;
    $bt->_foes if $bt->living;
    $bt->_upkeep;
    return 1;
}
# One shot or spell from across the map, before the fight is joined. Nobody answers it.
sub volley ($bt, $ab = undef, $mul = 1) {
    my @l = $bt->living or return;
    if (!$ab) { _strike($bt, $l[0], { mul => $mul }, 'Your shot hits'); return }    # $mul: distance blunts spells as well
    $bt->{h}{fp} -= $ab->[2];
    $bt->say("$ab->[1]!");
    _strike($bt, $_, { %{ $ab->[4] }, mul => $ab->[4]{mul} * $mul }, 'It hits') for $ab->[3] eq 'all' ? @l : $l[0];
}
sub _pet ($bt) {
    my $p = $bt->{pet};
    my $h = $bt->{h};
    return if !$p || $p->{hp} <= 0 || $h->{hp} <= 0;
    my $k = $PET{ $p->{k} };
    my $sk = sub ($n) { skill_val($p, 'pet', $n) };
    if (my $c = $sk->('growl')) {
        my ($t) = sort { $b->{dmg} <=> $a->{dmg} } grep { !$_->{st}{weak} } $bt->living;
        if ($t && chance($c)) { $bt->say("$p->{n} " . ($k->{art} eq 'bird' ? 'screeches.' : $k->{art} eq 'cat' ? 'hisses.' : 'growls.')); _status($bt, $t, ['weak', 100, 2], 0) }
    }
    my $f = (sort { $a->{hp} <=> $b->{hp} } $bt->living)[0];
    my $dmg = pet_dmg($h) * (.85 + rand .3);
    my $verb = "$p->{n} $k->{verb}";
    if ($k->{pounce} && !$bt->{pounced}++) { $dmg *= 2; $verb = "$p->{n} pounces on" }
    if ($sk->('throat') && $f->{hp} < $f->{mhp} / 3) { $dmg *= 1 + $sk->('throat') / 100; $verb = "$p->{n} goes for the throat of" }
    $dmg = _hurt_foe($bt, $f, $dmg, $verb);
    if ($k->{mend} && $h->{hp} < $bt->{d}{hp}) { my $g = $bt->_heal($dmg * $k->{mend}); $bt->say("You feel $g health returning.") if $g }
    _status($bt, $f, $k->{fx}, pet_dmg($h) * .5) if $k->{fx} && $f->{hp} > 0;
    _status($bt, $f, ['bleed', $sk->('slash'), 3], pet_dmg($h) * .6) if $sk->('slash') && $f->{hp} > 0;
    _status($bt, $f, ['stun', $sk->('knock'), 1], 0) if $sk->('knock') && $f->{hp} > 0;
}
sub _allies ($bt) {
    my $al = $bt->{al} or return;
    my ($h, $d) = ($bt->{h}, $bt->{d});
    return if $al->{n} <= 0 || $h->{hp} <= 0;
    my (undef, $one, $many) = calling($h);
    my $who = $al->{n} == 1 ? "Your $one" : "Your $many";
    my $s = $al->{n} == 1 ? 's' : '';
    my $guarding = $h->{order} eq 'guard';
    my $dmg = $al->{dmg} * $al->{n} * (.85 + rand .3) * ($guarding ? .4 : 1);
    my %v = map { $_ => $al->{sk}{$_}{v} } keys %{ $al->{sk} };
    if ($v{prayer} && $h->{hp} < $d->{hp}) { my $g = $bt->_heal($d->{hp} * $v{prayer} / 100 + 1); (my $w = $al->{sk}{prayer}{verb}) =~ s/^(\w+)/$1$s/; $bt->say("$who $w: you recover $g health.") if $g }
    my $cast = sub ($k, @t) {
        my ($x, $verb) = ($al->{sk}{$k}, $al->{sk}{$k}{verb});
        $verb =~ s/^(\w+)/$1s/ if $s;
        for (@t) { my ($m, $note) = $x->{el} eq 'phys' ? (1, '') : _element($_, $x->{el}); _hurt_foe($bt, $_, $dmg * $m * $x->{v} / 100, "$who $verb", $note) }
    };
    $cast->('opening', $bt->living) if !$al->{opened}++ && $v{opening};
    $cast->('burst', $bt->living) if $v{burst} && chance(25);
    my ($big, $small) = (sort { $b->{hp} <=> $a->{hp} } $bt->living)[0, -1];
    $cast->('bolt', $big) if $big && $v{bolt} && chance(25);
    _status($bt, $small, ['chill', $v{slow}, 2], 0) if $v{slow} && $small && $small->{hp} > 0;
    _status($bt, $small, ['stun', $v{stun}, 1], 0) if $v{stun} && $small && $small->{hp} > 0;
    if ($big && $big->{hp} > 0) {
        _status($bt, $big, ['weak', $v{weak}, 2], 0) if $v{weak} && !$big->{st}{weak};
        _status($bt, $big, ['poison', $v{poison}, 3], $dmg * .2) if $v{poison} && !$big->{st}{poison};
    }
    return unless $bt->living;
    if ($al->{style} eq 'spell') {
        for ($bt->living) { _hurt_foe($bt, $_, $dmg * .6, "$who scorch" . ($s ? 'es' : '')) }
        return;
    }
    my $f = (sort { $a->{hp} <=> $b->{hp} } $bt->living)[0];
    _hurt_foe($bt, $f, $dmg, "$who strike$s");
    if ($al->{style} eq 'choir' && $h->{hp} < $d->{hp}) { my $g = $bt->_heal($d->{hp} * .012 * $al->{n} + 1); $bt->say("$who mend$s you for $g.") if $g }
    return if $f->{hp} <= 0;
    _status($bt, $f, ['bleed', 25, 3], $al->{dmg} * 1.5) if $al->{style} eq 'ambush';
    _status($bt, $f, ['weak', 30, 2], 0) if $al->{style} eq 'hex';
    _status($bt, $f, ['burn', 20, 3], $al->{dmg} * 1.5) if $h->{race} eq 'emberkin';
}
sub _foes ($bt) {
    my ($h, $d) = ($bt->{h}, $bt->{d});
    # Bosses act twice a round.
    for my $f (map { $_->{boss} ? ($_, $_) : $_ } $bt->living) {
        return if $h->{hp} <= 0;
        next if $f->{hp} <= 0;
        if (delete $f->{far}) { $bt->say(_the($f) . ' closes the distance.'); next }
        if ($f->{st}{stun}) { $bt->say(_the($f) . ' cannot act.'); next }
        if ($f->{st}{chill} && chance($f->{boss} ? 15 : 35)) { $bt->say(_the($f) . ' is too slow to act.'); next }
        my $sp = $f->{sp} && chance($f->{boss} ? 38 : 25) ? $f->{sp} : undef;
        my $dmg = $f->{dmg} * (.85 + rand .3) * ($sp ? $sp->[2] : 1) * ($f->{st}{weak} ? .7 : 1);
        my $verb = $sp ? $sp->[0] : pick('hits', 'strikes', 'claws', 'batters');
        $verb = 'hits' if $verb eq 'claws' && $f->{fam} !~ /beast|fiend|dragon/;
        my $p = $bt->{pet};
        if ($p && $p->{hp} > 0 && chance($PET{ $p->{k} }{soak} + skill_val($p, 'pet', 'protect'))) {
            my $n = max(1, int($dmg * .7 + .5));
            $p->{hp} = max(0, $p->{hp} - $n);
            $bt->say(_the($f) . " $verb $p->{n} for $n." . ($p->{hp} ? '' : " $p->{n} is down!"));
            next;
        }
        my $al = $bt->{al};
        if ($al && $al->{n} > 0 && chance(min(80, $STYLE{ $al->{style} }{soak} * ($h->{order} eq 'guard' ? 1.6 : 1) + ($al->{sk}{cover} ? $al->{sk}{cover}{v} : 0)))) {
            my $was = $al->{n};
            if ($al->{sk}{evade} && chance($al->{sk}{evade}{v})) { my $m = (calling($h))[2]; $bt->say(_the($f) . " strikes at your $m and misses."); next }
            $al->{pool} = max(0, $al->{pool} - $dmg * ($h->{order} eq 'guard' ? .6 : .8) * (1 - ($al->{sk}{wall} ? $al->{sk}{wall}{v} : 0) / 100));
            $al->{n} = ceil($al->{pool} / $al->{each});
            my (undef, $one, $many) = calling($h);
            $bt->say(_the($f) . " $verb your $many" . ($was > $al->{n} ? '. ' . plural($was - $al->{n}, $one, $many) . ' down!' : '.'));
            next;
        }
        if ($al && $al->{n} > 0 && $al->{sk}{shield} && chance($al->{sk}{shield}{v})) { $bt->say("$al->{sk}{shield}{verb} " . _the($f) . '.'); next }
        if (chance($d->{dodge} + ($bt->{st}{evade} ? 30 : 0))) { $bt->say('You evade ' . _the($f) . '.'); next }
        my $el = $sp ? $sp->[1] : 'phys';
        my $arm = $d->{arm} * ($el eq 'phys' ? 1 : .5);
        $dmg *= 1 - $arm / ($arm + 20 + 6 * $f->{lv});
        $dmg *= 1 - $d->{ward} / 100 if $el ne 'phys';
        $dmg *= .67 if $bt->{st}{guard};
        $dmg *= .5 if $bt->{st}{brace};
        $dmg = max(1, int($dmg + .5));
        if ($bt->{ward} > 0 && $bt->{st}{ward}) {
            my $s = min($dmg, $bt->{ward});
            $bt->{ward} -= $s; $dmg -= $s;
            if ($dmg <= 0) { $bt->say('Your ward swallows the blow of ' . _the($f) . '.'); next }
        }
        $h->{hp} -= $dmg;
        $bt->{flash} = 1;
        $bt->say(_the($f) . " $verb you for $dmg.");
        $bt->{killer} = ($f->{boss} ? '' : $f->{n} =~ /^[aeiou]/ ? 'an ' : 'a ') . $f->{n} if $h->{hp} <= 0;
        if ($d->{thorn} && $h->{hp} > 0) { _hurt_foe($bt, $f, $d->{thorn}, 'Your thorns prick') }
        if ($sp && $sp->[3] && $h->{hp} > 0) {
            my ($s, $p, $t) = @{ $sp->[3] };
            next if ($s eq 'poison' && $h->{race} eq 'dwarf') || ($s eq 'burn' && $h->{race} eq 'emberkin') || ($s eq 'stun' && $bt->{steady});
            next unless chance($p);
            $bt->{st}{$s} = [$t + 1, max(1, $f->{dmg} * .16)];
            $bt->{steady} = 4 if $s eq 'stun';
            $bt->say('You are ' . { poison => 'poisoned', burn => 'burning', bleed => 'bleeding', stun => 'stunned', chill => 'chilled', weak => 'weakened' }->{$s} . '!');
        }
    }
}
sub _tick ($st) { for (keys %$st) { delete $st->{$_} if --$st->{$_}[0] <= 0 } }
sub _upkeep ($bt) {
    my ($h, $d) = ($bt->{h}, $bt->{d});
    $bt->{round}++;
    for my $f ($bt->living) {
        for my $s (qw(poison burn bleed)) {
            next unless $f->{st}{$s} && $f->{hp} > 0;
            _hurt_foe($bt, $f, $f->{st}{$s}[1], { poison => 'Poison eats', burn => 'Fire burns', bleed => 'Blood loss hurts' }->{$s});
        }
        $f->{steady}-- if $f->{steady};
        _tick($f->{st});
    }
    return if $h->{hp} <= 0;
    for my $s (qw(poison burn bleed)) {
        next unless $bt->{st}{$s} && $h->{hp} > 0;
        my $n = max(1, int $bt->{st}{$s}[1]);
        $h->{hp} -= $n;
        $bt->say(ucfirst($s) . " costs you $n health.");
        $bt->{killer} = { poison => 'poison', burn => 'fire', bleed => 'blood loss' }->{$s} if $h->{hp} <= 0;
    }
    if ($h->{hp} > 0) {
        $bt->_heal($d->{regen}) if $d->{regen};
        $bt->_heal($bt->{st}{regen}[1]) if $bt->{st}{regen};
        $h->{fp} = min($d->{fp}, $h->{fp} + 1 + int($d->{fp} / 40));
    }
    $bt->{steady}-- if $bt->{steady};
    _tick($bt->{st});
    $bt->{ward} = 0 unless $bt->{st}{ward};
}
# A stunned or badly chilled hero loses the turn. Returns true if the turn was lost.
sub skip_turn ($bt) {
    my $st = $bt->{st};
    if ($st->{stun}) { $bt->say('You are stunned and cannot act.') }
    elsif ($st->{chill} && chance(20)) { $bt->say('Your frozen limbs will not answer.') }
    else { return 0 }
    $bt->_pet; $bt->_allies if $bt->living; $bt->_foes if $bt->living; $bt->_upkeep;
    return 1;
}
# % of fallen followers who are only wounded, and halflings, who are luckier.
our ($WOUND, $WOUND_LUCKY) = (75, 85);
# Settle up after the fight: followers lost and gained, experience and gold.
sub finish ($bt) {
    my $h = $bt->{h};
    my %r = (xp => 0, gold => 0, lost => 0, hurt => 0, up => 0, raised => 0);
    if (my $al = $bt->{al}) {
        my $fell = $al->{start} - $al->{n};
        for (1 .. $fell) { $r{ chance($h->{race} eq 'halfling' ? $WOUND_LUCKY : $WOUND) ? 'hurt' : 'lost' }++ }
        if ($al->{sk}{medic}) { $r{upby} = $al->{sk}{medic}{n}; for (1 .. $r{hurt}) { if (chance($al->{sk}{medic}{v})) { $r{hurt}--; $r{up}++; $fell-- } } }
        $h->{ret}{n} -= $fell;
        $h->{ret}{hurt} = ($h->{ret}{hurt} || 0) + $r{hurt} if $r{hurt};
        $h->{ret}{xp}++ if $bt->over eq 'won';
    }
    if (my $p = $bt->{pet}) {
        if ($p->{hp} > 0) {
            if ($bt->over eq 'won') {
                $p->{bond}++;
                if (my $c = skill_val($p, 'pet', 'lick')) { pet_mend($h, $c / 100); $bt->_heal($bt->{d}{hp} * $c / 100) }
            }
        }
        elsif ($h->{hard}) { $r{petlost} = $p->{n}; $h->{pet} = undef }
        else { $r{petdown} = $p->{n}; $p->{down} = 1 }
    }
    if ($bt->over eq 'won') {
        my $g = 1 + derive($h)->{gold} / 100;
        for my $f (@{ $bt->{foes} }) {
            my $gap = $h->{lvl} - $f->{lv};
            $r{xp} += $f->{xp} * ($gap > 3 ? max(.2, 1 - .15 * ($gap - 3)) : 1);
            $r{gold} += $f->{gold};
            $r{raised}++ if $h->{ret} && $h->{cls} eq 'necromancer' && $f->{fam} !~ /construct|spirit|plant/ && chance(30);
        }
        $r{$_} = int $r{$_} for qw(xp);
        $r{gold} = int($r{gold} * $g);
        $r{raised} = join_retinue($h, $r{raised}) if $r{raised};
        $h->{gold} += $r{gold};
        $h->{kills} += @{ $bt->{foes} };
    }
    return \%r;
}
# A simple player used by the tests and the balance tool.
sub autoplay ($bt) {
    my $h = $bt->{h};
    while (!$bt->over) {
        return 'stall' if $bt->{round} > 200;
        next if $bt->skip_turn;
        my $d = $bt->{d};
        my @l = $bt->living;
        my $low = $h->{hp} < $d->{hp} * .38;
        my @ab = grep { $_->[2] <= $h->{fp} } abilities($h);
        my $heal = first { $_->[4]{heal} } @ab;
        if ($low && $heal) { $bt->act('skill', ab => $heal); next }
        my $pot = $low && first { $h->{con}{$_} } qw(heal3 heal2 heal1);
        if ($pot) { $bt->act('item', con => $pot); next }
        my @buff = grep { $_->[4]{boon} ? !$h->{boon}{ $_->[4]{boon} } : $_->[4]{self} && !$_->[4]{mul} && !$bt->{st}{ $_->[4]{self}[0] } } @ab;
        if (@buff && $bt->{round} < 3 && (@l > 2 || $l[0]{boss}) && !$low) { $bt->act('skill', ab => $buff[-1]); next }
        my ($best, $bs) = (undef, 1);
        for (@ab) { my $m = ($_->[4]{mul} || 0) * ($_->[3] eq 'all' ? @l : 1); ($best, $bs) = ($_, $m) if $m > $bs }
        my $t = (sort { $a->{hp} <=> $b->{hp} } @l)[0];
        $best ? $bt->act('skill', ab => $best, target => $t) : $bt->act('attack', target => $t);
    }
    return $bt->over;
}
1;
