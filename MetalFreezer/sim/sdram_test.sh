#!/bin/sh
# Writes and reads the real SDRAM part with a model of the chip.
cd "$(dirname "$0")" || exit 1
verilator --binary --timing -Wno-fatal -Wno-lint -Wno-style --top-module sdram_test -Mdir obj_sdram -o t sdram_test.sv ../rtl/sdram.sv ../rtl/loader.sv > obj_sdram.log 2>&1 && ./obj_sdram/t
