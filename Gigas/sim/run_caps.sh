#!/bin/bash
# Runs every game in MAME and saves pictures and sound writes for the comparison.
# usage: run_caps.sh <folder with ROM zips> <output folder> [mame program] [sets...]
# RUNS picks some of the runs.
# Runs: attract, play (scripts/play.txt), long (the same, for more frames), flip (attract with
# Flip Screen on), two (two players, cocktail cabinet), coins (more coins than the credit counter
# holds) and dips01 to dips15 (every value of the other switches, see scripts/settings.py).
# WAV=1 also records the sound for compare_sound.py. LAST is the last frame, 1801 if not given.
R=$(realpath "$1"); mkdir -p "$2"; O=$(realpath "$2"); M=${3:-mame}; shift 3
H=$(cd "$(dirname "$0")" && pwd)
S=${*:-gigas gigasb oigas gigasm2 gigasm2b omega omegaa pbillrd pbillrds pbillrdsa pbillrdbl freekick freekicka freekickb1 freekickb2 freekickb3 countrunb countrunb3}
for s in $S; do for k in ${RUNS:-attract play long flip two coins $(printf 'dips%02d ' {1..15})}; do (
  d=$O/$s/$k; mkdir -p "$d/cfg"; cd "$d" || exit 1; unset SCRIPT
  l=; f=$k; [[ $f = dips* ]] && f=dips; case $s in freekick*|countrun*) l=_late;; pbillrd*) [ $k = two ] && l=_billiard;; esac
  [ -e "$H/scripts/$f$l.txt" ] && export SCRIPT=$H/scripts/$f$l.txt
  python3 "$H/scripts/settings.py" $s $k cfg/$s.cfg > switches.txt
  OUT=$d FRAMES=$(seq -s, 60 ${STEP:-30} ${LAST:-1801}) LAST=${LAST:-1801} SDL_VIDEODRIVER=dummy timeout 600 "$M" $s -rompath "$R" -video none -sound none -nothrottle \
    ${WAV:+-samplerate 48000 -wavwrite sound.wav} -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$d/cfg" -nvram_directory "$d/nv" > mame.log 2>&1
  echo "$s $k $(ls | grep -c _pix) pictures"
) & while [ $(jobs -r | wc -l) -ge $(nproc) ]; do wait -n; done; done; done; wait
