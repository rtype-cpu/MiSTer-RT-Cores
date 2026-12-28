#!/bin/bash
# cap.sh name game frames : MAME capture into out/name (on the VM, in ~/tenspot); environment as in cap.lua
n=$1; mkdir -p out/$n; [ -n "$SCRIPT" ] && export SCRIPT=/w/$SCRIPT
docker run --rm --network none --cpus 1 --name tenspot_c_$n -u $(id -u):$(id -g) -e HOME=/tmp -e TS_GAME=$2 -e TS_MODES -e FRAMES=$3 -e OUT=/w/out/$n/${P:-m} -e SCRIPT -e IN0 -e IN1 -e IN2 -e PICS -e RAM -e SNAP -v $PWD:/w -w /tmp mame-trixie nice /w/${BIN:-ts} tenspot -rompath /w/roms -video none ${SND:--sound none} -nothrottle -skip_gameinfo -snapshot_directory /w/out/$n -autoboot_delay 0 -autoboot_script /w/tools/cap.lua > out/$n/${P:-m}.txt 2>&1
