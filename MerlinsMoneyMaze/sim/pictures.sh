#!/bin/bash
# pictures.sh : on the build VM, single MAME pictures, upright, 224 x 256
mkdir -p out/mp; D="docker run --rm --network none -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w --cpus 1"
one() { n=$1; f=$2; s=$3; $D -e FRAMES=$f -e OUT=/w/out/mp/$n $s -e IN0=0xff -e IN1=0xff -e IN2=0x0f -e IN3=0xff -e IN4=0xf0 -w /tmp --entrypoint /usr/games/mame mame-trixie merlinmm -rompath /w/roms -cfg_directory /tmp/c -nvram_directory /tmp/n -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/core/sim/mame_frames.lua > /dev/null 2>&1; }
one all 1750 "-e SCRIPT=/w/play/all.txt" & one demo 2000 "" ; wait; one service 1000 "-e SCRIPT=/w/play/service.txt" & one test 700 "-e SCRIPT=/w/play/test.txt"; wait
$D -i -w /w --entrypoint python3 jtsim-flip2 - <<P
import numpy as np; from PIL import Image
for n, run, f in (("1_maze_drawn_after_start","all",200),("2_title_credit","all",560),("3_rules","all",650),("4_maze_ready","all",760),("5_play","all",1000),("6_won","all",1340),("7_demo_play","demo",1900),("8_meters","service",800),("9_test_mode","test",480)):
    r=np.memmap(f"out/mp/{run}.raw","<u4","r").reshape(-1,224,256); ix=np.loadtxt(f"out/mp/{run}.idx",int); p=r[ix[f]]
    Image.fromarray(np.rot90(np.stack([p>>16&255,p>>8&255,p&255],-1).astype(np.uint8),-1)).save(f"out/mp/{n}.png")
P
rm -f out/mp/*.raw out/mp/*.ram
