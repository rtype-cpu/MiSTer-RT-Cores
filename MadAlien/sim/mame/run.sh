#!/bin/bash
# run.sh NAME SET FRAMES DSW SCRIPT [picture every]: the same game in MAME and in the simulation, compared
# X="freeze=1 mix=1": more options for tb. LIVE=1: no replay of the log. ROT=1: turned by 180 degrees. MAME= PY= commands. Work folder: $W with roms/ (madalien.zip, .bin images of make_mra.py) and out/
H=$(cd "$(dirname "$0")" && pwd); cd "$W" || exit 1
n=$1 s=$2 last=$3 d=$4 sc=$5 ev=${6:-50}; o=out/$n; mkdir -p out; rm -f ${o}_*.raw ${o}_c_*.ppm
[ -f "$sc" ] || { sc=$o.none; : > $sc; }
# The switches must be right for the very first read, the script is too late for that
mkdir -p out/cfg$n; { echo "<mameconfig version=\"10\"><system name=\"$s\"><input>"
	for k in 3 12 48 64; do echo "<port tag=\":DSW\" type=\"DIPSWITCH\" mask=\"$k\" defvalue=\"0\" value=\"$((d & k))\"/>"; done
	echo "</input></system></mameconfig>"; } > out/cfg$n/$s.cfg
OUT=$o LAST=$last EVERY=$ev NEAR=${NEAR:-1} DSW=$d SCRIPT=$sc SDL_VIDEODRIVER=dummy ${MAME:-/usr/games/mame} $s -rompath roms -video none -sound none -wavwrite $o.wav \
	-nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script $H/full.lua -nvram_directory out/nv$n -cfg_directory out/cfg$n > $o.log 2>&1
${PY:-python3} $H/cmp.py prep $o
R="vbl=$o.vbl nmi=$o.nmi i1=$o.i1 i2=$o.i2 l1=$o.l1 l2=$o.l2"; [ -z "$LIVE" ] || R=
$H/../${OBJ:-obj}/tb roms/$s.bin $last ${o}_c late=2 fr0=1 phase=${PHASE:-0} first=$(( (59 + ev) / ev * ev )) every=$ev near=${NEAR:-1} dsw=$d script=$sc trace=${o}_c.trace $R $X > ${o}_c.log
{ echo "== $*"; cat ${o}_c.log; ${PY:-python3} $H/cmp.py cmp $o ${o}_c ${o}_c.trace; } > $o.res; cat $o.res
[ -n "$KEEP" ] || rm -f $o.trace ${o}_c.trace $o.vbl $o.l1 $o.l2 $o.i1 $o.i2; rm -rf out/nv$n out/cfg$n
