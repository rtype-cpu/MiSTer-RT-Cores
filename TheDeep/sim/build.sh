#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# "build.sh fast <rom.bin>" builds a second time with what the compiler learns from a short run
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
R=../rtl
build() {
	verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" -Wno-fatal -Wno-UNOPTFLAT -Wno-lint -Wno-style \
		--x-assign fast --x-initial 0 --noassert --top-module sim_top -Mdir "$2" -o tb -I$R/jt8051 -I$R/jt65c02 \
		tb.vlt sim_top.sv sdram_model.sv $R/*.sv $R/jt8051/*.v $R/jt65c02/*.v $R/jt12/*.v $R/jt49/*.v obj/cpu/T80pa.v "$PWD/tb.cpp"
}
if [ "$1" = fast ]; then
	rm -rf obj/pgo; build "-fprofile-generate -fprofile-update=single" obj/pgo && obj/pgo/tb "$2" 25 obj/pgo/x && rm -f obj/pgo/*.o obj/pgo/*.a obj/pgo/tb && build "-fprofile-use -fprofile-partial-training -Wno-missing-profile" obj/pgo && cp obj/pgo/tb obj/tb
else
	build "" obj
fi
