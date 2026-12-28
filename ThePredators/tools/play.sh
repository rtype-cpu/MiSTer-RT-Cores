#!/bin/bash
# on the build VM: play.sh <frames> <MAME run> [more options]   from the saved state, result in out/c_<name>
cd ~/predators; F=$1; S=$2; shift 2
docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w/core/sim predators-sim ${OBJ:-obj}/tb /w/rom/${ROM:-pred}.rom /w/out/c_$S $F log=1 wav=1 shots=${SH:-5} load=/w/out/${BOOT:-boot}/state.bin script=/w/out/$S/events.txt $*
