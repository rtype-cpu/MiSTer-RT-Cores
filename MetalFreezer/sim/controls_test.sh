#!/bin/sh
# Presses every MiSTer button alone and checks which input of the board changes
cd "$(dirname "$0")" || exit 1
verilator --cc --exe --build -Mdir obj_controls -o t ../rtl/controls.sv controls_test.cpp > /dev/null && obj_controls/t
