#!/bin/bash
# q.sh <seed>: in a job: Quartus from a clean copy of core/, results in out/
cd ~/rotaryfighter; mkdir -p build out; cp -r core/. build/; cd build; sed -i "s/NUM_PARALLEL_PROCESSORS ALL/NUM_PARALLEL_PROCESSORS 3/; s/NAME SEED .*/NAME SEED $1/" *.qsf
docker run --rm --init --network none --cpus 3 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w theypsilon/quartus-lite-c5:17.0.2 quartus_sh --flow compile Arcade-RotaryFighter > ../out/build.log 2>&1; echo "exit $?"
cp output_files/*.rbf output_files/*.sta.summary output_files/*.fit.summary ../out/; grep -E "^ *(Error|Critical Warning)" ../out/build.log | head
grep -hE "^Type|^Slack" output_files/*.sta.summary | paste - - | awk -F: '{print $3, $0}' | sort -n | head -4; grep -E "Logic util|RAM Blocks|DSP" output_files/*.fit.summary; sha256sum output_files/*.rbf
