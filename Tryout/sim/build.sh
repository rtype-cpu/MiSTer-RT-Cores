#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
mkdir -p obj/cpu
( cd obj/cpu && sed 's/alu : entity/alu_i : entity/' ../../../rtl/t65/T65.vhd > T65s.vhd &&
  ghdl -a --std=08 -fsynopsys -fexplicit ../../../rtl/t65/T65_Pack.vhd ../../../rtl/t65/T65_MCode.vhd ../../../rtl/t65/T65_ALU.vhd T65s.vhd 2>/dev/null &&
  ghdl --synth --std=08 -fsynopsys -fexplicit --out=verilog T65 | sed "s/\bbreak\b/break_i/g" > T65.v ) || exit 1
R=../rtl; V=$R/video.sv; YM="$(ls $R/jt12/*.v | grep -v jt03.v) $R/jt49/*.v"; P=
# "quick" has no picture and no sound chip and a slower clock, for comparing the program over long runs
# "coin" is the same with the coin test
# "slow" builds the plain design, otherwise the processors tick on their enables only
if [ "$1" = slow ]; then O=s; X=obj/cpu/T65.v; J=$R/jt12/jt03.v
elif [ "$1" = quick ]; then O=q; X="obj/cpu/T65_core.v quick.sv novid.sv fast.sv"; J=; YM=; P="-GF=4 -DQUICK"; V=
	sed 's/^module T65$/module T65_core/' obj/cpu/T65.v > obj/cpu/T65_core.v
elif [ "$1" = coin ]; then O=c; T=coin; X="obj/cpu/T65_core.v quick.sv novid.sv fast.sv"; J=; YM=; P="-GF=4 -DQUICK"; V=
	sed 's/^module T65$/module T65_core/' obj/cpu/T65.v > obj/cpu/T65_core.v
else O=v; X="obj/cpu/T65_core.v fast.sv"; J=$R/jt12/jt03.v
	sed 's/^module T65$/module T65_core/' obj/cpu/T65.v > obj/cpu/T65_core.v
fi
verilator --cc --exe --build -j 3 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-timing --no-assert \
	--top-module tryout $P -Mdir obj/$O -o ../tb_$O -CFLAGS "-O2 $(echo $P | grep -o -e -DQUICK)" -MAKEFLAGS "OPT_FAST=-O3" tb.vlt \
	$R/tryout.sv $R/sound.sv $V $R/video_timing.sv $R/bram.sv $YM $J $X $PWD/${T:-tb}.cpp > obj/build_$O.log 2>&1 || { grep -E "Error|error" obj/build_$O.log | head -30; exit 1; }
echo built $O
