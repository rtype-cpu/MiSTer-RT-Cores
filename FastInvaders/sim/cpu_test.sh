#!/bin/bash
cd "$(dirname "$0")"; verilator -Wno-fatal --cc --exe --build -O3 -CFLAGS -O2 --Mdir obj_cpu ../rtl/i8085.sv cpu_test.cpp > obj_cpu.log 2>&1 || { tail -20 obj_cpu.log; exit 1; }
timeout 60 ./obj_cpu/Vi8085 ${1:-300000}
