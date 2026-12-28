#!/bin/sh
# Looks for registers, or single bits of them, that nothing ever assigns. A simulator keeps their start value for ever. Quartus
# takes such a bit as 0, whatever the start value says, without a warning (the second processor's WAIT in f321aa0: it never ran).
# So all start values are taken out here, and Verilator is asked what has no driver. Run it before every build. 0 = nothing found.
# full.vlt stays out: it switches all warnings off. Needs sim/make_cpu.sh first.  RTL=<folder>: another version of the core.
cd "$(dirname "$0")/full" || exit 1
O=obj_drv; R=${RTL:-../..}; rm -rf $O; PREPARE=1 OBJ=$O RTL=$R sh build.sh || exit 1
mkdir -p $O/v; cp "$R"/rtl/jt49/*.v "$R"/sys/arcade_video.v "$R"/sys/video_freezer.sv "$R"/sys/gamma_corr.sv "$R"/sys/scandoubler.v "$R"/sys/hq2x.sv $O/v/
python3 - $O/src/*.sv $O/src/sync_fix.v $O/v/* <<'E' || exit 1
import re, sys
count = 0
def bare(m):
    global count
    s = re.sub(r'\s*=\s*(?:\{[^}]*\}|[^,;{])+', '', m.group(1)); count += s != m.group(1); return s
for n in sys.argv[1:]:
    t = open(n, encoding='latin-1').read()
    t = re.sub(r'^([ \t]*(?:reg|logic)\b[^;=\n]*=[^;\n]*;)', bare, t, flags=re.M)
    t = re.sub(r'^([ \t]*output[ \t]+(?:reg|logic)\b[^;=,\n]*=[^;,\n]*[,;]?[ \t]*(?://.*)?)$', bare, t, flags=re.M)
    open(n, 'w', encoding='latin-1').write(t)
print(count, 'declarations with start values')
E
verilator --lint-only -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN -Wno-PROCASSWIRE -Wwarn-UNDRIVEN +define+MISTER_FB=1 -I$O/src --top-module full \
	full.sv $O/src/*.sv $O/src/sync_fix.v t80_gate.sv $O/src/T80pa_core.v $O/v/* > $O/lint.txt 2>&1
grep -q '^%Error' $O/lint.txt && { grep '^%Error' $O/lint.txt | head; echo "the check itself failed"; exit 2; }
# known: the framework's PS/2 port, which this core doesn't build (PS2DIV = 0)
grep '^%Warning-UNDRIVEN' $O/lint.txt | grep -vE "hps_io.sv.*'(kbd|mouse)_data_host'" | sort -u > $O/found.txt; cat $O/found.txt
N=$(wc -l < $O/found.txt); echo "$N without a driver"; [ "$N" = 0 ]
