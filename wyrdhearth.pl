#!/usr/bin/env perl
# Wyrdhearth: a terminal role-playing game. See README.md.
use strict;
use warnings;
use FindBin;
use lib "$FindBin::RealBin/lib";
use Wyrdhearth::Game;
use Wyrdhearth::UI;

if (@ARGV) {
    print "Wyrdhearth $Wyrdhearth::Game::VERSION\nUsage: $0\nSaves live in ~/.wyrdhearth (or \$WYRDHEARTH_HOME).\n";
    exit($ARGV[0] =~ /^(?:-h|--help|-v|--version)$/ ? 0 : 1);
}
die "Wyrdhearth must be run in a terminal.\n" unless -t STDIN && -t STDOUT;
eval { require Curses; 1 } or die "Wyrdhearth needs the Perl module Curses. Install it with: cpan Curses\n";

Wyrdhearth::Rules::reseed();
my $ui = Wyrdhearth::UI::Term->new;
my $game = Wyrdhearth::Game->new(ui => $ui);
$SIG{$_} = sub { die { hangup => 1 } } for qw(INT TERM HUP);
my $ok = eval { $game->title; 1 };
my $err = $@;
$ui->done;
if (!$ok && ref $err ne 'HASH') { die "Wyrdhearth stumbled: ${err}Your last save is safe.\n" }
print "The road will wait.\n";
