#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj_tb/tb. build.sh [rom image: second pass with a profile of a short run]
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
P=$PWD/obj_prof; mkdir -p obj_tb obj/src
python3 show.py ../rtl/pzlestar_board.sv obj/src/pzlestar_board.sv ce hold cdiv ma mdo iow ior rom_on ram_on at_ffff mreq_n rd_n wr_n m1_n slots sub bank num kind part slot fm || exit 1
python3 show.py ../rtl/v9958.sv obj/src/v9958.sv r pal h unsupported w_reg w_num w_val fly_run dst_s cst ce_flag cpu_req wr rd port int_n disp_now mode_g7 mode_g4 mode_g1 v spr_hit mem0 mem1 || exit 1
python3 show.py ../rtl/dpram.sv obj/src/dpram.sv mem || exit 1
gcc -O2 -static -o obj_tb/shrink shrink.c
# STORE=1 build.sh: the board with rom_store.sv and a model of the SDRAM
# tb_mame does everything as MAME does it, tb_board as the board
make_tb() {   # name, as_mame, flags
	rm -f obj_$1/*.o obj_$1/*.gch obj_$1/*.a; mkdir -p obj_$1
	verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert \
	--top-module top -Mdir obj_$1 -o tb_$1 "+define+AS_MAME=1'b$2" $4 -CFLAGS "-O3 -march=native -DAS_MAME=$2 $3" -LDFLAGS "-O3 $3" \
	top.sv obj/src/pzlestar_board.sv obj/src/v9958.sv ../rtl/vdp_slots.sv obj/src/dpram.sv ../rtl/opll/*.v obj/cpu/T80pa.v tb.cpp $5
}
both() {
	rm -rf "$P$1"; mkdir -p "$P$1"
	if [ -z "$3" ]; then make_tb $1 $2 "-O3"; return; fi
	make_tb $1 $2 "-fprofile-generate -fprofile-update=single -fprofile-dir=$P$1" && obj_$1/tb_$1 "$3" 40 "$P$1/x" && make_tb $1 $2 "-fprofile-use -fprofile-dir=$P$1 -fprofile-partial-training -Wno-missing-profile"
}
if [ -n "$STORE" ]; then make_tb store 0 "-O3 -DSTORE" +define+STORE=1 "../rtl/rom_store.sv ../rtl/sdram.sv" > obj_tb/store.log 2>&1; grep -i error obj_tb/store.log; ls obj_store/tb_store; exit; fi
both mame 1 "$1" > obj_tb/mame.log 2>&1 & both board 0 "$1" > obj_tb/board.log 2>&1; wait
cat obj_tb/mame.log obj_tb/board.log | grep -i error; ls obj_mame/tb_mame obj_board/tb_board
