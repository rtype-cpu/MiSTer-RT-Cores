#!/bin/bash
# quick check of the sources with Verilator (the processor is an empty box)
cd "$(dirname "$0")/.."; R=rtl
docker run --rm --network none --cpus 2 -v $PWD:/w -w /w verilator/verilator:latest --lint-only -Wall -Wno-fatal -Wno-DECLFILENAME -Wno-PINCONNECTEMPTY -Wno-UNUSED -Wno-PINMISSING -Wno-PROCASSINIT -Wno-GENUNNAMED --top-module ${1:-cedarmagnet} $R/cedarmagnet.sv $R/cpu.sv $R/plane.sv $R/sprite.sv $R/sound.sv $R/fdc.sv $R/z80pio.sv $R/z80ctc.sv $R/msm5205.sv $R/video_timing.sv $R/dpram.sv $R/sdram.sv $R/controls.sv $R/jt49/*.v sim/lint_t80.v ${@:2} 2>&1 | grep -v 'jt49\|^ *|\|docs at\|lint_off'
