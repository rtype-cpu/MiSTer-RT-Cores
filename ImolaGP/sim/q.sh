#!/bin/sh
# on the build VM: q.sh <jobs at a time>: runs the lines of standard input as commands, that many at a time, each into runs/q.log
cd ~/imolagp; exec xargs -P $1 -d '\n' -I{} sh -c '{} >> runs/q.log 2>&1' 
