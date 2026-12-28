#!/bin/bash
# job_snd.sh <script> <pictures>: in ~/upyoural on a build VM: MAME run, then our sound board with the commands of that run
cd ~/upyoural; O=out/snd; mkdir -p $O/t1 $O/t0; D="docker run --rm --network none -u $(id -u):$(id -g) -e HOME=/tmp -e CCACHE_DISABLE=1 -v $PWD:/w --cpus 1"
$D -w /w/redline/sim --entrypoint sh jtsim-flip2 -c 'cp ../core/rtl/ucode8086.hex .; verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert --no-timing -DSND_FAST --top-module snd186 -Mdir obj_snd -o tb -CFLAGS "-O2 -march=native" snd.vlt ../core/rtl/snd186.sv ../core/rtl/i8254.sv ../core/rtl/cpu8086.sv ../core/rtl/alu8086.sv ../core/rtl/ram.sv tb_snd.cpp > obj.log 2>&1; ls -la obj_snd/tb || tail -20 obj.log'
$D -w /w/redline -e SND=1 -e FRAMES=$2 -e SCRIPT=/w/redline/play/$1.txt -e PIX=60 -e RAM=0 --entrypoint sh mame-trixie sim/mame.sh redlin2p /w/roms /w/$O/m
grep -c '^d' $O/m/log.txt; grep -c '^p' $O/m/log.txt
for r in 1 0; do $D -w /w/redline/sim --entrypoint obj_snd/tb jtsim-flip2 ../snd.bin /w/$O/m/log.txt /w/$O/t$r $r; $D -w /w --entrypoint python3 jtsim-flip2 redline/sim/cmp_snd.py $O/m/log.txt $O/t$r/snd.txt > $O/cmp$r.txt; gzip -f $O/t$r/snd.txt; done
gzip -f $O/m/log.txt; cat $O/cmp1.txt; ls -la $O $O/*
