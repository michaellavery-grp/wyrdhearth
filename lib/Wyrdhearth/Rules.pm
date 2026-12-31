package Wyrdhearth::Rules;
# Characters, levels, items, loot, followers and holds. No screen code.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use POSIX qw(floor ceil);
use List::Util qw(sum0 max min shuffle first);
use Exporter 'import';
use Wyrdhearth::Data;
use Wyrdhearth::Realm;

our $MAX_LEVEL = 20;
our $PET_LEVEL = 3;
our ($GARB_LEVEL, $CALLING_LEVEL, $RELIC_LEVEL, $HOLD_LEVEL) = (8, 9, 10, 15);

our @EXPORT = qw(land_due guild_rank guild_due guild_title new_pet pet_up pet_max pet_dmg pet_bond pet_rest pet_mend pet_ails ret_mend party_rest best_slot off_hand casts find_chance tinker_chance force_chance lasting boon_cast boon_tick boon_text self_text ret_tier skill_from skill_tidy skill_of skill_list skill_level skill_free skill_slots skill_val skill_text skill_learn skill_set band_size has_party pet_title roll_pet pet_price $PET_LEVEL $MAX_LEVEL $GARB_LEVEL $CALLING_LEVEL $RELIC_LEVEL $HOLD_LEVEL
    roll pick chance clamp weighted reseed mod roll_attrs new_hero derive xp_need gain_xp raise_attr abilities
    make_item roll_rarity item_name item_lines item_value sell_price can_use equip unequip make_relic make_garb
    make_unique temper_cost temper_max calling calling_cap muster ret_rank ret_unit join_retinue wages add_con rnd_name
    check hold_defence hold_income hold_cost hold_name raid_strength room_cost expedition_result
    kindred is_upgrade item_score item_gain item_mark reach opens_far far_skills mending random_unique shop_stock score plural);

# ------------------------------------------------------------ dice
sub roll ($n, $s) { my $t = 0; $t += 1 + int rand $s for 1 .. $n; $t }
sub pick (@l) { $l[rand @l] }
sub chance ($p) { rand(100) < $p }
sub clamp ($v, $lo, $hi) { $v < $lo ? $lo : $v > $hi ? $hi : $v }
sub plural ($n, $one, $many = "${one}s") { "$n " . ($n == 1 ? $one : $many) }
sub weighted ($w) {    # { key => weight }
    my @k = sort keys %$w;
    my $r = rand sum0 @$w{@k};
    for (@k) { return $_ if ($r -= $w->{$_}) < 0 }
    $k[-1];
}
# Seed perl's generator from the kernel's entropy pool.
sub reseed () {
    if (open my $f, '<:raw', '/dev/urandom') {
        if ((read($f, my $b, 4) || 0) == 4) { my $s = unpack 'L', $b; srand $s; return $s }
    }
    srand;
}
my @S1 = qw(Al Bran Cor Dun Eil Fen Gar Hal Is Jor Kes Lor Mor Nim Os Per Quil Ro Syl Tor Ul Var Wen Yr Zan Ash Bel Thes Ori);
my @S2 = qw(a e i o u ae ia o a e);
my @S3 = qw(dric nor wyn th ric mar la ndra ssa rik gar mund win dor lin s ra vek bert na);
my @T1 = qw(Amber Black Cold Dun Elder Fallow Gallows Hollow Iron Kings Lantern Mill Old Raven Salt Thorn Wolf Ember Crow Bell);
my @T2 = qw(ford wick stead bridge haven mere field gate ham market cross fell watch well hearth);
sub rnd_name ($kind = 'hero') { $kind eq 'town' ? pick(@T1) . pick(@T2) : pick(@S1) . pick(@S2) . pick(@S3) }

