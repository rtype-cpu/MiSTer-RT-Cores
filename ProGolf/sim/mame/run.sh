#!/bin/bash
# run.sh NAME SET FRAMES DSW1 DSW2 SCRIPT [picture every]: the same game in MAME and in the simulation, compared
# X=freeze=1: pictures of one moment, as MAME takes them
# Work folder: $W with roms/ (progolf.zip and the .bin images of make_mra.py) and out/
H=$(cd "$(dirname "$0")" && pwd); cd "$W" || exit 1
n=$1 s=$2 last=$3 d1=$4 d2=$5 sc=$6 ev=${7:-50}; o=out/$n; mkdir -p out; rm -f ${o}_*.raw ${o}_c_*.ppm
c6=0; p=; [ $s = progolfa ] && c6=1 p=cf65=ed,bd4f=ed,c14b=f0,c0a7=ed,bd52=f0,c0ac=f0   # see README, "The two versions"
[ -n "$NOPATCH" ] && p=
[ -f $sc ] || { sc=$o.none; : > $sc; }
OUT=$o LAST=$last EVERY=$ev DSW1=$d1 DSW2=$d2 SCRIPT=$sc PATCH=$p SDL_VIDEODRIVER=dummy /usr/games/mame $s -rompath roms -video none -sound none -wavwrite $o.wav \
	-nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script $H/full.lua -nvram_directory out/nv$n -cfg_directory out/cfg$n > $o.log 2>&1
python3 $H/cmp.py prep $o
$H/../${OBJ:-obj}/tb roms/$s.bin $last ${o}_c late=2 fr0=1 $X phase=436 cpu6=$c6 first=100 every=$ev dsw1=$d1 dsw2=$d2 script=$sc trace=${o}_c.trace vbl=$o.vbl nmi=$o.nmi > ${o}_c.log
{ echo "== $*"; python3 $H/cmp.py cmp $o ${o}_c ${o}_c.trace; } > $o.res; cat $o.res
[ -n "$KEEP" ] || rm -f $o.trace ${o}_c.trace $o.vbl; rm -rf out/nv$n out/cfg$n
