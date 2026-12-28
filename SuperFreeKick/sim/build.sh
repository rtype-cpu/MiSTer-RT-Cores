#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj_tb/tb. build.sh [rom image: second pass with a profile of a short run | real: obj_real/tb, without the changes for speed]
cd "$(dirname "$0")" || exit 1
grep -qs refresh_q obj/cpu/T80pa.v || ./make_cpu.sh || exit 1
P=$PWD/obj_prof; mkdir -p obj_tb
mkdir -p obj/src
python3 show.py ../rtl/sfkick_board.sv obj/src/sfkick_board.sv ce held cdiv ma mdo sa sdo iow ior w_ym slot rom_on ram_on m_m1_n m_mreq_n m_rd_n vdp_int_n ym_int_n m_iorq_n s_m1_n s_iorq_n fm psg latch mem || exit 1
python3 show.py ../rtl/v9938.sv obj/src/v9938.sv r vr unsupported w_reg w_num w_val fly dst_s cst ce_flag cpu_req wr rd port disp_now mode_g4 mode_g1 v h f_flag mem || exit 1
python3 show.py ../rtl/dpram.sv obj/src/dpram.sv mem || exit 1
gcc -O2 -static -o obj_tb/shrink shrink.c
D=obj_tb; F=+define+SIM_FAST; make_tb() {
	rm -f $D/*.o $D/*.gch $D/*.a $D/tb
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert \
	--top-module sfkick_board $F -Mdir $D -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "-O3 -no-pie $1" \
	obj/src/sfkick_board.sv obj/src/v9938.sv ../rtl/vdp_slots.sv ../rtl/coin.sv ../rtl/shorter.sv obj/src/dpram.sv ../rtl/jt12/*.v ../rtl/jt49/*.v obj/cpu/T80pa.v tb.cpp
}
if [ "$1" = real ]; then D=obj_real; F=; make_tb "-DREALCLK"; exit; fi
if [ -z "$1" ]; then make_tb ""; exit; fi
rm -rf "$P"; mkdir -p "$P"
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && obj_tb/tb "$1" 40 "$P/x" as=1 && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
