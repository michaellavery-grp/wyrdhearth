use strict; use warnings; use FindBin;
$ENV{WYRD_PART} = 'places';
do "$FindBin::Bin/play.pl"; die $@ if $@;
