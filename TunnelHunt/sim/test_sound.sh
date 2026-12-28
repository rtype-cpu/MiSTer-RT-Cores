#!/bin/sh
# Needs Verilator 5, no ROMs
cd "$(dirname "$0")" && verilator --cc --exe --build -O3 -Wno-fatal --top-module sound -Mdir objs -o tb -CFLAGS -O2 ../rtl/sound.sv "$PWD/tb_sound.cpp" >/dev/null && objs/tb
