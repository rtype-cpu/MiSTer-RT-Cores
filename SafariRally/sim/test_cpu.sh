#!/bin/sh
cd "$(dirname "$0")" || exit 1
mkdir -p obj
verilator --cc --exe --build -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 --top-module cpu8080 -Mdir obj/cpu -o tcpu \
	../rtl/cpu8080.sv "$PWD/test_cpu.cpp" > /dev/null && obj/cpu/tcpu
