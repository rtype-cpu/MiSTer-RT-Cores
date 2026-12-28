#!/bin/bash
# The whole board. COINS=1 puts rtl/controls.sv before it, for coins during pauses. FULL=1 puts rtl/mem.sv and a model of the SDRAM chip behind it. MAMEMODE=1 gives MAME's frame (256 lines, 60 Hz) and interrupts.
cd "$(dirname "$0")"; C=simcpu; python3 make_sim_cpu.py
if [ "$MAMEMODE" = 1 ]; then P="-GDIV=5 -GHT=625 -GVT=256 -GLEAD=0 -GAS_MAME=1"; O=${OD:-obj_mame}; else P=; O=${OD:-obj_board}; fi
T=board; if [ "$COINS" = 1 ]; then T=coins; O=${OD:-obj_coins}; M="coins.sv ../rtl/controls.sv -CFLAGS -DCOINS"; fi
if [ "$FULL" = 1 ]; then T=full; M="full.sv mem_chip.sv ../rtl/mem.sv ../rtl/sdram/sdram.sv -CFLAGS -DFULL"; fi
verilator --cc --exe --build -j 4 -O3 --no-assert --x-assign 0 --x-initial 0 -I. -Wno-lint -Wno-style -Wno-fatal -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN -Wno-INITIALDLY -Wno-UNOPTFLAT $P --Mdir $O --top-module $T \
 ../rtl/{board,video,raster,tile_layer,sprites,sound,eeprom,ram}.sv ../rtl/jt6295/jt6295{,_acc,_adpcm,_ctrl,_rom,_serial,_sh_rst,_timing}.v $C/{fx68k,uaddrPla,fx68kAlu}.sv tb_board.cpp $M ${XF:--CFLAGS -O2} -o tb_board
cp $C/*.mem .
