#!/bin/bash
cd "$(dirname "$0")"; verilator --cc --exe --build -j 4 -O3 --x-assign 0 --public-flat-rw -Wno-lint -Wno-style -Wno-fatal --Mdir obj_ymz --top-module ymz280b ../rtl/ymz280b.sv tb_ymz.cpp -CFLAGS -O2 -o tb_ymz
