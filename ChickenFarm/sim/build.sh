#!/bin/sh
# build.sh [sdram] : needs Verilator 5. Makes sim/obj/tb (plain memory) or sim/obj_sdram/tb (sdram.sv and a model of the chip)
cd "$(dirname "$0")" || exit 1
R=../rtl; O=obj; F="-DFAST"; C="-DFAST"
[ "$1" = sdram ] && { O=obj_sdram; F=; C=; }
# CHK=1 (obj_chk, obj_chksdram): every word of the program that the processor takes is compared with the ROM, and the memory answers at random times (rlat=seed). BREAK=1: with a fault, to try the check
S=$R/sdram.sv; I=$R/tms34010/tms34010_icache.sv; K=$R/okim6295.sv; T=tb.vlt
if [ -n "$CHK" ]; then
	O=obj_chk$1; mkdir -p $O; C="$C -DCHK"; F="$F -DCHK"
	sed 's,^localparam \[1:0\] CPU = .*,&\nreg busy /*verilator public_flat_rw*/ = 0;,; s/end else if (q_cpu) begin/end else if (busy) begin\n\t\t&/' $S > $O/sdram.sv; S=$O/sdram.sv; [ $(grep -c busy $S) = 2 ] || { echo "no busy"; exit 1; }
	sed 's#^\tSET: begin$#&\n\t\t$display("%m phrase %0d voices %b from %h to %h", number, start, h_start, h_stop);#' $K > $O/okim6295.sv; K=$O/okim6295.sv; grep -q display $K || exit 1
	[ -z "$BREAK" ] || { sed "s/^      assign ram_waddr = .*/      assign ram_waddr = {seg_q, sub, half_q \& ~(\&c_pc[12:9])};/" $I > $O/tms34010_icache.sv; I=$O/tms34010_icache.sv; }
	{ cat tb.vlt; for v in c_ack c_ifetch c_pc c_rdata; do echo "public_flat_rd -module \"tms34010_icache\" -var \"$v\""; done; for v in cpu_ok cpu_q cpu_addr snd_rd snd_ok snd_q snd_addr; do echo "public_flat_rd -module \"board\" -var \"$v\""; done; } > $O/tb.vlt; T=$O/tb.vlt
fi
mkdir -p $O; [ -f $O/mamepix ] || g++ -O2 -o $O/mamepix mamepix.cpp -lz
V() {
	rm -f $O/*.o $O/*.a
	verilator --cc --exe --build -j 4 -O3 $F -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-timing --no-assert $VOPT \
		--top-module top -Mdir $O -o tb -CFLAGS "-O3 -march=native $C $1" -LDFLAGS "-lz $1" \
		$R/tms34010/tms34010_pkg.sv $(ls $R/tms34010/*.sv | grep -v '_pkg\|_icache') $I $R/board.sv $R/blitter.sv $R/vram.sv $R/video.sv $K $R/controls.sv $S $T top.sv tb.cpp || exit 1
}
# built twice: the first program runs for some frames to see what matters for speed
[ -n "$QUICK" ] && { V ""; exit; }
rm -f $O/*.gcda
V "-fprofile-generate -fprofile-update=single"
timeout 600 $O/tb ../../roms/rom.bin 8 $O/prof || exit 1
V "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
