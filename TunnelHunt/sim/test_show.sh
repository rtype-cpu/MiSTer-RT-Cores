#!/bin/sh
# test_show.sh rom.bin mame.log pictures out.vid every [first]: see tb_show.cpp. Compare with sim/picture_list.py
cd "$(dirname "$0")" && { [ -x objw/tb ] || verilator --cc --exe --build -O3 -Wno-fatal --x-initial 0 --noassert -GFAST=1 --top-module top -Mdir objw -o tb -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3" \
  tb.vlt tb_show.vlt top.sv ../rtl/tunhunt_board.sv ../rtl/controls.sv cpu_player.sv ../rtl/pokey.sv ../rtl/dpram.sv ../rtl/video_out.sv ../rtl/sound.sv "$PWD/tb_show.cpp" >/dev/null; } && objw/tb "$@"
