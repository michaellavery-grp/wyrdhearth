use strict; use warnings; use FindBin;
$ENV{WYRD_PART} = 'wild';
do "$FindBin::Bin/play.pl"; die $@ if $@;
