#!/bin/sh
# build VM: turn the VHDL CPU into Verilog and build the testbench
set -e
# DEF=-DSIM_FAST OBJ=objf for the fast version
cd /w/sim; mkdir -p gh; cd gh
if [ ! -s T80s.raw ]; then
 for f in T80_Pack T80_MCode T80_ALU T80_Reg T80 T80s; do ghdl -a --std=08 -fsynopsys -frelaxed ../../rtl/T80/$f.vhd; done
 ghdl --synth --std=08 -fsynopsys -frelaxed --out=verilog -gIOWait=1 T80s > T80s.raw; sed -E "s,\bdo\b,do_o,g; s,^module t80s\b,module t80s_g,I" T80s.raw > T80s.v
fi
cd ..
verilator --cc --exe --build -j 3 -O3 --x-assign 0 --x-initial 0 -CFLAGS "-O3 -march=native $CDEF" -LDFLAGS "$LDEF" -Wno-fatal -Wno-lint $DEF --top-module tb_top --Mdir ${OBJ:=obj} \
 pub.vlt tb_top.sv ../rtl/futureflash.sv ../rtl/crtc.sv ../rtl/pit8253.sv ../rtl/dpram.sv ../rtl/trackball.sv ../rtl/flipscreen.sv t80s_wrap.sv gh/T80s.v tb.cpp > $OBJ.log 2>&1 || { tail -40 $OBJ.log; exit 1; }
echo built
