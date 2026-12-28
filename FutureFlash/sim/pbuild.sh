#!/bin/sh
# build VM, inside ff-sim: pbuild.sh : pause and position test. OBJ, DEF, CDEF, RTL as in build.sh
cd /w/sim; R=${RTL:-../rtl}
verilator --cc --exe --build -j 3 -O3 --x-assign 0 --x-initial 0 -CFLAGS "-O3 -march=native $CDEF" -Wno-fatal -Wno-lint $DEF --top-module pause_top --Mdir ${OBJ:=objp} \
 pub.vlt pause_top.sv $R/futureflash.sv $R/crtc.sv $R/pit8253.sv $R/dpram.sv $R/trackball.sv $R/flipscreen.sv $R/controls.sv t80s_wrap.sv gh/T80s.v pause.cpp > $OBJ.log 2>&1 || { grep -E "rror" $OBJ.log | head; exit 1; }
echo built
