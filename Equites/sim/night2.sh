#!/bin/bash
# One line of writes_list.py. usage: night2.sh <tb mamedraw> <tb mamesound> <rompath> <outdir> <line number> <list>
# Kinds that start with w_ or d_ compare every write; the others go to night.sh.
set -- "$(realpath $1)" "$(realpath $2)" "$(realpath $3)" "$(realpath $4)" $5 "$(realpath $6)"
cd "$(dirname "$0")"; read s m k n i I <<< "$(sed -n "$5p" "$6")"; [ "$I" = - ] && I=
case $k in w_*) T=$2;; d_*) T=$1;; *) exec ./night.sh "$@";; esac
d=$4/$s/$k; [ -e "$d/done" ] && exit; rm -rf "$d"; mkdir -p "$d"
D=; [[ $s = gekisou ]] || D="IN1:fc00:${i}00"
WRITES=$d LAST=$n INPUTS="$I" DIPS=$D SDL_VIDEODRIVER=dummy ${MAME:-mame} $s -rompath "$3" -video none -sound none -nothrottle -skip_gameinfo \
  -autoboot_delay 0 -autoboot_script "$PWD/cap_all.lua" -nvram_directory "$d/nv" -cfg_directory "$d/cfg" > "$d/mame.log" 2>&1
"$T" roms/$s.bin "$d" $n mod=$m in1=$i writes=1 in="$I" > "$d/log" 2>&1
python3 -I compare_writes.py "$d" > "$d/writes.txt" 2>&1
rm -f "$d"/{snd.raw,regs.txt}; gzip -f "$d"/{wr,mame_wr,snd,mame_snd}.txt; touch "$d/done"
