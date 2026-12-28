#!/bin/bash
# bg.sh <log> <command...>: runs a command in the background on the build VM
cd ~/rotaryfighter; l=$1; shift; nohup "$@" > $l 2>&1 </dev/null &
