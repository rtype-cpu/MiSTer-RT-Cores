#!/bin/bash
# Runs the game in MAME and saves pictures, memory and register writes.
# usage: run_caps.sh <folder with ROM zips> <output folder> <frames> <run names...>
# scripts/<run>_carjmbre.txt gives the inputs. FIRST and EVERY choose the saved frames.
R=$(realpath "$1"); mkdir -p "$2"; O=$(realpath "$2"); N=$3; shift 3
H=$(cd "$(dirname "$0")" && pwd); M=${MAME:-mame}
for k in "$@"; do (
  d=$O/$k; mkdir -p "$d/cfg"; cd "$d" || exit 1
  cp "$H/scripts/${k}_carjmbre.txt" script.txt
  SCRIPT=$d/script.txt OUT=$d FRAMES=$(seq -s, ${FIRST:-1770} ${EVERY:-30} "$N") LAST=$N SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout 900 "$M" carjmbre -rompath "$R" -video none -sound none -nothrottle \
    -wavwrite "$d/mame.wav" -samplerate 48000 -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$d/cfg" -nvram_directory "$d/nv" > mame.log 2>&1
  echo "$k $(ls | grep -c _pix) pictures; $(tail -1 writes.txt)"
) & while [ "$(jobs -r | wc -l)" -ge "${JOBS:-$(nproc)}" ]; do wait -n; done; done; wait
