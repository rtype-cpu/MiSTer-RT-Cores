#!/bin/sh
cd "$(dirname "$0")"; verilator --cc --exe --build -O3 -Wno-fatal --top-module controls -Mdir obj -o tb ../../rtl/controls.sv tb.cpp > obj.log 2>&1 || tail obj.log
obj/tb
