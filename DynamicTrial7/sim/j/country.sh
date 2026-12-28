. sim/j/lib.sh; for c in $*; do core c$c 320 script=/w/play/none.txt nv=/w/play/nv/c$c.bin n0=-1 dump=10 pics=1; P=$(poke c$c); NV=play/nv/c$c.bin mame mc$c 324 ROMS=romsp POKE=$P DUMP=1 PICS=1
echo "country $c"; $D /w/tools/memj.py c$c mc$c; $D /w/tools/prows.py c$c mc$c | cut -c1-300; tail -1 out/c$c.hash; done
