#!/bin/bash
# on the VM in ~/dt7: sim/cmp.sh <core name> <mame name> [every]    MODE=pm SCR=1
docker run --rm --network none -u $(id -u):$(id -g) -e MODE=${MODE:-pm} -e SCR=${SCR:-1} -v ~/dt7:/w -w /w/out jtsim-flip2 python3 /w/tools/cmp.py $1 $2 $3
