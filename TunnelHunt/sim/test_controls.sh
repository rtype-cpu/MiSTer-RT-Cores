#!/bin/sh
# Needs Verilator 5, no ROMs
cd "$(dirname "$0")" && verilator --cc --exe --build -Wno-fatal --top-module controls -Mdir objc -o tb ../rtl/controls.sv "$PWD/tb_controls.cpp" >/dev/null && objc/tb
