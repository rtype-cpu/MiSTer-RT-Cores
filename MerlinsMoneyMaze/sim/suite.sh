#!/bin/bash
# suite.sh <parallel> [pattern] : on the build VM, runs the lines of suite.txt with MAME's timing and no picture
grep -E "${2:-.}" suite.txt | grep -v '^#' | xargs -P $1 -d '\n' -I{} bash -c 'IFS="|" read n f s i <<< "{}"; ./vmrun.sh run $n $f -s $s -i "$i" -t mame -m > /dev/null 2>&1'; echo suite done
