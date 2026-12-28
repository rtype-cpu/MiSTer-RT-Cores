#!/bin/sh
verilator --lint-only -Wall -Wno-fatal -Wno-WIDTH -Wno-UNUSED -Wno-DECLFILENAME -Wno-VARHIDDEN -Wno-PINCONNECTEMPTY --top-module board ../rtl/board.sv ../rtl/avg.sv ../rtl/picture.sv ../rtl/pokey.sv ../rtl/nvram.sv ../rtl/dpram.sv ../rtl/controls.sv ../rtl/fx68k/*.sv 2>&1 | grep -v fx68k | grep -A6 "%" | head -80
