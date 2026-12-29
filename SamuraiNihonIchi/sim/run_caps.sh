#!/bin/bash
# Runs the games in MAME and saves pictures, memory and sound writes.
# usage: run_caps.sh <folder with ROM zips> <output folder> <run name> <frames> <sets...>
# A file scripts/<run name>.txt, or <run name>_<set>.txt, gives the inputs.
R=$(realpath "$1"); mkdir -p "$2"; O=$(realpath "$2"); K=$3; N=$4; shift 4
H=$(cd "$(dirname "$0")" && pwd); M=${MAME:-$(PATH=$PATH:/usr/games command -v mame)}
old() { "$M" -listfull "$1" > /dev/null 2>&1 && echo "$1" || case $1 in tsamuraia) echo tsamurai2;; ladymstra) echo ladymstr2;; ringfgta) echo ringfgt2;; esac; }
for s in "$@"; do (
  d=$O/$s/$K; rm -rf "$d"; mkdir -p "$d/cfg"; cd "$d" || exit 1
  for f in "$H/scripts/$K.txt" "$H/scripts/${K}_$s.txt"; do [ -f "$f" ] && export SCRIPT=$f; done
  OUT=$d FRAMES=$(seq -s, ${FIRST:-30} ${EVERY:-30} "$N") LAST=$N SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout 900 "$M" "$(old $s)" -rompath "$R" -video none -sound none -nothrottle \
    -wavwrite "$d/mame.wav" -samplerate 48000 -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$d/cfg" -nvram_directory "$d/nv" > mame.log 2>&1
  echo "$s $K $(ls | grep -c _pix) pictures; $(wc -l < writes.txt) sound writes"
) & while [ "$(jobs -r | wc -l)" -ge "$(nproc)" ]; do wait -n; done; done; wait
