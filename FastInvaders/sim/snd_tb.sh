#!/bin/bash
cd "$(dirname "$0")"; verilator -Wno-fatal --cc --exe --build -O3 --x-initial 0 --top-module fi_sound --Mdir obj_snd -o snd ../rtl/fi_sound.sv snd_tb.cpp > obj_snd.log 2>&1 || { grep -E "%Error|error:" obj_snd.log | head; exit 1; }
grep %Warn obj_snd.log; obj_snd/snd ${1:-snd.wav}
