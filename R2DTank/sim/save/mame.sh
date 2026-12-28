#!/bin/bash
# mame.sh <folder with ROM zip> <out> <coins 1> <coins 2> <more coins 1> : MAME twice, the second time with the battery memory of the first
R=$(realpath "$1"); O=$2; rm -rf "$O"; mkdir -p "$O/nv"; O=$(realpath "$O"); H=$(cd "$(dirname "$0")/.." && pwd)
coins() { f=$1; for i in $(seq $2); do echo "$f in0 0xFE"; echo "$((f + 6)) in0 0xFF"; f=$((f + 40)); done; for i in $(seq $3); do echo "$f in0 0xFD"; echo "$((f + 6)) in0 0xFF"; f=$((f + 40)); done; }
one() { mkdir -p "$O/$1"; { echo "0 dswa 0x2F"; echo "0 in1 0xFF"; coins 640 $3 $4; [ -n "$5" ] && { echo "$5 in0 0xFB"; }; } > "$O/$1/script.txt"
	( cd "$O/$1" && OUT=$O/$1 BOARD=1 RAM=1 FIRST=$2 EVERY=9999 LAST=$2 SCRIPT=$O/$1/script.txt SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout 600 "${MAME:-mame}" r2dtank -rompath "$R" \
	-video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script "$H/cap.lua" -cfg_directory "$O/cfg" -nvram_directory "$O/nv" > mame.out 2>&1; tail -1 mame.out )
	find "$O/nv" -type f | while read x; do cp "$x" "$O/$1.nvm"; echo "$1 $(xxd -p "$x" 2>/dev/null || od -An -tx1 "$x")"; done; }
n=$((700 + 40 * ($3 + $4))); one first $n $3 $4; one second $((800 + 40 * $5)) $5 0 $((730 + 40 * $5))
