#!/bin/bash
# effects.sh : on the build VM, MAME alone with each switch of suite.txt, then what the switch changed against "all" (the core's memory is the same, see the comparison)
mkdir -p out/eff; one() { IFS='|' read n f s i <<< "$1"; I=($i); D="docker run --rm --network none -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w --cpus 1"
$D -e FRAMES=$f -e OUT=/w/out/eff/$n -e SCRIPT=/w/play/$s -e IN0=${I[0]} -e IN1=${I[1]} -e IN2=${I[2]} -e IN3=${I[3]} -e IN4=${I[4]} -w /tmp --entrypoint /usr/games/mame mame-trixie merlinmm -rompath /w/roms -cfg_directory /tmp/c -nvram_directory /tmp/n -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/core/sim/mame_frames.lua > /dev/null 2>&1; rm -f out/eff/$n.raw; }
export -f one; grep -v in1_012 suite.txt | xargs -P 2 -d '\n' -I{} bash -c 'one "{}"'
R="docker run --rm --network none -v $PWD:/w -w /w --entrypoint python3 jtsim-flip2"; $R core/sim/effect.py all $(cut -d'|' -f1 suite.txt | grep -v "^all\|in1_\|test\|service") > out/eff/result.txt; $R core/sim/effect.py test test_in3 >> out/eff/result.txt; echo done
