#!/bin/sh
# Needs Verilator 5 and GHDL 4. Results in sim/obj:
#   board/tb  everything    main/tb  without the sound board, faster    sound/tb  the sound board alone
cd "$(dirname "$0")" || exit 1
mkdir -p obj
DIR=${DIR:-obj/main}
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
OPT="--cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign 0 --x-initial 0 -o tb -CFLAGS -march=native -MAKEFLAGS OPT_FAST=-O3 --public-flat-rw"
OPT=$(echo "$OPT" | sed 's/ --public-flat-rw//')
MAIN="tb.vlt sim_top.sv sdram_model.sv ../rtl/sdram.sv ../rtl/halleys_board.sv ../rtl/loader.sv ../rtl/blitter.sv ../rtl/video_timing.sv ../rtl/dpram.sv ../rtl/mc6809/mc6809i.v"
SOUND="../rtl/sound_board.sv ../rtl/sound_mix.sv ../rtl/jt49/*.v obj/cpu/T80pa.v"
verilator $OPT --top-module sim_top -Mdir $DIR $MAIN no_sound.sv "$PWD/tb.cpp" > obj/main.log 2>&1 &
verilator $OPT --top-module sound_board -Mdir obj/sound tb.vlt $SOUND ../rtl/dpram.sv "$PWD/tb_sound.cpp" > obj/sound.log 2>&1 &
[ "$1" = all ] && verilator $OPT --top-module sim_top -Mdir obj/board +define+SOUND $MAIN $SOUND "$PWD/tb.cpp" > obj/board.log 2>&1
wait
grep -h "%Error\|error:" obj/*.log
