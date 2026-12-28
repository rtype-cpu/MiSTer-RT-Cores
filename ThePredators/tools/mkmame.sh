#!/bin/sh
cd ~/predators; cp tools/Dockerfile.sim ctx/Dockerfile
docker build --cpuset-cpus 0-3 -t predators-sim ctx > image.log 2>&1 || { echo FAILED image; exit; }
docker run --rm --name pred_mame --cpus 4 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD/mame:/m -w /m predators-sim make -j4 SOURCES=src/mame/williams/predators.cpp SUBTARGET=pred REGENIE=1 USE_QTDEBUG=0 NOWERROR=1 > mame_build.log 2>&1
echo "exit $?"; tail -3 mame_build.log; ls -la mame/pred
