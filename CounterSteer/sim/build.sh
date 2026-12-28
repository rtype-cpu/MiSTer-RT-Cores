#!/bin/sh
# build.sh rom.bin short|own|full : needs Verilator 5. The result is sim/obj/tb_<speed>
# short: the programs with MAME's timing, without pictures. own: the same with the core's timing. full: everything as it is in the core.
rom=$(realpath "$1"); S=$2; H=1; [ "$S" = own ] && H=2; [ "$S" = full ] && H=0; J=${J:-2}
cd "$(dirname "$0")" || exit 1
R=../rtl; V=$R/video.sv; [ $H != 0 ] && V=short.sv; O=obj/$S; mkdir -p $O
sed 's/^module mc6809is$/module mc6809is_core/' $R/mc6809is.v > $O/mc6809is_core.v
[ $H = 1 ] && sed -i 's/IRQLatched <= IRQSample2;/IRQLatched <= nIRQ;/' $O/mc6809is_core.v
# the same for the NMI, which this processor finds with an edge detector of its own on Q
[ $H = 1 ] && perl -0pi -e 's/always \@\(posedge clk\) if \(cen_Q\)\s*begin\s*NMISample3 <= NMISample2;/always @(posedge clk) if (cen_E)\nbegin\n    NMISample3 <= nNMI;/; s/NMISample3 & ~NMISample2/NMISample3 & ~nNMI/' $O/mc6809is_core.v
cp $R/cntsteer_board.sv $O/board.sv      # and a picture that starts together with an instruction interrupts that instruction
[ $H = 1 ] && sed -i 's/\.nNMI(~vb)/.nNMI(~(vb | (short_timing.f >= 99998)))/' $O/board.sv
# and when both processors use the same byte in the same cycle, the second one reads what the first one writes
[ $H = 1 ] && sed -i 's/s_din <= s_share_q;/s_din <= (~m_rnw \& m_cs_share \& (ma[11:0] == sa[11:0])) ? md : s_share_q;/' $O/board.sv
sed 's/^module jt49_bus /module jt49_bus_core /' $R/jt49/jt49_bus.v > $O/jt49_bus_core.v
verilator --cc --exe --build -j $J -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert --no-timing \
	--top-module top -GSHORT=$H -Mdir $O -o tb -CFLAGS "-O3 -march=native -DSHORT=$H" tb.vlt top.sv \
	$O/board.sv $R/sound.sv $R/controls.sv $V $R/video_timing.sv $R/dpram.sv $R/ram2.sv $R/rom.sv $R/cpu6502.sv $O/mc6809is_core.v $O/jt49_bus_core.v $(ls $R/jt49/*.v | grep -v bus) fast.sv tb.cpp || exit 1
cp $O/tb obj/tb_$S && obj/tb_$S "$rom" 10 $O/run && echo built $S
