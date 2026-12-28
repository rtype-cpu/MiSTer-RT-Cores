#!/bin/bash
# usage: run_caps.sh <rompath> <outroot> [mame binary]    one MAME for each set
R=$1; O=$2; M=${3:-mame}; L=$(cd "$(dirname "$0")" && pwd)/cap.lua
for s in equites equitess bullfgtr bullfgtrs kouyakyu gekisou bngotime; do (
  for k in attract play; do
    d=$O/$s/$k; mkdir -p "$d"; F=$(seq -s, 60 60 2400)
    if [ $k = attract ]; then I=""; else I="600:IN1:100:6;700:IN1:100:6;800:IN0:80:6;1000:IN0:10:4;1050:IN0:4:60;1120:IN0:10:4;1200:IN0:1:60;1300:IN0:10:4;1400:IN0:8:60;1500:IN0:20:4;1600:IN0:10:4;1700:IN0:2:60;1800:IN0:10:4;1900:IN0:4:60;2000:IN0:10:4"; fi
    [ $s = bngotime ] && [ $k = play ] && I="600:IN0:8000:6;700:IN0:80:6;800:IN0:20:6;1000:IN0:10:60"
    (cd "$d"; OUT="$d" FRAMES="$F" LAST=2410 INPUTS="$I" SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$M" $s -rompath "$R" -video none -sound none -nothrottle -skip_gameinfo \
      -wavwrite "$d/snd.wav" -autoboot_delay 0 -autoboot_script "$L" -nvram_directory "$d/nv" -cfg_directory "$d/cfg" >"$d/mame.log" 2>&1)
  done ) & done; wait
