#!/bin/sh
# Needs Verilator 5. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
R=../rtl
# build.sh DIR [verilog defines], for example: build.sh obj_ns +define+NOSOUND
D=${1:-obj}
verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-WIDTH --x-initial 0 \
	--top-module ${TOP:-thehand_board} -Mdir $D $2 -o tb -CFLAGS "-O3" --x-assign fast +incdir+$R/tv80 \
	$EXTRA $R/thehand_board.sv $R/video.sv $R/sound.sv $R/hd38880.sv $R/k48.sv $R/melody.sv $R/dpram.sv $R/tv80/*.v public.vlt ${TB:-tb.cpp}
