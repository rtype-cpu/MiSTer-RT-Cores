#!/bin/bash
# MAME=/w/mame_src/route16 for the MAME of mame_order.py
# mame.sh <set> <out folder> [VAR=value ...]   settings: see cap.lua. Runs MAME in Docker on the build VM (~/route16)
S=$1; O=$2; shift 2; for a in "$@"; do export "$a"; done
LUA=cap.lua; [ -n "$T" ] && LUA=trace.lua
W=$HOME/route16; mkdir -p $W/$O
docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $W:/w -w /w/$O -e OUT=/w/$O -e T -e TL -e BPATCH -e BADDR -e EVERY -e LAST -e PIXEVERY ${SCRIPT:+-e SCRIPT=/w/$SCRIPT} --entrypoint ${MAME:-/usr/games/mame} $([ -n "$MAME" ] && echo ${MIMG:-mgolf-mamebuild} || echo mame-trixie:latest) \
 $S -rompath /w/zips -video none -sound none -nothrottle -wavwrite /w/$O/mame.wav -samplerate 48000 -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/core/sim/$LUA -cfg_directory /tmp/cfg -nvram_directory /tmp/nv > $W/$O/mame.out 2>&1
tail -4 $W/$O/mame.out