# ------------------------------------------------------------ heroes
sub mod ($v) { floor(($v - 10) / 2) }
sub roll_attrs () {    # 4d6, drop the lowest, for each attribute
    return { map { my @d = sort { $a <=> $b } map { roll(1, 6) } 1 .. 4; $_ => $d[1] + $d[2] + $d[3] } @ATTR };
}
sub new_hero (%o) {
    my $c = $CLASS{ $o{cls} };
    my $h = {
        name => $o{name}, race => $o{race}, cls => $o{cls}, hard => $o{hard} ? 1 : 0, lvl => 1, xp => 0, gold => 40,
        attr => { %{ $o{attr} } }, gear => {}, pack => [], con => { heal1 => 3, camp => 2, recall => 1 },
        kills => 0, embers => {}, bless => 0, order => 'strike', deaths => 0, won => 0,
    };
    my $rm = $RACE{ $o{race} }{mod};
    $h->{attr}{$_} += $rm->{$_} for keys %$rm;
    $h->{con}{focus} = 1;
    $h->{gear}{weapon} = make_item(1, 0, slot => 'weapon', type => $c->{start});
    $h->{gear}{body}   = make_item(1, 0, slot => 'body', wt => $c->{arm});
    $h->{gear}{off}    = make_item(1, 0, slot => 'off', wt => 3) if $c->{shield};
    my $d = derive($h);
    @$h{qw(hp fp)} = @$d{qw(hp fp)};
    return $h;
}
sub derive ($h) {
    my ($c, $l) = ($CLASS{ $h->{cls} }, $h->{lvl});
    my %d = map { $_ => 0 } keys %AFFIX;
    $d{$_} = $h->{attr}{$_} for @ATTR;
    my ($wdmg, $arm, $el) = (3 + $l * .5, 0, 'phys');
    my ($twin, $twel) = (0, 'phys');    # a second blade in the off hand
    for my $s (sort keys %{ $h->{gear} }) {
        my $it = $h->{gear}{$s} or next;
        my $plus = 1 + .06 * ($it->{plus} || 0);
        $d{$_} += $it->{b}{$_} for keys %{ $it->{b} };
        $arm += ($it->{arm} || 0) * $plus;
        ($wdmg, $el) = ($it->{dmg} * $plus, $it->{el} || 'phys') if $s eq 'weapon';
        ($twin, $twel) = ($it->{dmg} * $plus, $it->{el} || 'phys') if $s eq 'off' && $it->{dmg};
    }
    if (my $k = $h->{hold}) {
        my $b = $HOLD{ $k->{type} }{b};
        $d{$_} += $b->{$_} for keys %$b;
        my $lib = $k->{rooms}{library} || 0;
        $d{xp} += 5 * $lib; $d{pow} += 3 * $lib;
    }
    if (($h->{found} || {})->{heart}) { my $b = $HEART{ $HOMELAND{ $h->{race} }{ $h->{cls} }[1] }{b}; $d{$_} += $b->{$_} for keys %$b }
    if (my $n = guild_rank($h)) { $d{pow} += 2 * $n; $d{hp} += 5 * $n }
    my $pet = pet_up($h) ? $PET{ $h->{pet}{k} } : {};
    $d{$_} += $pet->{b}{$_} for keys %{ $pet->{b} || {} };
    $d{fp} += 3 + $l if %$pet && $h->{cls} eq 'mage';    # a familiar holds some of your focus for you
    if ($h->{bless} > 0) { $d{pow} += 8; $d{dodge} += 3 }
    for my $k (keys %{ $h->{boon} || {} }) { my $b = $BOON{$k}{b}; $d{$_} += int($b->{$_}[0] + $b->{$_}[1] * $l) for keys %$b }
    $d{key} = $c->{key};
    my $km = mod($d{ $c->{key} });
    my $race = $h->{race};
    $d{xp} += 10 if $race eq 'human';
    $d{crit} += 5 if $race eq 'elf';
    $d{dodge} += 8 if $race eq 'halfling';
    $d{gold} += 30 if $race eq 'goblin';
    $d{hp} += $c->{hp} + ($l - 1) * $c->{hpl} + mod($d{vig}) * (3 + $l);
    $d{hp} = max(8, int $d{hp});
    $d{fp} = max(4, int($d{fp} + $c->{fp} + ($l - 1) * $c->{fpl} + mod(max($d{spi}, $d{wit})) * (1 + $l / 4)));
    $d{arm} = int(($d{arm} + $arm) * ($race eq 'dwarf' ? 1.15 : 1));
    $d{power} = max(3, ($wdmg + $km * 1.5 + $l * .8) * (1 + $d{pow} / 100));
    @d{qw(twin twel)} = ($twin * .4 * (1 + $d{pow} / 100), $twel);
    my $wt = $h->{gear}{weapon};
    $d{crit} = clamp($d{crit} + 5 + mod($d{agi}) + ($wt && $WEAPON{ $wt->{type} } ? $WEAPON{ $wt->{type} }[2] : 0), 1, 60);
    $d{dodge} = clamp($d{dodge} + 4 + mod($d{agi}) * 1.5, 0, 45);
    $d{ward} = clamp($d{ward}, 0, 60);
    $d{leech} = clamp($d{leech}, 0, 25);
    $d{el} = $el;
    $d{sight} = 5 + ($race eq 'elf' ? 2 : 0) + ($h->{cls} eq 'ranger' ? 2 : 0) + ($pet->{sight} || 0);
    return \%d;
}
# Skills known. Spells of the four casting classes cost more focus as they grow, since focus grows faster.
sub abilities ($h) {
    my $c = $CLASS{ $h->{cls} };
    my $x = $c->{key} =~ /wit|spi/ ? 1 + .035 * ($h->{lvl} - 1) : 1;
    return map { my @a = @$_; $a[2] = int($a[2] * $x + .5); \@a } grep { $_->[0] <= $h->{lvl} } @{ $c->{ab} };
}
# Lasting spells: cast once, they hold for hours, in and out of fights.
sub lasting ($h) { grep { $_->[4]{boon} } abilities($h) }
sub boon_cast ($h, $ab) { my $k = $ab->[4]{boon}; $h->{fp} = max(0, $h->{fp} - $ab->[2]); $h->{boon}{$k} = $BOON{$k}{h} }
sub boon_tick ($h, $hours) {    # returns the names of those that ran out
    my $b = $h->{boon} or return;
    my @gone;
    for my $k (sort keys %$b) { if (($b->{$k} -= $hours) <= 0) { delete $b->{$k}; push @gone, $BOON{$k}{n} } }
    return @gone;
}
sub boon_text ($h, $k) {
    my %w = (arm => '+%d armour', ward => '+%d%% spell ward', thorn => '+%d thorns', pow => '+%d%% power', dodge => '+%d%% dodge', regen => '+%d health a turn', crit => '+%d%% critical', leech => '+%d%% life steal');
    my $b = $BOON{$k}{b};
    return join(', ', map { sprintf $w{$_}, $b->{$_}[0] + $b->{$_}[1] * $h->{lvl} } sort keys %$b);
}
# What a short-lived skill does and for how long. These count turns and end with the fight.
sub self_text ($ab) {
    my ($s, $turns) = @{ $ab->[4]{self} };
    my %w = (evade => '+30%% dodge', might => '+30%% damage', guard => 'a third less harm', ward => 'a ward that soaks harm', regen => 'health back each turn', haste => 'act twice a turn');
    return sprintf("$STATUS{$s}[0]: " . ($w{$s} || '') . " for $turns turns");
}
# How far the weapon in hand can strike, or 0. Dungeon map only.
sub reach ($h) { max(0, map { $REACH{ $_->{type} } || 0 } grep { $_ && $_->{type} } @{ $h->{gear} }{qw(weapon off)}) }
sub far_skills ($h) { $CLASS{ $h->{cls} }{far} ? grep { $_->[4]{mul} } abilities($h) : () }
sub casts ($h) { $CLASS{ $h->{cls} }{key} =~ /wit|spi/ ? 1 : 0 }    # calls its skills spells
# Dungeon craft, in percent. what: traps or secret (doors). One roll for each thing, and more for waiting.
sub find_chance ($h, $what) {
    my ($r, $l, $thief) = ($h->{race}, $h->{lvl}, $h->{cls} eq 'rogue');
    my $kin = $what eq 'secret' ? { elf => 90, dwarf => 70 }->{$r} || 10 : { dwarf => 35, elf => 25 }->{$r} || 10;
    my $n = $thief ? max($kin, $what eq 'secret' ? 60 + $l : 75 + $l) + ($kin > 10 ? 10 : 0) : $kin;
    return min(98, $n);
}
sub tinker_chance ($h) { clamp(62 + 2 * $h->{lvl} + 4 * mod(derive($h)->{agi}), 30, 97) }    # rogues: traps and locks
sub force_chance ($h) { clamp(30 + $h->{lvl} + 7 * mod(derive($h)->{mig}), 15, 90) }    # everyone else: locks
sub mending ($h) { grep { $_->[4]{heal} && !$_->[4]{mul} } abilities($h) }
# Archers and spellcasters begin a fight in the open before every foe has closed in.
sub opens_far ($h) { reach($h) >= 7 || $CLASS{ $h->{cls} }{far} ? 1 : 0 }
sub xp_need ($l) { int((10 + 6 * $l) * (5 + $l * .8)) }
# Guild rank, 0 to 4, each worth +2% power and +5 health. Due: the next trial is open at this level.
sub guild_rank ($h) { $h->{guild} || 0 }
sub guild_due ($h) { my $n = guild_rank($h) + 1; $n < @GUILD_AT && $h->{lvl} >= $GUILD_AT[$n] ? 1 : 0 }
sub guild_title ($h) { $GUILD{ $h->{cls} }[1][ guild_rank($h) ] }
# Nobody passes the level before a hold until their land is won. Experience is kept meanwhile.
sub land_due ($h) { $h->{lvl} == $HOLD_LEVEL - 1 && !($h->{found} || {})->{done} ? 1 : 0 }
# Adds experience and returns the number of levels gained. raise_attr is the player's choice.
sub gain_xp ($h, $n) {
    return 0 if $h->{lvl} >= $MAX_LEVEL;
    $h->{xp} = max(0, $h->{xp} + int($n * (1 + ($n > 0 ? derive($h)->{xp} / 100 : 0))));
    my $up = 0;
    while ($h->{lvl} < $MAX_LEVEL && !land_due($h) && $h->{xp} >= xp_need($h->{lvl})) {
        $h->{xp} -= xp_need($h->{lvl}++);
        $up++;
    }
    $h->{xp} = 0 if $h->{lvl} >= $MAX_LEVEL;
    if ($up) { my $d = derive($h); @$h{qw(hp fp)} = @$d{qw(hp fp)} }
    return $up;
}
sub raise_attr ($h, $a) { $h->{attr}{$a}++ }
# d20 check: roll + modifier + level/4 against 11 + bonus difficulty
sub check ($h, $attr, $dc = 0) {
    my $m = mod(derive($h)->{$attr}) + int($h->{lvl} / 4) + ($h->{race} eq 'halfling' ? 2 : 0);
    my $r = roll(1, 20);
    my $ok = $r == 20 || ($r != 1 && $r + $m >= 11 + $dc);
    return ($ok, $r, $m, 11 + $dc);
}

