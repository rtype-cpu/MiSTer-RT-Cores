#!/bin/sh
# build_full.sh: test of the whole core with the memory chip, needs obj/cpu from make_cpu.sh
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80s.v ] || { mkdir -p obj/cpu; cp ../../core/sim/obj/cpu/T80s.v obj/cpu/; } || exit 1; cp ../rtl/ucode8086.hex .
sed 's/\btop\./tb_full./g' ../../core/sim/z80_sim.sv > obj/z80_full.sv
P=$PWD/obj_fprof; O=obj_full; R=../rtl; SD=../rtl/sdram.sv; RA=../rtl/ram.sv; DF=
# CHK=1: answers of the SDRAM late at random (env SEED), program words compared with the ROM -> obj_chk; RTL=folder: another source
if [ -n "$CHK" ]; then O=obj_chk$TAG; P=${P}_chk$TAG; [ -z "$RTL" ] || R=$RTL; mkdir -p $O; sed 's/^module sdram$/module sdram_core/' $R/sdram.sv > $O/core.sv
SM=../../core/sim; RA="$SM/slow.sv $SM/slow.cpp"; SD=$O/core.sv; DF="-DCHK -DRL $OLD"; fi
make_tb() {
	rm -f $O/*.o $O/*.gch $O/*.a $O/tb
	verilator --cc --exe --build -j 1 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert --no-timing \
	--top-module tb_full $DF -Mdir $O -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" \
	tb_full.sv ../../core/sim/sdram_model.sv obj/z80_full.sv $R/game_mem.sv $R/controls.sv $R/retime.sv $SD $R/redline.sv $R/snd186.sv $R/i8254.sv $R/cpu8086.sv $R/alu8086.sv $R/eeprom93c46.sv $RA $R/jt49/*.v obj/cpu/T80s.v tb_full.cpp
}
[ -n "$QUICK" ] && { make_tb -g0; exit; }
rm -rf "$P"; mkdir -p "$P/x"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $O/tb "$1" 12 "$P/x" && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
