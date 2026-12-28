#!/bin/bash
# usage: run_caps.sh <rompath> <outroot> [mame binary]
# one background MAME per set; attract run and a coin+start run
R=$1; O=$2; M=${3:-mame}; L=$(cd "$(dirname "$0")" && pwd)/cap.lua
for s in ${SETS:-rockn rockna rockn2 rockn3 rockn4}; do (
  for k in attract play; do
    d=$O/$s/$k; mkdir -p "$d/run"; cd "$d/run" || exit 1
    if [ $k = attract ]; then I=""; F="120,300,600,900,1200,1500,1800,2400,3000,3600,4200,4800,5400,6000"; N=6010
    else I="1500:SYSTEM:40:6;1560:SYSTEM:40:6;1620:SYSTEM:40:6;1700:SYSTEM:4:6;1800:SYSTEM:4:6;1900:SYSTEM:4:6;2100:PLAYERS:10:6;2200:PLAYERS:20:6;2300:SYSTEM:4:6;2500:PLAYERS:10:6;2700:SYSTEM:4:6;2900:PLAYERS:10:6;3100:SYSTEM:4:6"
      F="1650,1750,1850,2000,2150,2300,2600,3000,3400,3800,4200,4800,5400,6000"; N=6010; fi
    OUT="$d" FRAMES="$F" LAST=$N INPUTS="$I" SDL_VIDEODRIVER=dummy "$M" $s -rompath "$R" -video none -sound none -nothrottle -skip_gameinfo \
      -wavwrite "$d/snd.wav" -autoboot_delay 0 -autoboot_script "$L" -nvram_directory "$d/nv" -cfg_directory "$d/cfg" >"$d/mame.log" 2>&1
  done ) & done; wait
