#!/bin/bash
# Runs the games in MAME and saves pictures, memory and register writes.
# usage: run_caps.sh <folder with ROM zips> <output folder> <run name> <frames> [sets...]
# scripts/<run name>_<set>.txt gives the inputs. EXTRA=<file> is added to it.
R=$(realpath "$1"); mkdir -p "$2"; O=$(realpath "$2"); K=$3; N=$4; shift 4
H=$(cd "$(dirname "$0")" && pwd); M=${MAME:-mame}
for s in ${*:-jollyjgr fspiderb}; do (
  d=$O/$s/$K; rm -rf "$d"; mkdir -p "$d/cfg"; cd "$d" || exit 1
  cat "$H/scripts/base_$s.txt" "$H/scripts/${K}_$s.txt" $EXTRA > script.txt 2>/dev/null
  SCRIPT=$d/script.txt OUT=$d FRAMES=$(seq -s, ${FIRST:-30} ${EVERY:-30} "$N") LAST=$N SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout 900 "$M" "$s" -rompath "$R" -video none -sound none -nothrottle \
    -wavwrite "$d/mame.wav" -samplerate 48000 -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$d/cfg" -nvram_directory "$d/nv" > mame.log 2>&1
  echo "$s $K $(ls | grep -c _pix) pictures; $(tail -1 writes.txt)"
) & while [ "$(jobs -r | wc -l)" -ge "$(nproc)" ]; do wait -n; done; done; wait
