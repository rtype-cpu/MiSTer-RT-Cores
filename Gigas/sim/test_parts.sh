#!/bin/sh
# Checks the sound chip against a separate model, the control logic and the syncs. Needs Verilator 5.
cd "$(dirname "$0")" || exit 1
for t in sn76489 controls sync; do
	m=$t; [ $t = sync ] && m=video_timing
	mkdir -p obj/$t
	verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 --top-module $m -Mdir obj/$t -o t -CFLAGS "-O2" ../rtl/$m.sv "$PWD/test_$t.cpp" > obj/$t/log 2>&1 || { cat obj/$t/log; exit 1; }
	obj/$t/t || exit 1
done
