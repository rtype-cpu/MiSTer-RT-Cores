#!/bin/sh
# test_replay.sh mame.log out.s16 pictures: see tb_replay.cpp. Compare with sim/compare_sound.py
cd "$(dirname "$0")" && verilator --cc --exe --build -O3 -Wno-fatal --top-module replay -Mdir objr -o tb -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3" tb.vlt replay.sv ../rtl/pokey.sv ../rtl/sound.sv "$PWD/tb_replay.cpp" >/dev/null && objr/tb "$@"
