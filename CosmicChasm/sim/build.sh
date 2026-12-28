#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/v/tb
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || sh ./make_cpu.sh || exit 1
R=../rtl; cp $R/fx68k/*.mem .
sed 's/^module fx68k(/module fx68k_core(/' $R/fx68k/fx68k.sv > obj/fx68k_core.sv; sed 's/^module jt49 (/module jt49_core (/' $R/jt49/jt49.v > obj/jt49_core.v
D=${NOPIC:+n}; D=obj/v$D; [ -n "$NOPIC" ] && X="-DSIM_NO_PICTURE" && Y=-DNOPIC && sed /plotter/d tb.vlt > obj/tbn.vlt && T=obj/tbn.vlt
V() { verilator $X --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing \
	--top-module board -Mdir $D -o tb -CFLAGS "-O3 -march=native $Y $1" -LDFLAGS "-lm $1" ${T:-tb.vlt} \
	obj/fx68k_core.sv $R/fx68k/fx68kAlu.sv $R/fx68k/uaddrPla.sv $R/mem.sv $R/ptm6840.sv $R/z80ctc.sv obj/jt49_core.v $R/jt49/jt49_*.v $R/sound.sv $R/refresh.sv $R/plotter.sv $R/board.sv \
	gates.sv obj/cpu/T80pa.v tb.cpp; }
# RIG=1: controls and board together, sim/obj/vr/tb
if [ -n "$RIG" ]; then { sed /plotter/d tb.vlt; } > obj/tbr.vlt; X="-DSIM_NO_PICTURE"; T=obj/tbr.vlt; D=obj/vr
verilator $X --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing \
	--top-module rig -Mdir $D -o tb -CFLAGS "-O3 -march=native" -LDFLAGS "-lm" $T rig.sv $R/controls.sv \
	obj/fx68k_core.sv $R/fx68k/fx68kAlu.sv $R/fx68k/uaddrPla.sv $R/mem.sv $R/ptm6840.sv $R/z80ctc.sv obj/jt49_core.v $R/jt49/jt49_*.v $R/sound.sv $R/refresh.sv $R/plotter.sv $R/board.sv \
	gates.sv obj/cpu/T80pa.v rig.cpp; exit; fi
# twice: the profile of a short run makes the second one faster
P=$PWD/obj/prof$NOPIC; if [ -n "$ROM" ]; then rm -rf $P; V "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $D/tb $ROM obj/x 100 mame=1 sec=0.35 && rm -f $D/*.o $D/*.a $D/*.gch $D/tb && V "-fprofile-use=$P -fprofile-partial-training -Wno-missing-profile"; else V ""; fi
