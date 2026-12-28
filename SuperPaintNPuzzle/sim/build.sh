#!/bin/sh
# build.sh : on the VM in the container. OBJ=obj: the board as it is; OBJ=obje: the top file; OBJ=objr: ports and interrupts come from a log of MAME
cd "$(dirname "$0")" || exit 1; R=../rtl; O=${OBJ:-obj}; D=; T=tb.cpp; S="top.sv sdram_chip.sv $(ls $R/*.sv | grep -v controls.sv)"; case $O in objr*) D="-DREPLAY -DCE1";;
 obje*) D="-DCCLK=top.cclk -DMISTER_FB=1 +incdir+.. +incdir+$O"; T=tb_emu.cpp; S="etop.sv sdram_strict.sv ../Arcade-SuperPaintNPuzzle.sv $O/hps_io.sv $(ls $R/*.sv)"; mkdir -p $O; echo '`define BUILD_DATE "261227"' > $O/build_id.v
 # Verilator wants the unused keyboard registers of hps_io declared; nothing else is changed
 sed 's/^reg \[15:0\] cfg;/reg kbd_rd, kbd_we, mouse_rd, mouse_we; reg [7:0] kbd_data, mouse_data; reg [15:0] cfg;/' ../sys/hps_io.sv > $O/hps_io.sv;; esac
C="$R/spk286/spk286_microcode_pkg.sv $R/spk286/spk286_protected_pkg.sv $R/spk286/spk286_tss_pkg.sv $(ls $R/spk286/*.sv | grep -v _pkg.sv)"
run() { verilator --cc --exe -j ${J:-2} -O3 -MAKEFLAGS "OPT_FAST=-O2 OPT_SLOW=-O1 OPT_GLOBAL=-O2" --x-assign fast --x-initial fast --no-assert --no-timing $D $X -CFLAGS "-O2 -march=native $(echo $D | sed "s/-DCCLK[^ ]*//;s/+incdir[^ ]*//g") $PG" -LDFLAGS "-lz $PG" \
 -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN --top-module top --Mdir $O -o tb tb.vlt $C $S $T $1 > $O.log 2>&1 || { grep -E 'rror' $O.log | head -30; exit 1; }; }
run
python3 gate.py $O > $O/gate.h || exit 1
run --build
if [ -n "$PGO" ]; then P="$PG"; PG="-fprofile-generate -fprofile-update=single"; rm -f $O/*.o $O/*.a $O/tb; run --build; (cd ../..; core/sim/$O/tb work/bios.bin work/font.bin sec=0.1 $PGO > /dev/null)
	PG="-fprofile-use -fprofile-partial-training -Wno-missing-profile"; rm -f $O/*.o $O/*.a $O/tb; run --build; fi
echo built $O
