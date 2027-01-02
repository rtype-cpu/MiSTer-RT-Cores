#!/bin/sh
# CHK=1: every word the 68000 takes is compared with the ROM (keys rlat=seed: accesses start late at random; brk=1: ready far too early, to try the check)
# Verilator 5; the result is sim/obj/tb, made twice: the second time with the profile of a short run.   build.sh <rom image>
cd "$(dirname "$0")" || exit 1
cp ../rtl/fx68k/*.mem .
O=${OBJ:-obj}; P=$PWD/$O.prof
CPU=../rtl/fx68k/fx68k.sv
if [ -n "$CHK" ]; then mkdir -p $O; CPU=$O/fx68k_chk.sv; K='/*verilator public_flat_rd*/'
sed "s,^\\treg xToDbin\, xToIrc;,&\\n\\treg [15:0] chkv $K; reg [7:0] chkc $K = 0; wire chka $K = xToDbin | xToIrc;\\n\\talways_ff @(posedge Clks.clk) if ((xToDbin | xToIrc) \\& Clks.enPhi2) begin chkv <= iEdb; chkc <= chkc + 1'd1; end," ../rtl/fx68k/fx68k.sv > $CPU
grep -q "chkv <=" $CPU || { echo "no check"; exit 1; }; X=-DCHK; fi
if [ -n "$AV" ]; then   # AV=1: with the framework's video chain behind the picture
	mkdir -p $O.av; sed -n "/^module sync_fix/,/^endmodule/p" ../sys/sys_top.v > $O.av/sync_fix.v
	# video_mixer declares R_in, G_in and B_in inside a generate block; Quartus finds them, Verilator does not
	python3 - $O.av <<P || exit 1
import re,sys
s=open('../sys/video_mixer.sv').read(); t=re.sub(r'generate\s+if\(GAMMA && HALF_DEPTH\).*?endgenerate','wire [DWIDTH:0] R_in = frz ? 1\'d0 : R, G_in = frz ? 1\'d0 : G, B_in = frz ? 1\'d0 : B;',s,count=1,flags=re.S)
assert s!=t; open(sys.argv[1]+'/video_mixer.sv','w').write(t)
P
	verilator --cc --build -O3 -Wno-fatal -Wno-PROCASSWIRE -Wno-lint -Wno-style --x-initial 0 --top-module av -Mdir $O.av av.sv $O.av/sync_fix.v ../sys/arcade_video.v $O.av/video_mixer.sv ../sys/video_freezer.sv ../sys/gamma_corr.sv ../sys/scandoubler.v ../sys/hq2x.sv ../rtl/dpram.sv || exit 1
	X="$X -DAV -I$PWD/$O.av"; L="$(ls $PWD/$O.av/*__ALL.a)"; fi
make_tb() {
	rm -f $O/*.o $O/*.gch $O/*.a $O/tb
	verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert --savable -DSIMLOG \
	--top-module board -Mdir $O -o tb -GBOARDS=${BOARDS:-2} -CFLAGS "-O3 -march=native $X $1" -LDFLAGS "$L -lm $1" -MAKEFLAGS OPT_FAST=-O3 \
	$CPU ../rtl/fx68k/fx68kAlu.sv ../rtl/fx68k/uaddrPla.sv ../rtl/cpu6802.sv ../rtl/pia6821.sv ../rtl/hc55516.sv ../rtl/dpram.sv \
	../rtl/i8035.sv ../rtl/ptm6840.sv ../rtl/sequencer.sv ../rtl/picture.sv ../rtl/sound_board.sv ../rtl/speech_filter.sv ../rtl/io_board.sv ../rtl/board.sv tb.cpp
}
[ -z "$1" ] && { make_tb ""; exit; }
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $O/tb "$1" "$P/x" 4 && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
