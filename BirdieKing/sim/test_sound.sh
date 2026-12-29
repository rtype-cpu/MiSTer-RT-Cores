#!/bin/sh
# The sound board alone (the real module, 48 MHz): noise and tones with the shortest periods.
# Needs Verilator 5 and GHDL, no ROMs. Run sim/build.sh first, it makes gen/T80pa.v.
cd "$(dirname "$0")" || exit 1
verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 --top-module sound_board -Mdir obj_sound -o ts -CFLAGS -O3 \
	../rtl/sound_board.sv ../rtl/analog.sv ../rtl/dpram.sv ../rtl/jt49/*.v t80pa_gate.v gen/T80pa.v test_sound.cpp > obj_sound.log 2>&1 || exit 1
t() { n=$1; shift; printf '%-34s' "$n"; obj_sound/ts 0.8 obj_sound/out.s16 "$@"; }
# Register 7: ports are outputs, one source of channel A on. Ports E, F = 0: full volume, both ways of chip 1 on, no capacitors.
P="0:e=0 0:f=0 1:e=0 1:f=0"
for m in filtered raw; do
	echo "--- $m"
	r=raw; [ $m = filtered ] && r=
	for c in 0 1; do
		for p in 0 1 2 10; do t "chip $c noise, period $p" $c:7=f7 $P $c:6=$p $c:8=f $r; done
		for p in 0 1 2 3 4 5 40; do t "chip $c tone, period $p" $c:7=fe $P $c:0=$p $c:1=0 $c:8=f $r; done
	done
done
