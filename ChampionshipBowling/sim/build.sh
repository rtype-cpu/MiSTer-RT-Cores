#!/bin/sh
# build.sh rom.bin : in the simulation container, needs Verilator 5 and GHDL 4
# obj/tb: with the real memory controller and a chip model; objf/tb: fast, built twice to measure what matters for speed
rom=$(realpath "$1"); cd "$(dirname "$0")" || exit 1; R=../rtl; mkdir -p gh
if [ ! -s gh/T80s.v ]; then ( cd gh
 for f in T80_Pack T80_MCode T80_ALU T80_Reg T80 T80s; do ghdl -a --std=08 -fsynopsys -frelaxed ../$R/T80/$f.vhd || exit 1; done
 ghdl --synth --std=08 -fsynopsys -frelaxed --out=verilog -gIOWait=1 T80s > T80s.raw && sed -E "s,\bdo\b,do_o,g; s,u0_.reg ,u0_regx ,g; s,^module t80s\b,module t80s_g,I" T80s.raw > T80s.v ) || exit 1; fi
# D="+define+CLASH" DO=objn CLASH=1: noise when both ports meet at one address
mk() { O=$1; T=$2; S=$3; F=$4; rm -f $O/*.o $O/*.a
verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O1 OPT_GLOBAL=-O3" --x-assign fast --x-initial fast --no-assert --no-timing -CFLAGS "-O3 -march=native $F" -LDFLAGS "$F" $D -Wno-fatal -Wno-lint -Wno-style --top-module tb_top --Mdir $O -o tb \
 $T $S $R/champbwl_mem.sv $R/champbwl.sv $R/x1_001.sv $R/x1_010.sv $R/ram.sv t80s_wrap.sv gh/T80s.v tb.cpp > $O.log 2>&1 || { grep -E 'rror' $O.log | head -30; exit 1; }; }
[ -n "$CLASH" ] && { D="+define+CLASH"; mk objn tb_fast.sv sdram_fast.sv "-DCLASH"; D="+define+CLASH +define+NOBYPASS"; mk objnb tb_fast.sv sdram_fast.sv "-DCLASH"; echo built; exit; }
[ "$CTL" = x ] && { mk objx tb_ctlx.sv "sdram_model.sv $R/sdram.sv $R/controls.sv" "-DCTL -DCHIP"; [ -n "$OLD" ] && { D="+define+OLDLOCK"; mk objo tb_ctlx.sv "sdram_model.sv $R/sdram.sv $R/controls.sv" "-DCTL -DCHIP"; }; echo built; exit; }     # objx/tb: controls and the chip model
[ -n "$CTL" ] && { mk objc tb_ctl.sv "sdram_fast.sv $R/controls.sv" "-DCTL"; echo built; exit; }
[ "$OBJ" = r ] && { mk objr tb_top.sv "rst.vlt sdram_model.sv $R/sdram.sv" "-DRST -DCHIP"; D="+define+RLAT"; mk objrl tb_fast.sv "rst.vlt sdram_fast.sv" "-DRST"; echo built; exit; }     # resets: real controller; random memory delays
[ -n "$FAST" ] || mk obj tb_top.sv "sdram_model.sv $R/sdram.sv" "-DCHIP" &
rm -f objf/*.gcda
mk objf tb_fast.sv sdram_fast.sv "-fprofile-generate -fprofile-update=single"
objf/tb "$rom" 45 objf/prof nolog=1 > /dev/null || exit 1
mk objf tb_fast.sv sdram_fast.sv "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
wait; echo built
