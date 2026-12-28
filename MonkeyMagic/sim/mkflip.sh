#!/bin/bash
# builds sim/obj_flip/tb; run in the folder that holds core/ and sim/
docker run --rm --cpus 3 -u $(id -u) -e HOME=/tmp -e CCACHE_DISABLE=1 -v $PWD:/w -w /w --entrypoint bash jtsim-flip2 -c "verilator --cc --exe --build -j 3 -O3 --x-assign fast --x-initial fast --noassert -Wno-fatal -Wno-WIDTH -DSIM -DSIM_FAST --top-module mmagic --Mdir sim/obj_flip -MAKEFLAGS \"OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3\" -CFLAGS \"-march=native\" core/rtl/mmagic.sv core/rtl/i8085.sv core/rtl/sound.sv sim/tb_flip.cpp -o tb > sim/obj_flip.log 2>&1; grep -i error sim/obj_flip.log"
