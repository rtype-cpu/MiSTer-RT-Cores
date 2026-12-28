#!/bin/sh
cd "$(dirname "$0")" || exit 1
mkdir -p obj
verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 -GCLK_HZ=2000000 \
	--top-module sound -Mdir obj/snd -o tb_sound -CFLAGS "-O2" ../rtl/sound.sv tb_sound.cpp > /dev/null && cp -f obj/snd/tb_sound obj/tb_sound
