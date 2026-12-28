#!/bin/bash
# some.sh <first> <count> <test...>: comparison of stored captures, 4 at a time
cd ~/rotaryfighter; f=$1; shift
printf '%s\n' "$@" | xargs -P4 -I{} sh -c 'case {} in r*) g=2;; s0*) g=0;; *) g=1;; esac; TO=900 sim/tb.sh $g cap/{}.bin '$f' pk=${PK:-0} > res/{}.txt 2>&1; tail -1 res/{}.txt'
