#!/bin/sh
# on the build VM: starts the core and saves its state after frame 170
cd ~/predators; docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w/core/sim predators-sim ${OBJ:-obj}/tb /w/rom/${ROM:-pred}.rom /w/out/${BOOT:-boot} 171 shots=0 saveat=170
