#!/bin/sh
# Needs Verilator 5. The result is sim/obj/tb. SLOW=1 gives the real number of clocks
cd "$(dirname "$0")" || exit 1
[ -z "$SLOW" ] && F=-DSIM_FAST
verilator $F --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-assign 0 --x-initial 0 --noassert \
	--top-module madalien_board -Mdir ${OBJ:-obj} -o tb -CFLAGS "-O3 -march=native $F" \
	../rtl/madalien_board.sv ../rtl/crtc6845.sv ../rtl/short_picture.sv ../rtl/madalien_sound.sv ../rtl/mix_table.sv ../rtl/dpram.sv ../rtl/cpu6502.v ../rtl/alu6502.v ../rtl/jt49/*.v ${TB:-tb.cpp}
