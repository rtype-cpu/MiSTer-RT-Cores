#!/bin/sh
# Builds the bench in a container for any machine of this type, guided by a profile of a short run.
# usage: build_job.sh <ROM image>; the first bench stays as sim/obj/tb0
I=$(realpath "$1"); cd "$(dirname "$0")/.." || exit 1
d() { docker run --rm --network none --cpus 2 -u "$(id -u):$(id -g)" -e HOME=/tmp -e ARCH= -e PGO="$P" -v "$PWD:/w" -v "$I:/rom.bin:ro" -w /w --entrypoint sh jtsim-flip2 -c "$1" 2>&1; }
F="ev=sim/obj/e log=sim/obj/l auto=1 progress=10"
P=-fprofile-generate; d sim/build.sh > sim/build.log
d "sim/obj/tb /rom.bin 12 sim/obj/p0 $F" ; cp sim/obj/e sim/obj/e0; cp sim/obj/l sim/obj/l0; rm -f sim/obj/*.o sim/obj/*.a sim/obj/tb
P="-fprofile-use -fprofile-partial-training -Wno-missing-profile"; d sim/build.sh >> sim/build.log
time d "sim/obj/tb /rom.bin 40 sim/obj/p1 $F"
grep -iE '%?error|undefined' sim/build.log | head -20; ls -l sim/obj/tb sim/obj/*.gcda | head
