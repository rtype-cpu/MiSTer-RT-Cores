#!/bin/sh
# sync at every H and V position and picture size, the controls and the music
cd "$(dirname "$0")" || exit 1
b() { n=$1; c=$2; shift 2; verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint -Wno-style -CFLAGS -O3 --top-module $n -Mdir /tmp/u_$n -o t "$@" $PWD/$c > /tmp/u_$n.log 2>&1 || tail -20 /tmp/u_$n.log; }
(b sync_top sync_test.cpp sync_top.sv ../rtl/video_timing.sv ../rtl/shorter.sv ../rtl/rom.sv; for i in 0 1 2 3; do /tmp/u_sync_top/t $i & done; wait) &
(b controls ctl_test.cpp ../rtl/controls.sv; /tmp/u_controls/t) & (b music music_test.cpp ../rtl/music.sv; /tmp/u_music/t) & wait
