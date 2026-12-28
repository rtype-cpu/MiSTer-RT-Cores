#!/bin/sh
# Compares rtl/mc8123.sv with MAME's own decryption for every key byte, every
# ROM byte, opcode and data. Usage: test_mc8123.sh <folder with MAME's mc8123.cpp>
cd "$(dirname "$0")" || exit 1
mkdir -p obj/mc
sed -n '/^u8 mc8123_device::decrypt_type0/,/^void mc8123_device::decode/p' "$1/mc8123.cpp" | sed '$d; s/mc8123_device:://' > obj/mc/mame.inc
verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint --top-module mc8123 -Mdir obj/mc -o t -CFLAGS "-O2 -I." ../rtl/mc8123.sv "$PWD/test_mc8123.cpp" > obj/mc/log 2>&1 || { cat obj/mc/log; exit 1; }
obj/mc/t
