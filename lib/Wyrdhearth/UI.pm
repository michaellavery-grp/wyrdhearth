package Wyrdhearth::UI;
# Widgets built on five primitives a backend supplies: size, clear, put, flush, key.
# Wyrdhearth::UI::Term draws with Curses; Wyrdhearth::UI::Fake draws into memory for tests.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use List::Util qw(max min);

sub wrap ($class, $text, $w) {
    my @o;
    for my $para (length $text ? split(/\n/, $text, -1) : '') {
        if (length $para <= $w) { push @o, $para; next }    # short lines keep their spacing
        my $l = '';
        for my $word (split / /, $para) {
            $word = substr $word, 0, $w if length $word > $w;
            if (length $l && length("$l $word") > $w) { push @o, $l; $l = $word }
            else { $l = length $l ? "$l $word" : $word }
        }
        push @o, $l;
    }
    return @o;
}
sub box ($s, $y, $x, $h, $w, $title = '', $col = 'tan') {
    $s->frame($y, $x, $h, $w, $col);
    $s->put($y + $_, $x + 1, ' ' x ($w - 2)) for 1 .. $h - 2;
    $s->put($y, $x + 2, ' ' . substr($title, 0, $w - 6) . ' ', 'yellow', 1) if length $title;
}
sub frame ($s, $y, $x, $h, $w, $col) {
    $s->put($y, $x, '+' . '-' x ($w - 2) . '+', $col);
    for (1 .. $h - 2) { $s->put($y + $_, $x, '|', $col); $s->put($y + $_, $x + $w - 1, '|', $col) }
    $s->put($y + $h - 1, $x, '+' . '-' x ($w - 2) . '+', $col);
}
sub bar ($s, $y, $x, $w, $v, $max, $col, $label = '') {
    my $n = $max > 0 ? int($w * max(0, min($v, $max)) / $max + .5) : 0;
    $n = 1 if $v > 0 && $n < 1;
    my $t = substr($label . ' ' x $w, 0, $w);
    $s->put($y, $x, substr($t, 0, $n), $col, 2) if $n;
    $s->put($y, $x + $n, substr($t, $n), 'grey', 4) if $n < $w;
}
# menu(title, items => [{t, c, off, d}], text, keys, cur, help) -> (index, key) or () on ESC.
# d is a list of detail lines, or a sub returning a reference to one, shown beside the list.
# scene => [rows, sub (y, cur)] draws a picture above the list; live => ms redraws it while waiting.
sub menu ($s, %o) {
    my $it = $o{items};
    my $cur = min($o{cur} || 0, max(0, $#$it));
    my $keys = $o{keys} || '';
    my $detail = grep { $_->{d} } @$it;
    my $top = 0;
    my ($dfor, @det) = (-1);
    while (1) {
        my ($R, $C) = $s->size;
        my $sh = $o{scene} && $R >= 24 && $C >= 80 ? $o{scene}[0] : 0;
        my $tw = max(map { length $_->{t} } @$it, { t => '' });
        my $lw = $detail ? min(max($tw + 4, 24), int($C * .52)) : min($C - 4, max($tw + 4, length($o{title} || '') + 4, $o{text} ? min(56, $C - 6) : 20, length($o{help} || '')));
        my $dw = $detail ? min(44, $C - $lw - 7) : 0;
        my $w = $lw + ($detail ? $dw + 3 : 0) + 2;
        my @txt = $o{text} ? $s->wrap($o{text}, $w - 4) : ();
        if ($dfor != $dw) {    # every description, so that the box keeps one size while the cursor moves
            @det = map { my @d = !$_->{d} ? () : ref $_->{d} eq 'CODE' ? @{ $_->{d}->() } : @{ $_->{d} }; [map { my ($t, $c) = ref $_ ? @$_ : ($_, 'white'); map { [$_, $c] } $s->wrap($t, $dw) } @d] } @$it;
            $dfor = $dw;
        }
        my $want = max(scalar @$it, $detail ? max(12, map { scalar @$_ } @det) : 0);
        my $room = max(3, min($want, $R - ($sh ? $sh + 3 : 5) - (@txt ? @txt + 1 : 0)));
        @txt = @txt[0 .. max(0, $R - 9)] if @txt > $R - 8;
        my $h = $room + 3 + (@txt ? @txt + 1 : 0);
        my ($y, $x) = (max(0, int(($R - $sh - $h) / 2)), max(0, int(($C - $w) / 2)));
        if ($sh) { $o{scene}[1]->($y, $cur); $y += $sh }
        $top = $cur if $cur < $top;
        $top = $cur - $room + 1 if $cur >= $top + $room;
        $top = max(0, min($top, @$it - $room));
        $s->box($y, $x, $h, $w, $o{title} || '');
        my $l = $y + 1;
        $s->put($l++, $x + 2, $_, 'white') for @txt;
        $l++ if @txt;
        for my $i ($top .. min($#$it, $top + $room - 1)) {
            my $m = $it->[$i];
            my $t = sprintf ' %-*s', $lw - 2, substr $m->{t}, 0, $lw - 3;
            $s->put($l + $i - $top, $x + 1, $t, $m->{off} ? 'grey' : $m->{c} || 'white', $i == $cur ? 2 : 0);
        }
        $s->put($l, $x + $lw - 1, '^', 'yellow') if $top > 0;
        $s->put($l + $room - 1, $x + $lw - 1, 'v', 'yellow') if $top + $room < @$it;
        if ($detail) {
            $s->put($l + $_, $x + $lw, '|', 'grey') for 0 .. $room - 1;
            my @d = @{ $det[$cur] || [] };
            @d = grep { length $_->[0] } @d if @d > $room;
            @d = (@d[0 .. $room - 2], ['...', 'grey']) if @d > $room;
            $s->put($l + $_, $x + $lw + 2, $d[$_][0], $d[$_][1]) for 0 .. min($#d, $room - 1);
        }
        $s->put($y + $h - 2, $x + 2, substr($o{help} || 'arrows, Enter, Esc', 0, $w - 4), 'grey');
        $s->flush;
        my $k = $sh && $o{live} ? $s->key($o{live}) : $s->key;
        next if $k eq '';
        if ($k eq 'RESIZE') { $s->clear; next }
        if ($k eq 'ESC') { return if !$o{must}; next }
        next unless @$it || $keys;
        if ($k eq 'UP') { $cur = $cur ? $cur - 1 : max(0, $#$it) }
        elsif ($k eq 'DOWN') { $cur = $cur < $#$it ? $cur + 1 : 0 }
        elsif ($k eq 'PGUP') { $cur = max(0, $cur - $room) }
        elsif ($k eq 'PGDN') { $cur = max(0, min($#$it, $cur + $room)) }
        elsif ($k eq 'ENTER') { return ($cur, 'ENTER') if @$it && !$it->[$cur]{off} }
        elsif (length $k == 1 && index($keys, $k) >= 0) { return ($cur, $k) }
        elsif ($k =~ /^[1-9]$/ && $k <= @$it && !$o{nonum}) { $cur = $k - 1; return ($cur, 'ENTER') unless $it->[$cur]{off} }
    }
}
sub say ($s, $title, $text, %o) {    # a message; any of Enter, Space or Esc closes it
    while (1) {
        my ($R, $C) = $s->size;
        my $w = min($C - 4, $o{w} || 60);
        my @l = map { my ($t, $c) = ref $_ ? @$_ : ($_, 'white'); map { [$_, $c] } $s->wrap($t, $w - 4) } ref $text ? @$text : $text;
        my $page = $R - 5;
        while (@l) {
            my @p = splice @l, 0, $page;
            my $h = @p + 4;
            my ($y, $x) = (int(($R - $h) / 2), int(($C - $w) / 2));
            $y = 0 if $y < 0;
            $s->box($y, $x, $h, $w, $title);
            $s->put($y + 1 + $_, $x + 2, $p[$_][0], $p[$_][1]) for 0 .. $#p;
            $s->put($y + $h - 2, $x + $w - 11, @l ? '[ more ]' : '[ Enter ]', 'yellow');
            $s->flush;
            my $k = '';
            $k = $s->key until $k =~ /^(?:ENTER|ESC|RESIZE| )$/;
            if ($k eq 'RESIZE') { $s->clear; unshift @l, @p; ($R, $C) = $s->size; $page = max(1, $R - 5) }
        }
        return;
    }
}
sub confirm ($s, $title, $text) {
    my ($i) = $s->menu(title => $title, text => $text, items => [{ t => 'Yes' }, { t => 'No' }], cur => 1);
    return defined $i && $i == 0;
}
sub prompt ($s, $title, $text, $default = '', $max = 18) {    # returns undef on ESC
    my $v = $default;
    while (1) {
        my ($R, $C) = $s->size;
        my $w = min($C - 4, 56);
        my @l = $s->wrap($text, $w - 4);
        my ($y, $x) = (int(($R - @l - 6) / 2), int(($C - $w) / 2));
        $s->box($y, $x, @l + 6, $w, $title);
        $s->put($y + 1 + $_, $x + 2, $l[$_]) for 0 .. $#l;
        $s->put($y + 2 + @l, $x + 2, sprintf('> %-*s', $max + 1, "${v}_"), 'yellow', 1);
        $s->put($y + 4 + @l, $x + 2, 'Enter to accept, Esc to go back', 'grey');
        $s->flush;
        my $k = $s->key;
        if ($k eq 'RESIZE') { $s->clear }
        elsif ($k eq 'ENTER') { $v =~ s/^\s+|\s+$//g; return $v }
        elsif ($k eq 'ESC') { return undef }
        elsif ($k eq 'BS') { chop $v }
        elsif ($k =~ /^[A-Za-z0-9 '\-]$/ && length $v < $max) { $v .= $k }
    }
}

# ---------------------------------------------------------------- the real terminal
package Wyrdhearth::UI::Term;
our @ISA = ('Wyrdhearth::UI');
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

#            256-colour, 8-colour fallback
my %COL = (white => [252, 7], grey => [243, 7], dim => [238, 7], lime => [113, 2], green => [28, 2], teal => [36, 6], blue => [25, 4],
    ice => [117, 6], yellow => [221, 3], tan => [137, 3], olive => [101, 3], orange => [208, 1], red => [160, 1], purple => [134, 5],
    pink => [212, 5], f1 => [52, 1], f2 => [124, 1], f3 => [202, 1], f4 => [214, 3], f5 => [229, 7], night => [60, 4]);
my (%pair, $on);

sub new ($class) {
    require Curses;
    $ENV{ESCDELAY} = 25;
    Curses::initscr();
    $on = 1;
    Curses::noecho(); Curses::cbreak(); Curses::keypad(Curses::stdscr(), 1);
    eval { Curses::curs_set(0) };
    if (Curses::has_colors()) {
        Curses::start_color();
        my $bg = eval { Curses::use_default_colors(); 1 } ? -1 : 0;
        my $wide = (Curses::COLORS() || 8) >= 256;
        my $i = 1;
        for (sort keys %COL) { Curses::init_pair($i, $COL{$_}[ $wide ? 0 : 1 ], $bg); $pair{$_} = Curses::COLOR_PAIR($i++) }
    }
    return bless {}, $class;
}
sub done ($s = undef) { if ($on) { $on = 0; Curses::endwin() } }
sub size ($s) { my ($r, $c); Curses::getmaxyx(Curses::stdscr(), $r, $c); ($r, $c) }
sub clear ($s) { Curses::erase() }
sub flush ($s) { Curses::refresh() }
sub _attr ($col, $f) { ($pair{ $col || 'white' } || 0) | ($f & 1 ? Curses::A_BOLD() : 0) | ($f & 2 ? Curses::A_REVERSE() : 0) | ($f & 4 ? Curses::A_UNDERLINE() : 0) }
sub put ($s, $y, $x, $t, $col = 'white', $f = 0) {    # flags: 1 bold, 2 reverse, 4 underline
    my ($R, $C) = $s->size;
    return if $y < 0 || $y >= $R || $x >= $C;
    if ($x < 0) { $t = substr $t, min2(-$x, length $t); $x = 0 }
    $t = substr $t, 0, $C - $x;
    $t =~ s/[^\x20-\x7e]/?/g;
    my $a = _attr($col, $f);
    Curses::attron($a);
    Curses::addstr($y, $x, $t);
    Curses::attroff($a);
}
sub min2 ($a, $b) { $a < $b ? $a : $b }
sub frame ($s, $y, $x, $h, $w, $col) {
    my $a = _attr($col, 0);
    Curses::attron($a);
    Curses::hline($y + $_, $x + 1, Curses::ACS_HLINE(), $w - 2) for 0, $h - 1;
    Curses::vline($y + 1, $x + $_, Curses::ACS_VLINE(), $h - 2) for 0, $w - 1;
    Curses::addch($y, $x, Curses::ACS_ULCORNER()); Curses::addch($y, $x + $w - 1, Curses::ACS_URCORNER());
    Curses::addch($y + $h - 1, $x, Curses::ACS_LLCORNER()); Curses::addch($y + $h - 1, $x + $w - 1, Curses::ACS_LRCORNER());
    Curses::attroff($a);
}
# Waits for a key. With a timeout in ms, returns '' if none came.
sub key ($s, $ms = -1) {
    Curses::timeout($ms);
    my $lost = 0;
    while (1) {
        my $k = Curses::getch();
        if (!defined $k || $k eq '-1') {
            return '' if $ms >= 0;
            die { hangup => 1 } if $lost++ > 50;    # the terminal has gone away
            next;
        }
        if (length $k > 1) {
            return 'UP' if $k == Curses::KEY_UP(); return 'DOWN' if $k == Curses::KEY_DOWN();
            return 'LEFT' if $k == Curses::KEY_LEFT(); return 'RIGHT' if $k == Curses::KEY_RIGHT();
            return 'ENTER' if $k == Curses::KEY_ENTER(); return 'BS' if $k == Curses::KEY_BACKSPACE() || $k == Curses::KEY_DC();
            return 'PGUP' if $k == Curses::KEY_PPAGE(); return 'PGDN' if $k == Curses::KEY_NPAGE();
            return 'RESIZE' if $k == Curses::KEY_RESIZE();
            next;
        }
        return 'ENTER' if $k eq "\n" || $k eq "\r";
        return 'ESC' if $k eq "\e";
        return 'TAB' if $k eq "\t";
        return 'BS' if $k eq "\x7f" || $k eq "\b";
        return $k if $k =~ /^[\x20-\x7e]$/;
    }
}

# ---------------------------------------------------------------- the test screen
package Wyrdhearth::UI::Fake;
our @ISA = ('Wyrdhearth::UI');
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
# new(rows, cols, sub returning the next key). Dies if anything is drawn off screen horizontally.
sub new ($class, $r, $c, $next) { my $s = bless { r => $r, c => $c, next => $next, over => {} }, $class; $s->clear; $s }
sub size ($s) { @$s{qw(r c)} }
sub clear ($s) { $s->{buf} = [map { ' ' x $s->{c} } 1 .. $s->{r}] }
sub flush ($s) { $s->{shots}++ }
sub done ($s) { }
sub put ($s, $y, $x, $t, $col = 'white', $f = 0) {
    die "undefined text drawn at $y,$x" unless defined $t;
    die "raw reference drawn: $t" if $t =~ /(?:ARRAY|HASH|CODE)\s?\(/;
    $s->{over}{ join '|', (caller(0))[2], (caller(1))[3] || '' }++ if $y < 0 || $y >= $s->{r} || $x < 0 || $x + length $t > $s->{c};
    return if $y < 0 || $y >= $s->{r} || $x >= $s->{c} || $x < 0;
    $t = substr $t, 0, $s->{c} - $x;
    substr($s->{buf}[$y], $x, length $t) = $t;
}
sub key ($s, $ms = -1) { $s->{keys}++; $s->{next}->($s, $ms) }
sub text ($s) { join "\n", @{ $s->{buf} } }
1;
