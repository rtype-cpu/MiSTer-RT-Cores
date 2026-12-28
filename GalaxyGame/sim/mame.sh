#!/bin/bash
# mame.sh <script> <out> <passes>
cd "$(dirname "$0")"
docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -e SCR=$1 -e OUT=$2 -e PASSES=$3 ${4:+-e DUMP=1} -v $PWD:/w -w /w --entrypoint /usr/games/mame mame-trixie:latest galgame -rompath /w/zips -video none -sound none -autoboot_delay 0 -autoboot_script mame.lua -seconds_to_run 100000 -nothrottle -nvram_directory /tmp/nv -cfg_directory /tmp/c > $2.log 2>&1
