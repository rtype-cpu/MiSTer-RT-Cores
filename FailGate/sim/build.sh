#!/bin/sh
# build.sh board|mame rom.bin : needs Verilator 5 and GHDL 4. The result is sim/obj_<kind>/tb
# "mame" is built with the picture rules and the timing of MAME, for the comparison.
rom=$(realpath "$2"); cd "$(dirname "$0")" || exit 1
O=${OBJ:-obj_$1}; mkdir -p "$O"; D=; [ "$1" = mame ] && D=-DMAME_RULES
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
sed 's/^module jt51(/module jt51_core(/' $R/jt51/jt51.v > "$O/jt51_core.v"
make_tb() {
	rm -f "${O:?}"/*.o "${O:?}"/*.a
	verilator --cc --exe --build -j 2 -O3 $D -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
		--top-module top -Mdir "$O" -o tb -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv sdram_model.sv \
		$R/failgate.sv $R/sound.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/ram.sv $R/loader.sv $R/sdram.sv \
		"$O/jt51_core.v" $R/jt51/jt51_*.v fast.sv obj/cpu/T80pa.v ${TB:-tb.cpp} > "$O/log.txt" 2>&1 || { grep -E -A3 'rror' "$O/log.txt" | head -40; exit 1; }
}
rm -f "${O:?}"/*.gcda
[ -n "$QUICK" ] && { make_tb "-O3"; echo built $1; exit; }
make_tb "-fprofile-generate -fprofile-update=single"
"$O/tb" "$rom" 12 "$O/prof" || exit 1
make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
echo built $1
