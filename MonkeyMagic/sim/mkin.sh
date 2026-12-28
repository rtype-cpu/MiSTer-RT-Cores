#!/bin/bash
# builds sim/obj_infast/tb and sim/obj_infull/tb (tb_input) and sim/obj_fast/tb (MAME comparison)
b(){ docker run --rm --cpus 1 -u $(id -u) -e HOME=/tmp -e CCACHE_DISABLE=1 -v $PWD:/w -w /w --entrypoint bash jtsim-flip2 -c "verilator --cc --exe --build -j 1 -O3 --x-assign fast --x-initial fast --noassert -Wno-fatal -Wno-WIDTH -DSIM $3 --top-module mmagic --Mdir sim/obj_$1 -MAKEFLAGS \"OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3\" -CFLAGS \"-march=native $3\" core/rtl/mmagic.sv core/rtl/i8085.sv core/rtl/sound.sv sim/$2 -o tb > sim/obj_$1.log 2>&1 || grep -A5 -i error sim/obj_$1.log"; }
b infast tb_input.cpp -DSIM_FAST & b infull tb_input.cpp & b fast tb.cpp -DSIM_FAST & wait
