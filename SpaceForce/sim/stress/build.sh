#!/bin/bash
# build.sh <source folder> <out folder> <name of the pause signal in board>   (inside the simulator image)
S=$1; O=$2; W=$(cd "$(dirname "$0")" && pwd); export HOME=/tmp
rm -rf "$O"; mkdir -p "$O"; : > "$O/build_id.v"
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1" -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert --savable \
	--top-module emu -Mdir "$O/obj" -o stress -I"$S" -I"$O" -CFLAGS "-O3 -march=native -DHOLD=$3" \
	"$W/stress.vlt" "$W/stubs.sv" "$S/Arcade-SpaceForce.sv" "$S"/rtl/{controls,board,i8085,i8035,sn76496,video_timing,video,dpram}.sv "$W/stress.cpp" > "$O/build.log" 2>&1
ls -la "$O/obj/stress" || { grep -E '%Error|error:' "$O/build.log" | head -20; exit 1; }
