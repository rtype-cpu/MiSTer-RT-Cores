. sim/j/lib.sh; core save1 1120 script=/w/play/save.txt n0=-1 dump=10 nvout=/w/out/save1.nv
mame msave1 1120 ROMS=romsp SCRIPT=/m/play/save.txt; cp out/nv_msave1/dt7/eeprom out/msave1.nv; cmp out/save1.nv out/msave1.nv && echo "saved file the same as MAME's"; od -An -tx1 -N8 out/save1.nv
core save2 1500 script=/w/play/setv.txt nv=/w/out/save1.nv n0=-1 dump=10 pics=1 nvout=/w/out/save2.nv; P=$(poke save2)
NV=out/msave1.nv mame msave2 1504 ROMS=romsp SCRIPT=/m/play/setv.txt POKE=$P DUMP=1 PICS=1; $D /w/tools/memj.py save2 msave2; $D /w/tools/prows.py save2 msave2
cmp out/save2.nv out/nv_msave2/dt7/eeprom && echo "file after the second run the same"; cmp out/save1.nv out/save2.nv
core save0 1500 script=/w/play/setv.txt n0=-1 dump=10 pics=1; python3 tools/samegame.py out/save2.hash out/save0.hash
