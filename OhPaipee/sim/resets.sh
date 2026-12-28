#!/bin/bash
# resets.sh <seed> <pairs> <rlat> [spoil] : in a container with Verilator and GHDL, from the folder above core
python3 core/sim/make_rom.py roms/ohpaipee.zip roms/real.bin >/dev/null
core/sim/obj/tb roms/real.bin 1 /dev/null mame=0 resets=$2 seed=$1 rlat=$3 ${4:+spoil=1}
