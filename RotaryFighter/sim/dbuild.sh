#!/bin/bash
cd ~/rotaryfighter; docker run --rm -e OBJ=${OBJ:-obj2} --cpus 1 -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/build.sh jtsim-flip2
