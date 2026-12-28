#!/bin/bash
# quartus.sh <seed> [processors]: clean copy of the source, Quartus 17.0.2, result in ~/predators/build_s<seed>   (runs on the build VM)
S=${1:-1}; N=${2:-2}; cd ~/predators; B=build_s$S; rm -rf old_$B; [ -e $B ] && mv $B old_$B
mkdir $B; rsync -a --exclude 'obj*' --exclude .git core/ $B/; cd $B
sed -i "s/NUM_PARALLEL_PROCESSORS ALL/NUM_PARALLEL_PROCESSORS $N/; s/NAME SEED .*/NAME SEED $S/" Arcade-Predators.qsf
date > build.start
docker run --rm --name predators_q$S --cpus $N -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w theypsilon/quartus-lite-c5:17.0.2 /opt/intelFPGA_lite/quartus/bin/quartus_sh --flow compile Arcade-Predators > build.log 2>&1
date > build.end; cat build.start build.end; grep -E "^(Error|Critical Warning)" build.log | head -30; ls -la output_files/*.rbf; grep -A3 -E "Type.*(Setup|Hold|Recovery|Removal|Pulse)" output_files/*.sta.summary | grep -B1 -E "Slack : -" ; cat output_files/*.fit.summary
