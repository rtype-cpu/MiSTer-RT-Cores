#!/bin/sh
# build.sh rom.bin : needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# Built twice: the first program is run for some frames to see what matters for speed.
rom=$(realpath "$1"); cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
sed 's/^module jt03(/module jt03_core(/' $R/jt12/jt03.v > obj/jt03_core.v
# both edges of the clocks count, so one call of eval() is one tick
rm -rf obj/src; mkdir -p obj/src
for f in top.sv fast.sv obj/jt03_core.v obj/cpu/T80pa.v $R/gemcrush_board.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/rom.sv $(ls $R/jt12/*.v | grep -v '/jt03\.v') $R/jt49/*.v; do
	sed -E 's/posedge (clk|CLK|clk_n|n[0-9]+)\b/edge \1/g' $f > obj/src/$(basename $f)
done
# the sound chip makes its enables at the falling edge from what the rising one left: the same without a clock
python3 - <<'P' || exit 1
import re
p='obj/src/jt12_div.v'; s=open(p).read(); a=s.index('always @(negedge clk) begin'); b=s.index('\nend', a)
open(p,'w').write(s[:a]+s[a:b].replace('always @(negedge clk)','always @*').replace('<=','=')+s[b:])
P
make_tb() {
	rm -f obj/*.o obj/*.a
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing --flatten \
		--top-module top -Mdir obj -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt obj/src/* tb.cpp || exit 1
}
[ -n "$QUICK" ] && { make_tb "-O3"; exit; }
rm -f obj/*.gcda
make_tb "-fprofile-generate -fprofile-update=single"
obj/tb "$rom" 20 obj/prof || exit 1
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
