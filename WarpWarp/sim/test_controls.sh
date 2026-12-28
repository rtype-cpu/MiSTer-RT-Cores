#!/bin/sh
cd "$(dirname "$0")" || exit 1
verilator --cc --exe --build -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 --top-module controls -Mdir obj/controls -o tc \
	../rtl/controls.sv "$PWD/test_controls.cpp" > /dev/null && obj/controls/tc
