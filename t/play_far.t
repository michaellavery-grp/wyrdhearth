use strict; use warnings; use FindBin;
$ENV{WYRD_PART} = 'far';
do "$FindBin::Bin/play.pl"; die $@ if $@;
