#!/bin/sh
# Needs Verilator 5, no ROMs
cd "$(dirname "$0")" && verilator --cc --exe --build -O3 -Wno-fatal --top-module pokey -Mdir objk -o tb -CFLAGS -O2 ../rtl/pokey.sv "$PWD/tb_pokey.cpp" >/dev/null && objk/tb
