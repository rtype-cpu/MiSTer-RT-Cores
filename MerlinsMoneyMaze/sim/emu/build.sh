#!/bin/sh
# build.sh rom.bin : needs Verilator 5 and GHDL 4. The result is sim/emu/obj/tb_emu$DOT
set -- "$(realpath "$1")"; cd "$(dirname "$0")" || exit 1
[ -f ../obj/cpu/T80pa.v ] || ../make_cpu.sh || exit 1
mkdir -p obj; echo "\`define BUILD_DATE \"260101\"" > obj/build_id.v
R=../../rtl
# DOT=2: four times fewer clocks for a dot, for long runs. The released core has 8.
D=${DOT:-8}; sed "s/^merlin_board board/merlin_board #(.DOT($D)) board/" ../../Arcade-MerlinsMoneyMaze.sv > obj/top_$D.sv; grep -q "DOT($D)" obj/top_$D.sv || exit 1
make_tb() {
	verilator --cc --exe --build -j ${J:-2} -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style -Wno-PROCASSWIRE --x-assign fast --x-initial 0 --no-assert --no-timing \
		--top-module emutop -I../.. -Iobj -Mdir obj/$D -o tb_emu$D -CFLAGS "-O3 -DDOTS=$D $1" -LDFLAGS "-O3 $1" emu.vlt emutop.sv obj/top_$D.sv ../../sys/hps_io.sv \
		$R/merlin_board.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/dpram.sv $R/sn76489a.sv ../fast.sv ../obj/cpu/T80pa.v tb_emu.cpp || exit 1
}
rm -rf obj/$D; make_tb "-fprofile-generate -fprofile-update=single"
echo "20 btn 32" > obj/$D/s.txt; obj/$D/tb_emu$D $1 1 script=obj/$D/s.txt frames=70 saves=1 keep=0 || exit 1
rm -f obj/$D/*.o obj/$D/*.a obj/$D/*.gch
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
cp obj/$D/tb_emu$D obj/tb_emu$D
