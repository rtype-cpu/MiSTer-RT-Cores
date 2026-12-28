#!/bin/bash
cd "$(dirname "$0")"; verilator --cc --exe --build -j 4 -O3 --x-assign 0 --x-initial 0 -Wno-lint -Wno-style -Wno-fatal -Wno-MULTIDRIVEN --Mdir obj_mem --top-module mem_chip mem_chip.sv ../rtl/mem.sv ../rtl/sdram/sdram.sv tb_mem.cpp -CFLAGS -O2 -o tb_mem
