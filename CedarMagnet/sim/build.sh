#!/bin/sh
# build.sh [name] [verilator options]: needs Verilator 5 and GHDL 4. The result is sim/obj_<name>/tb
n=${1:-tb}; [ $# -gt 0 ] && shift
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
W="-Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing"
[ -f obj_cpu/libVcpu.a ] || verilator --cc --build -j 3 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1" $W --prefix Vcpu --top-module cpu_top -Mdir obj_cpu -CFLAGS "-O3 -march=x86-64-v3" cpu_top.v obj/cpu/T80pa.v || exit 1
R=../rtl; O=obj_$n; mkdir -p $O
sed 's/^module jt49 (/module jt49_core (/' $R/jt49/jt49.v > $O/jt49_core.v
case "$*" in *CHIP*) M="$R/sdram.sv sdram_chip.sv"; D=-DCHIP;; *) M=sdram_fast.sv; D=;; esac
verilator --cc --exe --build -j 3 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" $W \
	--top-module top -Mdir $O -o tb -CFLAGS "-O3 -march=x86-64-v3 -I../obj_cpu $D" "$@" tb.vlt top.sv \
	$R/cedarmagnet.sv $R/cpu.sv $R/plane.sv $R/sprite.sv $R/sound.sv $R/fdc.sv $R/z80pio.sv $R/z80ctc.sv $R/msm5205.sv $R/video_timing.sv $R/shorter.sv $R/dpram.sv $R/controls.sv $M \
	$O/jt49_core.v $R/jt49/jt49_*.v fast.sv tb.cpp cpu.cpp ../obj_cpu/libVcpu.a
