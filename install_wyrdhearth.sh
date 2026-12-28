#!/usr/bin/env bash
# Set up Wyrdhearth on Windows, from inside WSL (Ubuntu or Debian).
#   ./install_wyrdhearth.sh        ask before doing anything
#   ./install_wyrdhearth.sh -y     do not ask

HERE="$(cd "$(dirname "$0")" && pwd)" || exit 1
LOCAL="$HOME/perl5"
LOG="${TMPDIR:-/tmp}/wyrdhearth-install.$$.log"
YES=0
[ "$1" = "-y" ] && YES=1
JOB='' KEEP=''

# ------------------------------------------------------------- colour and motion
if [ -t 1 ]; then
    FANCY=1
    ORANGE=$'\e[38;5;208m' GLOW=$'\e[38;5;223m' GREEN=$'\e[38;5;114m' RED=$'\e[38;5;203m'
    DIM=$'\e[2m' BOLD=$'\e[1m' OFF=$'\e[0m'
else
    FANCY=0 ORANGE='' GLOW='' GREEN='' RED='' DIM='' BOLD='' OFF=''
fi
if [[ "$(locale charmap 2>/dev/null)" == UTF-8 ]]; then
    SPIN=('·' '✢' '✳' '✶' '✻' '✽' '✻' '✶' '✳' '✢')
    TICK='✔' CROSS='✘' DOTS='…'
else
    SPIN=('.' '+' '*' '#' '*' '+')
    TICK='ok' CROSS='!!' DOTS='...'
fi
WORDS=(Kindling Stoking Conjuring Rummaging Whittling Brewing Foraging Tinkering Summoning Polishing)

say()  { printf '%s\n' "$*"; }
note() { printf '  %s%s%s\n' "$DIM" "$*" "$OFF"; }
good() { printf '%s%s%s %s\n' "$GREEN" "$TICK" "$OFF" "$*"; }
bad()  { printf '%s%s %s%s\n' "$RED" "$CROSS" "$*" "$OFF" >&2; }

cleanup() {
    [ -n "$JOB" ] && kill "$JOB" 2>/dev/null
    [ -n "$KEEP" ] && kill "$KEEP" 2>/dev/null
    [ "$FANCY" = 1 ] && printf '\e[?25h\e[?7h'
}
trap cleanup EXIT
trap 'printf "\n"; bad "Stopped. Run the script again to carry on."; exit 130' INT TERM

