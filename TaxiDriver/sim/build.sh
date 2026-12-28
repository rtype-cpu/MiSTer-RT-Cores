#!/bin/bash
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
#   MARCH=   for a program that also runs on other machines
#   PLAIN=1   without the shortcut of fast_decoder.py: sim/obj/plain/tb, much slower
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
J=${JOBS:-4}; D=obj; CPU=obj/cpu/T80pa.v; LIB=; C="-O3 ${MARCH--march=native}"
W="-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert -Wno-MULTIDRIVEN -MAKEFLAGS OPT_FAST=-O3"
if [ -n "$PLAIN" ]; then D=obj/plain; else
	python3 fast_decoder.py || exit 1
	verilator --cc --build -j $J $W -CFLAGS "$C" --prefix Vmcode --top-module mcode -Mdir obj/mcode obj/cpu/fast/mcode.v || exit 1
	CPU="obj/cpu/fast/T80pa.sv $PWD/obj/cpu/fast/mcode.cpp"; LIB="$PWD/obj/mcode/Vmcode__ALL.a"; C="$C -I$PWD/obj/mcode"
fi
verilator --cc --exe --build -j $J $W --top-module top -Mdir $D -o tb -CFLAGS "$C" ${LIB:+-LDFLAGS "$LIB"} tb.vlt top.sv \
	../rtl/board.sv ../rtl/ppi8255.sv ../rtl/video_timing.sv ../rtl/video.sv ../rtl/short_picture.sv ../rtl/jt49/*.v ../rtl/dpram.sv $CPU tb.cpp