# ------------------------------------------------------------ items
sub roll_rarity ($lv, $luck = 0) {
    my $r = weighted({ 0 => max(8, 60 - $lv * 3), 1 => 26, 2 => 3 + $lv * 1.6, 3 => $lv < 4 ? 0 : 1 + $lv * .8,
        4 => $lv < 8 ? 0 : $lv * .3, 5 => $lv < 10 ? 0 : $lv * .09 });
    $r = max($r, roll_rarity($lv)) if $luck > 0 && chance($luck);
    return $r;
}
sub random_unique ($h, $lv) {
    my @ok = grep { my $u = $_; $u->[1] eq 'weapon' ? grep { $_ eq $u->[2] } @{ $CLASS{ $h->{cls} }{weap} } : $u->[2] <= $CLASS{ $h->{cls} }{arm} } @UNIQUE;
    my %worn = map { ($_->{n} => 1) } grep { $_ } values %{ $h->{gear} }, @{ $h->{pack} };
    my @new = grep { !$worn{ $_->[0] } } @ok;
    return make_unique(pick(@new ? @new : @ok), $lv);
}
sub _affix_val ($k, $lv) { my $a = $AFFIX{$k}; max(1, int(($a->[1] + $a->[2] * $lv) * (.8 + rand .45) + .5)) }
sub make_unique ($u, $lv) {
    my ($n, $slot, $t, $keys, $el, $lore) = @$u;
    my $it = { n => $n, slot => $slot, lv => $lv, r => 5, plus => 0, lore => $lore, b => { map { $_ => _affix_val($_, $lv + 2) } @$keys } };
    _base($it, $slot eq 'weapon' ? (type => $t) : (wt => $t));
    $it->{el} = $el if $el;
    return $it;
}
sub _base ($it, %o) {
    my $q = $RARITY[ $it->{r} ][2];
    if ($it->{slot} eq 'weapon') {
        $it->{type} = $o{type};
        $it->{dmg} = sprintf('%.1f', (5 + 1.5 * $it->{lv}) * $WEAPON{ $o{type} }[1] * $q) + 0;
    } else {
        $it->{wt} = $o{wt} || 0;
        my $base = $ARMOUR_BASE{ $it->{slot} };
        my $f = $it->{slot} eq 'cloak' ? 1 : $it->{slot} eq 'off' ? ($it->{wt} ? 1.2 : .3) : $WT[ $it->{wt} ][1];
        $it->{arm} = int($base * $f * (1 + .3 * $it->{lv}) * $q + .5) if $base;
    }
}
# make_item(level, rarity, slot =>, type => weapon type, wt => armour weight, hero => bias to this hero)
sub make_item ($lv, $r, %o) {
    my $c = $o{hero} && chance(80) ? $CLASS{ $o{hero}{cls} } : undef;
    return random_unique($o{hero}, $lv) if $r == 5 && $o{hero} && !$o{slot};
    my $slot = $o{slot} || weighted({ weapon => 24, off => 9, head => 11, body => 16, hands => 9, feet => 9, cloak => 7, neck => 7, ring => 8 });
    $r = max($r, 1) if $slot =~ /neck|ring/;
    my $it = { slot => $slot, lv => $lv, r => $r, plus => 0, b => {} };
    my $base;
    if ($slot eq 'weapon') {
        my $t = $o{type} || pick($c ? @{ $c->{weap} } : sort keys %WEAPON);
        _base($it, type => $t);
        my $names = $WEAPON{$t}[0];
        $base = $names->[ clamp(int($lv / 20 * @$names + rand(1.4) - .4), 0, $#$names) ];
        $it->{el} = pick(qw(fire frost storm holy shadow nature arcane)) if $r >= 2 && chance(25 + 10 * $r);
    } else {
        my $wt = $o{wt} // ($c ? max(0, $c->{arm} - chance(20)) : int rand 4);
        if ($slot eq 'off') { $wt = $o{wt} // ($c ? ($c->{shield} ? 3 : 0) : pick(0, 3)) }
        $wt = 0 if $slot =~ /cloak|neck|ring/;
        _base($it, wt => $wt);
        $base = $slot eq 'off' ? ($wt ? pick('buckler', 'round shield', 'kite shield', 'tower shield') : pick('grimoire', 'crystal orb', 'bone fetish', 'quiver charm'))
            : $slot eq 'cloak' ? pick('cloak', 'mantle', 'cape') : $slot eq 'neck' ? pick('amulet', 'torc', 'pendant')
            : $slot eq 'ring' ? pick('ring', 'band', 'signet') : pick(@{ $WT[$wt][2]{$slot} });
    }
    my (undef, undef, undef, $lo, $hi) = @{ $RARITY[$r] };
    my $cnt = $lo + int rand($hi - $lo + 1);
    my %w = map { $_ => $AFFIX{$_}[5] } keys %AFFIX;
    if ($c) { $w{ $c->{key} } *= 3; $w{$_} *= .4 for grep { $_ ne $c->{key} && $_ ne 'vig' } @ATTR }
    my @k;
    while (@k < $cnt) { my $k = weighted(\%w); delete $w{$k}; push @k, $k; $it->{b}{$k} = _affix_val($k, $lv) }
    my $n = $base;
    if (@k) {
        $n = "$AFFIX{$k[0]}[3] $n";
        $n .= " $AFFIX{$k[1]}[4]" if @k > 1;
    }
    $n = pick(qw(Grim Raven Star Doom Moon Dusk Blood Dream Wyrm Storm)) . pick(qw(song bane keeper heart fall brand ward shard oath)) . ", $base" if $r >= 4;
    $it->{n} = ucfirst $n;
    return $it;
}
sub make_relic ($h) {
    my ($n, $el, $lore) = @{ $RELIC{ $h->{cls} } };
    my $c = $CLASS{ $h->{cls} };
    my $it = make_unique([$n, 'weapon', $c->{start}, [$c->{key}, 'pow', 'crit', 'hp'], $el, $lore], $h->{lvl} + 2);
    return $it;
}
sub make_garb ($h) {
    my $c = $CLASS{ $h->{cls} };
    my $it = make_unique([$GARB{ $h->{cls} }, 'body', $c->{arm}, [$c->{key}, 'vig', 'hp', 'ward'], '', 'It fits. Of course it fits.'], $h->{lvl} + 1);
    $it->{r} = 4;
    return $it;
}
sub item_name ($it) { $it->{n} . ($it->{plus} ? " +$it->{plus}" : '') }
sub item_lines ($it) {
    my @l = ("$RARITY[$it->{r}][0] " . ($it->{slot} eq 'weapon' ? $it->{type} : $it->{slot} eq 'cloak' ? 'cloak' : $it->{slot} =~ /neck|ring/ ? 'jewellery'
        : $it->{slot} eq 'off' ? ($it->{wt} ? 'shield' : 'charm') : $WT[$it->{wt}][0]) . ", level $it->{lv}");
    push @l, $WORN{ $it->{slot} } . (_light_blade($it) ? ' (rogues: either hand)' : '');
    my $p = 1 + .06 * $it->{plus};
    push @l, sprintf('Damage %.0f%s', $it->{dmg} * $p, $it->{el} && $it->{el} ne 'phys' ? " ($it->{el})" : '') if $it->{dmg};
    if ($it->{dmg} && $it->{el} && $it->{el} ne 'phys') {
        my @w = grep { ($FAMILY{$_}{weak} || '') eq $it->{el} } sort keys %FAMILY;
        push @l, 'Strong against: ' . join(', ', @w) if @w;
    }
    push @l, sprintf('Armour %.0f', $it->{arm} * $p) if $it->{arm};
    push @l, map { "+$it->{b}{$_} $AFFIX{$_}[0]" } sort keys %{ $it->{b} };
    push @l, "\"$it->{lore}\"" if $it->{lore};
    return @l;
}
# Price: level, rarity and slot, then how heavy the armour is and how good its bonuses are.
sub item_value ($it) {
    my $v = (10 + 7 * $it->{lv}) * $RARITY[ $it->{r} ][5] * (1 + .15 * $it->{plus}) * ($it->{slot} =~ /weapon|body/ ? 1.3 : 1);
    $v *= (.7, .85, 1, 1.15)[ $it->{wt} ] if $it->{slot} =~ /head|body|hands|feet/;
    $v *= $it->{wt} ? 1.1 : .8 if $it->{slot} eq 'off';
    if (my @k = keys %{ $it->{b} }) {
        my $q = sum0(map { ($WORTH{$_} || 1) * $it->{b}{$_} / ($AFFIX{$_}[1] + $AFFIX{$_}[2] * $it->{lv}) } @k) / @k;
        $v *= clamp(.4 + .6 * $q, .7, 1.4);
    }
    return int $v;
}
sub sell_price ($h, $it) { max(1, int(item_value($it) * (.25 + clamp(mod(derive($h)->{pre}) * .02, -.05, .12) + ($h->{race} eq 'goblin' ? .08 : 0)))) }
sub can_use ($h, $it) {
    my $c = $CLASS{ $h->{cls} };
    return scalar grep { $_ eq $it->{type} } @{ $c->{weap} } if $it->{slot} eq 'weapon';
    return !$it->{wt} || $c->{shield} if $it->{slot} eq 'off';
    return $it->{wt} <= $c->{arm};
}
sub _light_blade ($it) { $it->{slot} eq 'weapon' && ($it->{type} eq 'dagger' || ($it->{type} eq 'sword' && $it->{n} =~ /shortsword/i)) }
sub off_hand ($h, $it) { $h->{cls} eq 'rogue' && $h->{lvl} >= 3 && _light_blade($it) }    # may it go in the off hand?
sub best_slot ($h, $it) {    # where this would do most good
    return $it->{slot} unless $h->{gear}{weapon} && off_hand($h, $it);
    return item_score($h, $it, 'off') > item_score($h, $it, 'weapon') ? 'off' : 'weapon';
}
sub equip ($h, $i, $slot = undef) {    # wear pack item $i; the old piece goes back to the pack
    my $it = $h->{pack}[$i];
    return 0 unless $it && can_use($h, $it);
    splice @{ $h->{pack} }, $i, 1;
    $slot ||= best_slot($h, $it);
    my $old = $h->{gear}{$slot};
    $h->{gear}{$slot} = $it;
    push @{ $h->{pack} }, $old if $old;
    _cap($h);
    return 1;
}
sub unequip ($h, $slot) {
    my $it = delete $h->{gear}{$slot} or return 0;
    push @{ $h->{pack} }, $it;
    _cap($h);
    return 1;
}
sub _cap ($h) { my $d = derive($h); $h->{$_} = min($h->{$_}, $d->{$_}) for qw(hp fp) }
# Average damage multiplier of each element over every monster in the wild.
my %EL_AVG;
sub _el_avg ($el) {
    return $EL_AVG{$el} //= do {
        my @m = map { @$_ } values %MONSTER;
        sum0(map { my $F = $FAMILY{ $_->[3] };
            ($F->{weak} || '') eq $el ? 1.45 : ($F->{res} || '') eq $el || ($el ne 'phys' && $_->[4] && $_->[4][1] eq $el) ? .65 : 1 } @m) / @m;
    };
}
# One number for comparing gear: offence x staying power with the item worn.
# The weights were checked against simulated fights: see tools/worth.pl.
sub item_score ($h, $it, $slot = best_slot($h, $it)) {
    my %t = (%$h, gear => { %{ $h->{gear} }, $slot => $it });
    my $d = derive(\%t);
    my $off = ($d->{power} + .65 * $d->{twin}) * (1 + $d->{crit} / 130) * (1 + $d->{leech} / 60);
    # The weapon's element matters less to those whose best attack brings its own.
    my ($top) = sort { $b->[4]{mul} <=> $a->[4]{mul} } grep { $_->[4]{mul} } abilities($h);
    $off *= 1 + (_el_avg($d->{el}) - 1) * ($top && $top->[4]{el} ? .15 : 1);
    $off += $d->{thorn} * .6;    # foes land a little over one blow a round
    my $def = ($d->{hp} + $d->{regen} * 5) * (1 + $d->{arm} / (20 + 6 * $h->{lvl})) / (1 - $d->{dodge} / 100) * (1 + $d->{ward} / 500);
    return sqrt($off * $def) * (1 + $d->{fp} / 1500) * (1 + ($d->{xp} + $d->{gold}) / 2000);
}
# How much stronger, in percent, the hero would be with this item in place of the worn one.
sub item_gain ($h, $it) { my $s = best_slot($h, $it); 100 * (item_score($h, $it, $s) / item_score($h, $h->{gear}{$s}, $s) - 1) }
sub item_mark ($h, $it) { !can_use($h, $it) ? 'x' : is_upgrade($h, $it) ? '^' : item_gain($h, $it) > -1.5 ? '=' : ' ' }
sub is_upgrade ($h, $it) { can_use($h, $it) && item_gain($h, $it) > .2 }
sub temper_cost ($h, $it) { my $f = $h->{hold} ? $h->{hold}{rooms}{forge} || 0 : 0; int((25 + 12 * $it->{lv}) * (1 + $it->{plus}) * (1 - .1 * $f)) }
sub temper_max ($h) { 3 + 2 * ($h->{hold} ? $h->{hold}{rooms}{forge} || 0 : 0) }
sub add_con ($h, $k, $n = 1) { $h->{con}{$k} = max(0, ($h->{con}{$k} || 0) + $n) }
sub shop_stock ($h, $lv) {
    my @s = map { my $it = make_item(max(1, $lv + int(rand 3) - 1), min(3, roll_rarity($lv)), hero => $h); $it } 1 .. 7;
    return \@s;
}

# ------------------------------------------------------------ followers
# (your title, one follower, many, how they came). Their names change as they rise: tier 0, 1 or 2.
sub ret_tier ($h) { my $x = $h->{ret} ? $h->{ret}{xp} : 0; $x >= $RANKS[4][1] ? 2 : $x >= $RANKS[2][1] ? 1 : 0 }
sub calling ($h, $tier = ret_tier($h)) {
    my @c = @{ $CALLING{ $h->{race} }{ $h->{cls} } };
    @c[1, 2] = (split /\|/, $RISE{ $h->{race} }{ $h->{cls} })[2 * $tier - 2, 2 * $tier - 1] if $tier;
    return @c;
}
sub calling_cap ($h) {
    return 0 unless $h->{ret};
    my $k = $h->{hold};
    return max(3, 3 + int(($h->{lvl} - 8) / 2) + mod(derive($h)->{pre}) + ($h->{race} eq 'human' ? 1 : 0) + ($h->{race} eq 'goblin' ? 2 : 0)
        + ($k ? $HOLD{ $k->{type} }{cap} + 2 * ($k->{rooms}{hall} || 0) : 0));
}
sub ret_rank ($r) { my $i = 0; for (0 .. $#RANKS) { $i = $_ if $r->{xp} >= $RANKS[$_][1] } $RANKS[$i] }
sub ret_unit ($h) {    # one follower's health and damage
    my ($l, $s, $q) = ($h->{lvl}, $STYLE{ $CLASS{ $h->{cls} }{style} }, ret_rank($h->{ret})->[2]);
    my ($hp, $dm) = ((8 + 3 * $l) * $s->{hp} * $q, (1 + .3 * $l) * $s->{dmg} * $q);
    my $r = $h->{race};
    if ($r eq 'elf') { $dm *= 1.15 } elsif ($r eq 'dwarf') { $hp *= 1.25 } elsif ($r eq 'orc') { $dm *= 1.25; $hp *= .9 } elsif ($r eq 'goblin') { $hp *= .85 }
    return (int $hp, $dm);
}
sub join_retinue ($h, $n = 1) {    # returns how many could be taken on
    my $r = $h->{ret} or return 0;
    my $take = clamp($n, 0, max(0, calling_cap($h) - band_size($h) - garrison($h)));
    $r->{n} += $take;
    return $take;
}
# {ret}{n} are fit to fight. {ret}{hurt} (optional) travel with you but sit out fights until healed.
sub band_size ($h) { my $r = $h->{ret} or return 0; $r->{n} + ($r->{hurt} || 0) }
sub ret_mend ($h, $n = 1e9) { my $r = $h->{ret} or return 0; $n = min($n, $r->{hurt} || 0); $r->{hurt} -= $n if $n; $r->{n} += $n; $n }
sub has_party ($h) { $h->{pet} || $h->{ret} ? 1 : 0 }
sub party_rest ($h) { pet_rest($h); ret_mend($h) }
sub garrison ($h) { my $k = $h->{hold} or return 0; ($k->{garrison} || 0) + ($k->{exp} ? $k->{exp}{n} : 0) }
# Everyone who follows you: with you, guarding the hold, and out on (or back from) an expedition.
sub muster ($h) {
    my $k = $h->{hold} || {};
    my $e = $k->{exp};
    my %m = (with => $h->{ret}{n}, hurt => $h->{ret}{hurt} || 0, home => $k->{garrison} || 0, out => $e && !$e->{ready} ? $e->{n} : 0, back => $e && $e->{ready} ? $e->{n} : 0, cap => calling_cap($h));
    $m{all} = $m{with} + $m{hurt} + $m{home} + $m{out} + $m{back};
    return \%m;
}
# Hired swords want paying. Pilgrims, cultists and the dead do not.
sub wages ($h) { $h->{ret} && $CLASS{ $h->{cls} }{join} eq 'hire' ? ceil((band_size($h) + garrison($h)) * (1 + $h->{lvl} / 8)) : 0 }

# ------------------------------------------------------------ skills of followers and companions
# $w is 'ret' or 'pet'. Kept in the record itself, all optional: sk => { key => level }, on => [keys in
# use], told => the level last announced.
sub skill_list ($h, $w) { $SKILL{ $w eq 'ret' ? $h->{cls} : $w } }    # what these can learn
sub skill_of ($w, $key) { my ($s) = grep { $_->[0] eq $key } map { @{ $SKILL{$_} } } $w eq 'pet' ? 'pet' : grep { $_ ne 'pet' } sort keys %SKILL; $s }
sub skill_from ($w, $key, $h) {    # the level at which these can learn it
    my %n;
    for (@{ skill_list($h, $w) }) { my $i = $n{ $_->[2] }++; return $SKILL_FROM{ $_->[2] }[$i] if $_->[0] eq $key }
    return 99;
}
sub skill_tidy ($h) {    # saves from before each class had its own list: give the points back
    my $r = $h->{ret} or return;
    my %ok = map { $_->[0] => 1 } @{ skill_list($h, 'ret') };
    delete $r->{sk}{$_} for grep { !$ok{$_} } keys %{ $r->{sk} || {} };
    $r->{on} = [grep { $ok{$_} } @{ $r->{on} }] if $r->{on};
}
sub skill_level ($h, $w) { my $r = $h->{$w} or return 0; my $n = $w eq 'ret' ? $r->{xp} : $r->{bond}; 1 + grep { $n >= $_ } @SKILL_AT }
sub skill_free ($h, $w) { my $r = $h->{$w} or return 0; my $n = skill_level($h, $w) - 1; $n -= $_ for values %{ $r->{sk} || {} }; max(0, $n) }
sub skill_slots ($h, $w) { skill_level($h, $w) >= 7 ? 3 : 2 }
sub skill_val ($r, $w, $key) {    # what a skill in use is worth, or 0
    return 0 unless grep { $_ eq $key } @{ $r->{on} || [] };
    return skill_of($w, $key)->[ 3 + $r->{sk}{$key} ];
}
sub skill_text ($w, $key, $lv) { my $s = skill_of($w, $key); sprintf $s->[3], $s->[ 3 + $lv ] }
sub skill_learn ($h, $w, $key) {    # spend a point; a new skill is used at once if there is room
    my $r = $h->{$w};
    return 0 if skill_free($h, $w) < 1 || ($r->{sk}{$key} || 0) >= 3 || (!$r->{sk}{$key} && skill_from($w, $key, $h) > skill_level($h, $w));
    push @{ $r->{on} }, $key if !$r->{sk}{$key}++ && @{ $r->{on} || [] } < skill_slots($h, $w);
    return 1;
}
sub skill_set ($h, $w, $kind) {    # use the best of one kind, then fill up with the rest
    my $r = $h->{$w};
    my $sk = $r->{sk} || {};
    my @k = sort { (skill_of($w, $b)->[2] eq $kind) <=> (skill_of($w, $a)->[2] eq $kind) || $sk->{$b} <=> $sk->{$a} || $a cmp $b } keys %$sk;
    $r->{on} = [@k[0 .. min($#k, skill_slots($h, $w) - 1)]];
}

# ------------------------------------------------------------ companions
# { k => kind, n => name, look, hp, bond => fights together, down => 1 when knocked out, stay => 1 }
sub roll_pet ($from) { weighted({ map { $_ => $PET{$_}{w} || 1 } @{ $PET_FROM{$from} } }) }
sub new_pet ($h, $k) {
    my $p = { k => $k, n => pick(@PET_NAME), look => pick(grep { $PET{$k}{art} ne "bird" || $_ ne "three-legged" } @PET_LOOK), bond => 0, down => 0, stay => 0 };
    $p->{hp} = pet_max($h, $p);
    return $p;
}
sub pet_up ($h) { my $p = $h->{pet}; $p && !$p->{down} && !$p->{stay} ? $p : undef }
sub pet_bond ($p) { my $r = $BOND[0]; for (@BOND) { $r = $_ if $p->{bond} >= $_->[1] } $r }
sub pet_max ($h, $p = $h->{pet}) { int((12 + 6 * $h->{lvl}) * $PET{ $p->{k} }{hp} * pet_bond($p)->[2]) }
sub pet_dmg ($h, $p = $h->{pet}) { (2 + 1.2 * $h->{lvl}) * $PET{ $p->{k} }{dmg} * pet_bond($p)->[2] }
sub pet_title ($p) { (my $l = $p->{look}) =~ s/very-/very /; "$l $PET{ $p->{k} }{n}" }
sub pet_ails ($h) { my $p = $h->{pet}; $p && ($p->{down} || $p->{hp} < pet_max($h)) ? 1 : 0 }
sub pet_mend ($h, $part) { my $p = $h->{pet} or return; my $m = pet_max($h); $p->{hp} = min($m, max(1, int(($p->{down} ? 0 : $p->{hp}) + $m * $part))); $p->{down} = 0 }
sub pet_rest ($h) { my $p = $h->{pet} or return; $p->{down} = 0; $p->{hp} = pet_max($h) }
sub pet_price ($h, $k) { $PET{$k}{price} + 8 * ($h->{lvl} - 1) }

# ------------------------------------------------------------ holds
sub kindred ($h, $t) { $CLASS{ $h->{cls} }{hold} eq $t }
sub hold_cost ($h, $t) { int($HOLD{$t}{cost} * (kindred($h, $t) ? .6 : 1)) }
sub hold_name ($k) { "$k->{name}, " . $HOLD{ $k->{type} }{n} }
sub room_cost ($k, $r) { $ROOM{$r}[2] * (1 + ($k->{rooms}{$r} || 0)) }
sub hold_income ($h) { my $k = $h->{hold}; int((20 + 4 * $h->{lvl}) * $HOLD{ $k->{type} }{inc} * (1 + .5 * ($k->{rooms}{vault} || 0))) }
sub hold_defence ($h) {
    my $k = $h->{hold};
    my $q = $h->{ret} ? ret_rank($h->{ret})->[2] : 1;
    return int($HOLD{ $k->{type} }{wall} + 25 * ($k->{rooms}{walls} || 0) + 9 * $q * ($k->{garrison} || 0));
}
sub raid_strength ($h) { my $k = $h->{hold}; int(20 + 6 * ($k->{raids} || 0) + rand 40) }
# (gold, items, lost followers, lines) for a finished expedition
sub expedition_result ($h, $e) {
    my $x = $EXPED[ $e->{i} ];
    my $lost = 0;
    for (1 .. $e->{n}) { $lost++ if chance($x->[2] / ret_rank($h->{ret})->[2] * ($h->{race} eq 'halfling' ? .5 : 1)) }
    my %r = (lost => $lost, gold => 0, items => [], kind => $x->[4]);
    return \%r if $lost >= $e->{n};
    my $l = $h->{lvl};
    if ($x->[4] eq 'forage') { $r{gold} = 6 * $l + int rand(4 * $l); $r{con} = 1 + int($e->{n} / 3) }
    elsif ($x->[4] eq 'scout') { $r{scout} = 1 + int($e->{n} / 3) }
    elsif ($x->[4] eq 'raid') { $r{gold} = 14 * $l + int rand(10 * $l); $r{items} = [map { make_item($l, max(2, roll_rarity($l, 40)), hero => $h) } 1 .. 1 + ($e->{n} > 4)] }
    else { $r{items} = [chance(30 + 4 * $e->{n}) ? random_unique($h, $l + 1) : make_item($l + 1, 4, hero => $h)] }
    return \%r;
}
sub score ($h, $day) { $h->{lvl} * 100 + $h->{kills} * 3 + 250 * keys(%{ $h->{embers} }) + ($h->{won} ? 2500 : 0) + ($h->{hold} ? 300 : 0) + int(($h->{gold} + ($h->{hold} ? $h->{hold}{gold} || 0 : 0)) / 20) }
1;
