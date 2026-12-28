#!/bin/sh
# the picture part alone, fed with memories from MAME; run build.sh first (it makes the processor)
# build_vid.sh mame : without the turned background's 4 pixels, as MAME has it
cd "$(dirname "$0")" || exit 1; R=../rtl; N=vid; P=; [ "$1" = mame ] && { N=vidm; P=-DMAME_FLIP; }
verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-timing --no-assert \
	--top-module tryout $P -Mdir obj/$N -o ../${N}tb -CFLAGS "-O2 " -MAKEFLAGS "OPT_FAST=-O3" vid.vlt \
	$R/tryout.sv $R/sound.sv $R/video.sv $R/video_timing.sv $R/bram.sv quick.sv nocpu.sv $PWD/vid.cpp > obj/build_$N.log 2>&1 || { grep -E "Error|error" obj/build_$N.log | head; exit 1; }
echo built $N
