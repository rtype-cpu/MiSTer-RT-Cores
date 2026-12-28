#!/bin/sh
# build.sh board|fast|mame rom.bin : needs Verilator 5 and GHDL 4. The result is sim/obj_<kind>/tb
# "board" is the core as it is, "fast" the same with half the clocks and without the memory chip, for long runs. "mame" is built with the picture rules and the timing of MAME, for the comparison.
rom=$(realpath "$2"); cd "$(dirname "$0")" || exit 1
O=obj_$1; mkdir -p "$O"; cp ../rtl/ucode8086.hex .; D=; [ "${1#mame}" != "$1" ] && D="-DMAME_RULES -DSIM24"; [ "${1#fast}" != "$1" ] && D=-DSIM24; V=; [ "${1%_p}" != "$1" ] && V=-DPOISON   # fast_p, board_p: see ram.sv
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
sed 's/^module jt51(/module jt51_core(/' $R/jt51/jt51.v > "$O/jt51_core.v"
sed 's/^module cpu8086 /module cpu8086_core /' $R/cpu8086.sv > "$O/cpu8086_core.sv"
make_tb() {
	rm -f "${O:?}"/*.o "${O:?}"/*.a
	verilator --cc --exe --build -j 4 -O3 $D $V -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial fast --no-assert --no-timing \
		--top-module top -I$R -Mdir "$O" -o tb -CFLAGS "$D -O3 -march=native $1" -LDFLAGS "$1" tb.vlt top.sv sdram_model.sv \
		$R/panicr.sv "$O/cpu8086_core.sv" $R/alu8086.sv $R/v30_pace.sv $R/sound.sv $R/controls.sv $R/video.sv $R/video_timing.sv $R/ram.sv $R/loader.sv $R/sdram.sv \
		"$O/jt51_core.v" $R/jt51/jt51_*.v fast.sv obj/cpu/T80pa.v tb.cpp > "$O/log.txt" 2>&1 || { grep -E -A3 'rror' "$O/log.txt" | head -40; exit 1; }
}
[ -n "$REUSE" ] || rm -f "${O:?}"/*.gcda
[ -n "$QUICK" ] && { make_tb "-O3"; echo built $1; exit; }
[ -n "$REUSE" ] || { make_tb "-fprofile-generate -fprofile-update=single"
"$O/tb" "$rom" 40 "$O/prof" secs=60; }

make_tb "-fprofile-use -fprofile-partial-training -Wno-missing-profile -Wno-error=coverage-mismatch"
echo built $1
