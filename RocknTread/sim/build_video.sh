#!/bin/bash
cd "$(dirname "$0")"; verilator --cc --exe --build -j 4 -O3 --x-assign 0 -Wno-lint -Wno-style -Wno-fatal --Mdir obj_video --top-module video ../rtl/{video,short_line,crtc,tile_layer,sprite_line}.sv tb_video.cpp -CFLAGS -O2 -o tb_video
