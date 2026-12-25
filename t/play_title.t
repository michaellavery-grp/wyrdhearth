use strict; use warnings; use FindBin;
$ENV{WYRD_PART} = 'title';
do "$FindBin::Bin/play.pl"; die $@ if $@;
