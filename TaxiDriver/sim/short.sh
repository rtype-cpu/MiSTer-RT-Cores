#!/bin/bash
# short.sh build | all|random|off <a> <b>: Shorter Picture without the game, see short_tb.cpp
cd "$(dirname "$0")" || exit 1
[ "$1" != build ] && exec obj/short/short_tb "$@"
mkdir -p obj
# Verilator keeps wires that are declared inside a generate block to that block, Quartus doesn't. Here they stand outside.
python3 - <<'E' || exit 1
import re
s = open('../sys/video_mixer.sv').read()
s, n = re.subn(r'generate\s+if\(GAMMA && HALF_DEPTH\) begin.*?end else begin(.*?)end\s+endgenerate', r'\1', s, count=1, flags=re.S)
assert n == 1
open('obj/video_mixer.sv', 'w').write(s)
E
verilator --cc --exe --build -j ${JOBS:-2} -O3 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN -Wno-TIMESCALEMOD --x-initial 0 --top-module short_top -Mdir obj/short -o short_tb -CFLAGS -O3 \
	short_top.sv ../rtl/video_timing.sv ../rtl/short_picture.sv ../rtl/dpram.sv ../sys/arcade_video.v obj/video_mixer.sv ../sys/video_freezer.sv ../sys/gamma_corr.sv \
	../sys/scandoubler.v short_tb.cpp > obj/short.log 2>&1 || { tail -40 obj/short.log; exit 1; }
