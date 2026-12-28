#!/bin/sh
# build.sh <clocks for each dot, 3 or 8> : needs Verilator 5. The result is sim/obj/tb<n>
D=${1:-3}; cd "$(dirname "$0")" || exit 1; R=../rtl; mkdir -p obj
P=$PWD/obj/prof$D; rm -rf "$P"; mkdir -p "$P"
make_tb() {
	rm -f obj/b$D/*.o obj/b$D/*.a obj/b$D/*.gch
	verilator --cc --exe --build -j 3 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --no-assert \
	--top-module spclforc_board -GDOT=$D -Mdir obj/b$D -o tb -CFLAGS "-O3 -march=native -DDOT=$D $1" -LDFLAGS "$1" tb.vlt \
	$R/spclforc_board.sv $R/s2650.sv $R/dma8257.sv $R/coins.sv $R/video.sv $R/video_timing.sv $R/sn76489a.sv $R/dpram.sv tb.cpp > obj/b$D.log 2>&1 || { grep -E "rror" obj/b$D.log | head -20; exit 1; }
}
# twice, the second time with the profile of a short run
make_tb "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && obj/b$D/tb ../../roms/spclforc.bin 6 $P/x > /dev/null && make_tb "-fprofile-use -fprofile-dir=$P -fprofile-partial-training -Wno-missing-profile"
cp obj/b$D/tb obj/tb$D; echo built $D
