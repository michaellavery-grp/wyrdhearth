package Wyrdhearth::Save;
# Chronicles (one JSON file per hero) and the Hall of the Fallen.
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';
use File::Path qw(make_path);
use JSON::PP ();

my $J = JSON::PP->new->canonical->allow_nonref;
our $FORMAT = 1;

sub new ($class, $dir = undef) {
    $dir ||= $ENV{WYRDHEARTH_HOME} || "$ENV{HOME}/.wyrdhearth";
    make_path($dir) unless -d $dir;
    return bless { dir => $dir }, $class;
}
sub _write ($file, $data) {    # write beside, then rename, so a crash never leaves half a save
    my $tmp = "$file.tmp";
    open my $f, '>', $tmp or die "Cannot write $tmp: $!\n";
    print {$f} $J->encode($data) or die "Cannot write $tmp: $!\n";
    close $f or die "Cannot write $tmp: $!\n";
    rename $tmp, $file or die "Cannot save $file: $!\n";
}
sub _read ($file) {
    open my $f, '<', $file or return undef;
    local $/;
    my $d = eval { $J->decode(<$f>) };
    return $d;
}
sub path ($s, $st) {
    (my $n = lc $st->{h}{name}) =~ s/[^a-z0-9]+/_/g;
    return "$s->{dir}/$n-$st->{id}.json";
}
sub save ($s, $st) { _write($s->path($st), { game => 'wyrdhearth', format => $FORMAT, %$st }) }
sub load ($s, $file) {
    my $d = _read($file);
    return undef unless ref $d eq 'HASH' && ($d->{game} || '') eq 'wyrdhearth' && ($d->{format} || 0) <= $FORMAT;
    return $d;
}
sub remove ($s, $st) { unlink $s->path($st) }
sub list ($s) {    # newest first: [file, state]
    my @f = sort { -M $a <=> -M $b } grep { !/hall\.json$/ } glob(quotemeta($s->{dir}) . '/*.json');
    return map { my $d = $s->load($_); $d ? [$_, $d] : () } @f;
}
sub hall ($s) { my $h = _read("$s->{dir}/hall.json"); ref $h eq 'ARRAY' ? $h : [] }
sub record ($s, $e) {
    my @h = sort { $b->{score} <=> $a->{score} } @{ $s->hall }, $e;
    splice @h, 50 if @h > 50;
    _write("$s->{dir}/hall.json", \@h);
}
1;
