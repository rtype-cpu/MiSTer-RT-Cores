#!/bin/sh
# The whole core for the simulation (Verilator 5, GHDL 4): sim/full/obj/full.  build.sh [rom image to learn from]
# The sources are used as Quartus gets them: the parts for `ifdef VERILATOR (separate clocks, MAME mode) stay out.
# RTL=<other folder with rtl/, sys/ and Arcade-GrandChampion.sv> OBJ=<folder>: another version of the core.
cd "$(dirname "$0")" || exit 1
R=${RTL:-../..}; O=${OBJ:-obj}; mkdir -p "$O/src/sys"
for f in "$R"/rtl/*.sv "$R"/Arcade-GrandChampion.sv; do sed 's/\bVERILATOR\b/SPLIT_CLOCKS/' "$f" > "$O/src/$(basename "$f")"; done
echo '`define BUILD_DATE "000000"' > "$O/src/build_id.v"; cp "$R/sys/emu_ports.vh" "$O/src/sys/"
# sys_top.v is not part of this, but arcade_video uses its sync_fix
awk '/^module sync_fix/{p=1} p{print} p&&/^endmodule/{exit}' "$R/sys/sys_top.v" > "$O/src/sync_fix.v"
# One clock drives everything here. Where it goes through HPS_BUS or gamma_bus it is named directly: the same clock, but the
# simulation is much faster.
sed -e 's/HPS_BUS\[4[23]\]/clk_sys/' "$R/sys/hps_io.sv" > "$O/src/hps_io.sv"
# video_mixer declares R_in, G_in and B_in inside a generate block and uses them outside: Quartus takes that, Verilator
# would read them as undriven, a black picture. Here they are declared outside.
awk '/^generate/&&!g{g=1;s=1;print "wire [DWIDTH:0] R_in = frz ? 8\047d0 : R, G_in = frz ? 8\047d0 : G, B_in = frz ? 8\047d0 : B;"} !s{print} s&&/^endgenerate/{s=0}' "$R/sys/video_mixer.sv" | sed -e 's/\.clk_sys(gamma_bus\[20\])/.clk_sys(CLK_VIDEO)/' > "$O/src/video_mixer.sv"
# LIGHT=1: without the video part of the framework, for the tests that don't look at the connector
V="$R/sys/arcade_video.v $R/sys/video_freezer.sv $R/sys/gamma_corr.sv $R/sys/scandoubler.v $R/sys/hq2x.sv"; [ -n "$LIGHT" ] && { V=light.sv; rm -f "$O/src/video_mixer.sv" "$O/src/sync_fix.v"; }
C="$R/sim/obj/cpu/T80pa.v"; [ -f "$C" ] || { echo "sim/build.sh first, it converts the processor"; exit 1; }
sed 's/\bmodule T80pa\b/module T80pa_core/' "$C" > "$O/src/T80pa_core.v"
[ -n "$PREPARE" ] && exit 0      # only the sources, for sim/check_drivers.sh
make_it() { verilator --cc --exe --build -j 4 -O3 --savable -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN -Wno-PROCASSWIRE --x-initial 0 --x-assign fast --noassert \
	+define+MISTER_FB=1 $DEFS -I"$O/src" --top-module full -Mdir "$O" -o full -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" \
	full.vlt full.sv "$O"/src/*.sv $(ls "$O"/src/sync_fix.v 2>/dev/null) t80_gate.sv "$O/src/T80pa_core.v" "$R"/rtl/jt49/*.v $V tb_full.cpp; }
if [ -n "$1" ]; then
	rm -f "$O"/*.o "$O"/*.a "$O"/*.gcda "$O"/full; make_it -fprofile-generate || exit 1
	"$O/full" speed "$1" 0.4 || exit 1
	rm -f "$O"/*.o "$O"/*.a "$O"/full; make_it "-fprofile-use -fprofile-correction -Wno-missing-profile"
else make_it; fi
