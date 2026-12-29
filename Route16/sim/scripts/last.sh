#!/bin/bash
# in the simulation image on the VM
cd /w; mkdir -p so
[ -f core/sim/obj4/tb ] || core/sim/build.sh 4 /w/roms/route16.bin > logs/b4 2>&1; [ -f core/sim/obj8/tb ] || core/sim/build.sh 8 /w/roms/route16.bin > logs/b8 2>&1
ls -la core/sim/obj?/tb || exit 1
{
for s in route16:T_route16 speakres:T_speakres spacecho:T_spacecho; do g=${s%:*}; for v in "a " "p pauses=100" "e pre=1"; do set -- $v; echo "MCU=1 BOARD=1 core/sim/run.sh $g so/Q_${g}_$1 1500 every=10 pixevery=60 script=scripts/${s#*:}.txt $2"; done; done
for s in route16 route16a route16b route16c route16d route16bl routex routexa speakres speakresb stratvox stratvoxa stratvoxb spacecho spacecho2 speakhlp; do echo "MCU=1 BOARD=1 core/sim/run.sh $s so/K_$s 1150 every=60 coins=1"; done
echo "D=8 MCU=1 BOARD=1 core/sim/run.sh route16 so/Q_route16_8 900 every=10 pixevery=60 pre=1 script=scripts/T_route16.txt"
echo "D=8 core/sim/run.sh speakres so/Q_speakres_f 900 frozen=1 late=4 pre=1 every=60 pixevery=60 script=scripts/T_speakres.txt"
echo "core/sim/run.sh route16 so/Q_route16_f 1500 frozen=1 late=4 pre=1 every=60 pixevery=60 script=scripts/T_route16.txt"
} > last.txt
xargs -P 4 -I{} bash -c 'O=$(echo "{}" | grep -o "so/[^ ]*"); {} > logs/${O#so/} 2>&1; echo "$O $?"' < last.txt
