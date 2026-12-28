#!/bin/sh
# build_main.sh rom.bin : the main processor alone, sim/obj_main/main_tb (after build.sh, which makes the processor's Verilog). Built twice, for speed
rom=$(realpath "$1"); cd "$(dirname "$0")" || exit 1
mk() { rm -f obj_main/*.o obj_main/*.a obj_main/main_tb; verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing --flatten --top-module main_top -Mdir obj_main -o main_tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" main_top.sv obj/cpu_fast.v main_tb.cpp || exit 1; }
mk "-fprofile-generate -fprofile-update=single"; : > obj_main/none; obj_main/main_tb "$rom" 60 obj_main/prof obj_main/none 0xFA 0xFF 0 0 || exit 1
mk "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
