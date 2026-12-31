use strict; use warnings; use FindBin;
@ENV{qw(WYRD_PART WYRD_HALF)} = ("lords", 2);    # in two halves, so that they can run side by side
do "$FindBin::Bin/play.pl"; die $@ if $@;
