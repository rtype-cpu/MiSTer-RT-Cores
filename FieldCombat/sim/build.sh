#!/bin/sh
# build.sh rom.bin [HTOTAL] [EXTRA] [short] : needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# Built twice: the first program is run for some frames to see what matters for speed.
rom=$(realpath "$1"); H=${2:-425}; E=${3:-14}; O=obj_$H; X=; V=../rtl/video.sv; S="obj/jt49_core.v ../rtl/jt49/jt49_*.v"
[ "$4" = short ] && { O=obj_short_$H; X="-GSHORT=1 -DSHORT"; V=short.sv; S=; F=-DDIV=2; H0=s; }
 cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
sed 's/^module jt49 (/module jt49_core (/' $R/jt49/jt49.v > obj/jt49_core.v
make_tb() {
	rm -f $O/*.o $O/*.a
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
		--top-module top -GHTOTAL=$H -GEXTRA=$E $X -Mdir $O -o tb -CFLAGS "-O3 -march=native -DHT=$H -DEX=$E $F $1" -LDFLAGS "$1" tb.vlt top.sv \
		$R/fcombat_board.sv $R/controls.sv $V $R/video_timing.sv $R/shorter.sv $R/dpram.sv $R/rom.sv \
		$S fast.sv obj/cpu/T80pa.v tb.cpp || exit 1
}
mkdir -p $O; rm -f $O/*.gcda
make_tb "-fprofile-generate -fprofile-update=single"
$O/tb "$rom" 20 $O/prof || exit 1
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
mv $O/tb obj/tb$H0$H
