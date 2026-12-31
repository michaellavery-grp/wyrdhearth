use strict; use warnings; use FindBin;
$ENV{WYRD_PART} = 'lands';
do "$FindBin::Bin/play.pl"; die $@ if $@;
