#!/bin/sh
# Needs Verilator 5. obj_cmp: beside MAME (tb.cpp). obj_own: the core alone (tb_own.cpp). MARCH=x86-64-v2 for a program that runs on other machines. 3 clocks a dot, with DOT=8 the 8 of the real core (obj_own8).
# build.sh [cmp|own]. Built twice, the second time with the profile of a short run (needs out/one, see mame.sh)
cd "$(dirname "$0")" || exit 1; W=$PWD/../..
one() { n=$1; top=$2; src=$3; shift 3; rm -rf obj_$n/*.o obj_$n/*.a obj_$n/*.gch
  verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign 0 --x-initial 0 --no-assert --top-module $top -GDOT=${DOT:-3} -Mdir obj_$n -o tb \
  -CFLAGS "-O3 -march=${MARCH:-native} -std=c++20 -DDOT=${DOT:-3} $*" -LDFLAGS "$*" -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2 OPT_GLOBAL=-O3" tb.vlt $RTL "$PWD/$src" > obj_$n.log 2>&1 || { grep -A6 -iE 'error' obj_$n.log | head -40; exit 1; }; }
pgo() { P=$PWD/obj_prof_$1; rm -rf $P; mkdir -p $P; one $1 $2 $3 -fprofile-generate -fprofile-update=single -fprofile-dir=$P || return
  (cd $W; $4) > obj_prof_$1/run.txt 2>&1; one $1 $2 $3 -fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile && echo built $1; }
RTL="../rtl/bowl3d_board.sv ../rtl/s2650.sv ../rtl/dpram.sv"; [ "$1" = own ] || pgo cmp bowl3d_board tb.cpp "core/sim/obj_cmp/tb rom.bin out/one/m 0 max=12" &
[ "$1" = cmp ] || { RTL="$RTL ../rtl/bowl3d_sound.sv ../rtl/bowl3d_game.sv"; pgo own${DOT} bowl3d_game tb_own.cpp "core/sim/obj_own${DOT}/tb rom.bin 150 /tmp/x"; }
wait
