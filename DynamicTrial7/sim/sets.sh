#!/bin/bash
# on the VM: MAME recordings for the settings (bytes 0 and 1 of the EEPROM) and the coins
cd ~/dt7; mk(){ mkdir -p out/nv_$1/dt7; B=out/nv_s_one/dt7/eeprom; (printf "$2"; tail -c +3 $B) > out/nv_$1/dt7/eeprom; cp out/nv_$1/dt7/eeprom out/$1.nv; }
mk mseta '\x5e\xe5'; mk msetb '\x00\x0b'; mk msetc '\x01\x10'
rm -rf out/nv_msx1 out/nv_mcoin
R(){ sim/mame.sh $1 $2 ROMS=romsp SCRIPT=/m/play/$3.txt DUMP=10 PICS=1 SHOTS=$4 | grep DONE; }
(R mseta 2600 one 540,1000,1500,1900,2200,2600; R msetc 1500 setc 700,900,1100,1300,1500) & (R msetb 2600 setb 540,1000,1500,1900,2200,2600; R mcoin 1300 coin 600,640,680,720,780,840,960,1120,1190; R msx1 1720 sx1 1700) & wait
