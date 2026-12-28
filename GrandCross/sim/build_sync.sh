#!/bin/bash
# Picture timing alone, for tb_sync.cpp. SRC=file tests another version of it.
cd "$(dirname "$0")"
verilator --cc --exe --build -O3 -Wno-lint -Wno-style -Wno-fatal --Mdir ${OD:-obj_sync} --top-module raster ${SRC:-../rtl/raster.sv} tb_sync.cpp -CFLAGS -O2 -o tb_sync
