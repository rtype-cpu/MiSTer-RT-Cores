#!/bin/bash
# on the VM in ~/dt7:  sim/build.sh [frames of the profile run]     SOUND=0: without the sound chips, in sim/obj0
cd ~/dt7; S=${SOUND:-1}; O=obj; [ $S = 0 ] && O=obj0
FX=../core/rtl/fx68k/fx68k.sv; SD=${SDV:-../core/rtl/sdram.sv}; BD=../core/rtl/board.sv; [ -n "$CHK" ] && { O=objchk; FX=objchk.fx.sv; SD=objchk.sd.sv; DEF="$DEF -DCHK"
# CHK=1: copies with a check of every word the processors take and with a hold on the start of accesses; BREAK=1: with a fault, to try the check
awk '{print} /^\treg xToDbin, xToIrc;/{print "\treg [15:0] chkv; reg [7:0] chkc = 0; wire chka = xToDbin | xToIrc;\n\talways_ff @(posedge Clks.clk) if ((xToDbin | xToIrc) & Clks.enPhi2) begin chkv <= iEdb; chkc <= chkc + 1; end"}' core/rtl/fx68k/fx68k.sv > sim/$FX
sed 's/^wire \[3:0\] free;/reg stall = 0; wire [3:0] free;/; s/assign free\[g\] = /assign free[g] = ~stall \& /' core/rtl/sdram.sv > sim/$SD
[ -n "$BREAK" ] && sed -i 's/want\[0\] <= 1; main_ok <= 0;/want[0] <= 1; main_ok <= 1;/' sim/$SD
grep -c chkv sim/$FX; grep -c stall sim/$SD; }
# POINT=line: the reset ends at this line, as MAME's does at line 0 (to compare long games)
[ -n "$POINT" ] && { O=objp$POINT; BD=objp$POINT.bd.sv; sed "s/^wire       point = count == 9'd248 \&\& h == 9'd200/wire       point = count == (rst ? 9'd$POINT : 9'd248) \&\& h == (rst ? 9'd0 : 9'd200)/" core/rtl/board.sv > sim/$BD; grep -c 'rst ? 9' sim/$BD; }
[ -n "$ONAME" ] && O=$ONAME   # another folder, SDV=another memory controller
cat > sim/.b_$O.sh <<X
cd /w/sim; cp ../core/rtl/fx68k/*.mem .
mk() { rm -f $O/*.o $O/*.gch $O/*.a $O/tb
verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --x-initial 0 --x-assign fast --noassert -DSIMLOG $DEF --top-module simtop -GSOUND=$S -I../core/rtl -Mdir $O -o tb -CFLAGS "-O3 -march=${MARCH:-native} -g1 -no-pie \$1" -LDFLAGS "-lm -no-pie \$1" -MAKEFLAGS OPT_FAST=-O3 \
 $FX ../core/rtl/fx68k/fx68kAlu.sv ../core/rtl/fx68k/uaddrPla.sv \$(ls ../core/rtl/jt51/*.v | grep -v fir) ../core/rtl/{mem,controls,oki6295,eeprom93c66,v25,video,vdp_mem}.sv $BD $SD simtop.sv tb.cpp > $O.log 2>&1 || { grep -A4 -E "%Error|error:" $O.log | head -60; exit 1; }; }
if [ -z "$1" ]; then mk ""; exit; fi
P=/w/sim/$O.prof; rm -rf \$P; mkdir -p \$P; mk "-fprofile-generate -fprofile-update=single -fprofile-dir=\$P" && $O/tb /w/roms/rom.bin /tmp/x $1 && mk "-fprofile-use -fprofile-dir=\$P -fprofile-partial-training -Wno-missing-profile"
X
docker run --rm --name dt7_b_${O}_$$_$RANDOM --cpus 4 -u $(id -u):$(id -g) -e CCACHE_DISABLE=1 -e HOME=/tmp -v ~/dt7:/w jtsim-flip2 bash /w/sim/.b_$O.sh
