#!/bin/bash
cd "$(dirname "$0")"; mkdir -p obj_hstep; sed -n '/^module csync/,/^endmodule/p' ../sys/sys_top.v > obj_hstep/csync.v
verilator --cc --exe --build -j 4 -O3 --x-assign 0 --x-initial 0 -Wno-lint -Wno-style -Wno-fatal --Mdir obj_hstep --top-module hstep_top hstep_top.sv obj_hstep/csync.v ../rtl/{video,short_line,crtc,tile_layer,sprite_line}.sv tb_hstep.cpp -CFLAGS -O2 -o tb_hstep
