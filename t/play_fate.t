use strict; use warnings; use FindBin;
$ENV{WYRD_PART} = 'fate';
do "$FindBin::Bin/play.pl"; die $@ if $@;
