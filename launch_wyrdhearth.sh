#!/bin/bash
# Launch Wyrdhearth from anywhere. Needs a terminal of at least 80 x 24.
cd "$(dirname "$0")" || exit 1
if [ -d "$HOME/perl5/lib/perl5" ]; then
    eval "$(perl -I "$HOME/perl5/lib/perl5" -Mlocal::lib 2>/dev/null)"
fi
exec perl wyrdhearth.pl
