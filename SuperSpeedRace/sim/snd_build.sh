#!/bin/sh
# snd_build.sh [verilator options]: builds the sound board alone; run it in core/
exec verilator --cc --exe --build -O3 --x-assign fast --x-initial fast --noassert -Wno-fatal -Wno-WIDTH -CFLAGS -O3 --Mdir ${OBJ:-sim/obj/snd} --top-module sound "$@" rtl/sound.sv sim/snd_tb.cpp
