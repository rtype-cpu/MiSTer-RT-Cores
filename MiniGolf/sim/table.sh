#!/bin/bash
# table.sh <jobs file> : one line for every job
cd ~/mgolf; while read n fr s d; do f=res/$n.txt; [ -s $f ] || continue; echo "$n $d | $(sed -n 1p $f | sed 's/pictures \([0-9]*\).*seconds \([0-9.]*\).*ticks \(.*\)/\1 pictures \2 s, \3 ticks/') | $(grep '^writes to' $f | sed 's/writes to 0000-007F //; s/cycle difference changes/cycle diffs/') | $(grep '^RAM' $f | sed 's/RAM at each picture: //; s/picture made from it:/picture/')"; done < $1
