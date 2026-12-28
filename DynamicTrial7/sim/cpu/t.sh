#!/bin/bash
# on the VM in ~/dt7: sim/cpu/t.sh [shown each] [opcode]
timeout 100 docker run --rm --name dt7_v --cpus 1 -u $(id -u) -v ~/dt7:/w -w /w jtsim-flip2 sim/cpu/obj/tb v20/v20.bin $1 $2 > v20/res.txt; grep -E "^[0-9A-F.]+ +n |^ALL" v20/res.txt
