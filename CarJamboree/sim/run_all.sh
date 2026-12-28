#!/bin/bash
# Whole runs from power-on in the core, with the inputs of the MAME runs of run_caps.sh and on
# MAME's interrupt times, see tb.cpp. usage: run_all.sh <output folder> <run[:frames]> ...
O=$1; shift; H=$(cd "$(dirname "$0")" && pwd); mkdir -p "$O"
for r in "$@"; do n=${r#*:}; [ "$n" = "$r" ] && n=5400; r=${r%:*}; echo "$O/$r $H/scripts/${r}_carjmbre.txt frames=$n"; done > "$O/multi.txt"
nice "${TB:-$H/obj/tb}" "$H/roms/carjmbre.bin" 99999 "$O/boot" every=30 first=30 mame=30 au=0 log="$O/boot.log" jobs=${JOBS:-$(nproc)} multi="$O/multi.txt"
