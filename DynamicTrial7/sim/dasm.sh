#!/bin/bash
# sim/dasm.sh cpu start length [cpu start length ...] : disassembly by MAME's debugger
cd ~/dt7; L='local m=manager.machine '; while [ $# -gt 2 ]; do L="$L m.debugger:command('dasm /m/out/d_$1_$2.asm,0x$2,0x$3,1,$1') "; shift 3; done
echo "$L print('CON') for i=1,#m.debugger.consolelog do print(m.debugger.consolelog[i]) end m:exit()" > out/dasm.lua
docker run --rm --network none -u $(id -u):$(id -g) -e HOME=/tmp -v ~/dt7:/m -w /tmp mame-trixie /m/mame/nwp dt7 -rompath /m/romsp -video none -sound none -skip_gameinfo -debug -debugger none -autoboot_delay 0 -autoboot_script /m/out/dasm.lua 2>&1 | tail -20
