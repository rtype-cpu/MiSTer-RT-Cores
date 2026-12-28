#!/bin/bash
# age.sh <ages> <test:pictures...>: which value of age matches MAME
cd ~/rotaryfighter; A=$1; shift; for t in "$@"; do for a in $A; do echo "$a ${t%:*} ${t#*:}"; done; done | xargs -P4 -L1 sh -c 'TO=300 sim/tb.sh 2 cap/$1.bin $2 age=$0 | tail -1 | sed "s/^/$0 /" | cut -c1-80'
