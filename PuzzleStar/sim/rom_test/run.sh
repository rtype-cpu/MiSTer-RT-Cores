#!/bin/sh
# run.sh <folder with the rom images>    after build.sh
cd "$(dirname "$0")"; mkdir -p obj/src; python3 ../show.py ../../rtl/sdram.sv obj/src/sdram.sv rtimer && python3 ../show.py ../../rtl/rom_store.sv obj/src/rom_store.sv r || exit 1
F="--cc --exe --build -j 2 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert +define+AS_MAME=1'b0 +define+STORE=1"
S="../top.sv ../obj/src/pzlestar_board.sv ../obj/src/v9958.sv ../../rtl/vdp_slots.sv ../obj/src/dpram.sv ../../rtl/opll/*.v ../obj/cpu/T80pa.v obj/src/rom_store.sv obj/src/sdram.sv"
verilator $F --top-module rt -Mdir obj/rt -o tb top.sv $S tb.cpp > obj/rt.log 2>&1 || tail obj/rt.log
verilator $F --top-module top -Mdir obj/top -o tb $S board.cpp > obj/top.log 2>&1 || tail obj/top.log
for s in pzlestar sexyboom sprpuzzle; do obj/rt/tb $1/$s.bin 1 | sed "s/^/$s: /"; done
obj/top/tb $1/pzlestar.bin 60 1 0 | sed 's/^/pzlestar: /' & obj/top/tb $1/sexyboom.bin 60 2 1 | sed 's/^/sexyboom: /'; wait