# A word with a band of light running along it.
shimmer() {
    local word=$1 at=$2 i
    for ((i = 0; i < ${#word}; i++)); do
        if ((i >= at - 1 && i <= at + 1)); then printf '%s' "$GLOW$BOLD${word:i:1}$OFF"
        else printf '%s' "$ORANGE${word:i:1}"; fi
    done
}

# step "What is happening" command args...   runs it quietly behind the animation
step() {
    local title=$1; shift
    printf '\n=== %s\n$ %s\n' "$title" "$*" >> "$LOG"
    if [ "$FANCY" = 0 ]; then
        say "$title$DOTS"
        "$@" >> "$LOG" 2>&1 < /dev/null || fail "$title"
        good "$title"
        return
    fi
    "$@" >> "$LOG" 2>&1 < /dev/null &
    JOB=$!
    local n=0 start=$SECONDS word last
    printf '\e[?25l\e[?7l'
    while kill -0 "$JOB" 2>/dev/null; do
        word=${WORDS[(n / 40 + ${#title}) % ${#WORDS[@]}]}$DOTS
        last=$(tail -n 1 "$LOG" | tr -cd '[:print:]' | cut -c 1-70)
        printf '\r\e[K%s%s%s ' "$ORANGE" "${SPIN[n % ${#SPIN[@]}]}" "$OFF"
        shimmer "$word" $((n % (${#word} + 8) - 3))
        printf '%s %s %s(%ds, Ctrl-C to stop)%s\n\e[K  %s%s%s\e[1A' \
            "$OFF" "$title" "$DIM" $((SECONDS - start)) "$OFF" "$DIM" "$last" "$OFF"
        n=$((n + 1))
        sleep 0.1
    done
    wait "$JOB"; local rc=$?
    JOB=''
    printf '\r\e[J\e[?7h\e[?25h'
    [ "$rc" = 0 ] || fail "$title"
    good "$title ${DIM}($((SECONDS - start))s)$OFF"
}

fail() {
    bad "That did not work: $1"
    say "The last lines of the log:"
    tail -n 15 "$LOG" | sed 's/^/    /'
    say "The whole log is in $LOG"
    exit 1
}

ask() {    # yes unless they say no
    [ "$YES" = 1 ] && return 0
    local a
    read -r -p "$1 [Y/n] " a || return 1
    [[ ! "$a" =~ ^[Nn] ]]
}

has_curses() { perl -I "$LOCAL/lib/perl5" -MCurses -e 1 2>/dev/null; }

# ------------------------------------------------------------------- the install
say
say "$ORANGE$BOLD  W Y R D H E A R T H$OFF"
note "Roll a hero. Win a banner. Raise a roof. Put the fire back."
say

[ -f "$HERE/wyrdhearth.pl" ] || { bad "Run this from the Wyrdhearth folder: wyrdhearth.pl is not beside it."; exit 1; }
grep -qi microsoft /proc/version 2>/dev/null || note "This does not look like WSL. Carrying on: it works on any Debian or Ubuntu."

# Only fetch what is missing.
NEED=()
if ! has_curses; then
    command -v perl  >/dev/null || NEED+=(perl)
    command -v gcc   >/dev/null || NEED+=(build-essential)
    command -v make  >/dev/null || NEED+=(make)
    command -v cpanm >/dev/null || NEED+=(cpanminus)
    dpkg -s libncurses-dev >/dev/null 2>&1 || NEED+=(libncurses-dev)
fi

say "Here is the plan:"
if has_curses; then
    note "1. Perl and Curses are already here, so nothing needs downloading."
    note "2. Check that the game loads."
else
    if [ ${#NEED[@]} -gt 0 ]; then note "1. Download with apt: ${NEED[*]}"
    else note "1. The system packages are already here."; fi
    note "2. CPAN builds the Curses module into $LOCAL (your files only)."
    note "3. Check that the game loads."
fi
note "Everything is logged to $LOG"
say
ask "Shall we begin?" || { say "Nothing was changed."; exit 0; }
: > "$LOG" || { bad "Cannot write $LOG"; exit 1; }

if [ ${#NEED[@]} -gt 0 ]; then
    command -v apt-get >/dev/null || { bad "No apt-get here. Install these yourself: ${NEED[*]}"; exit 1; }
    SUDO=()
    if [ "$(id -u)" != 0 ]; then
        say
        say "Installing packages needs your ${BOLD}Linux$OFF password (the one you made for WSL,"
        say "not your Windows one). Nothing shows as you type it."
        sudo -v || { bad "Could not get permission to install."; exit 1; }
        SUDO=(sudo -n)
        while sleep 50; do sudo -n -v 2>/dev/null; done &
        KEEP=$!
    fi
    step "Refreshing the package lists" "${SUDO[@]}" apt-get update
    step "Downloading ${NEED[*]}" "${SUDO[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y "${NEED[@]}"
fi

if ! has_curses; then
    step "CPAN is installing Curses" cpanm --notest --local-lib="$LOCAL" local::lib Curses
fi

step "Checking that the game loads" perl -I "$LOCAL/lib/perl5" -I "$HERE/lib" -MCurses -MWyrdhearth::Game -e 1
chmod +x "$HERE/launch_wyrdhearth.sh"

say
good "${BOLD}The hearth is ready.$OFF"
note "Play any time with: $HERE/launch_wyrdhearth.sh"
note "Make the window at least 80 x 24. Windows Terminal shows the colours best."
note "Your saves will be in ${WYRDHEARTH_HOME:-$HOME/.wyrdhearth}"
say
if [ "$YES" = 0 ] && [ -t 0 ] && ask "Play now?"; then
    cleanup; KEEP=''
    exec "$HERE/launch_wyrdhearth.sh"
fi
