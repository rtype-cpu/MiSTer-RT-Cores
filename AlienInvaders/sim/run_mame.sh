#!/bin/bash
# run_mame.sh <name> <pictures> <script file or -> [VAR=value ...]: MAME 0.276 in Docker, results in $WORK/mame/<name>
# $WORK/roms holds alinvade.zip. Variables for mame_log.lua: DSW, BOT, COUNT. WAV=1 also saves the sound
WORK=${WORK:-$HOME/alinvade/work}; H=$(cd "$(dirname "$0")" && pwd); n=$1; d=$WORK/mame/$n; mkdir -p "$d"; cp "$H/mame_log.lua" "$d/"
e=(-e FRAMES=$2 -e OUTDIR=/o); [ "$3" != - ] && { cp "$3" "$d/script.txt"; e+=(-e SCRIPT=/o/script.txt); }; shift 3; for x in "$@"; do e+=(-e "$x"); done
s=(-sound none); [[ " $* " == *" WAV=1 "* ]] && s=(-wavwrite /o/mame.wav -samplerate 48000)
docker run --rm --name alinvade_mame_$n --cpus 1 --network none -u $(id -u):$(id -g) -e HOME=/tmp -e SDL_AUDIODRIVER=dummy "${e[@]}" -v "$WORK/roms":/roms:ro -v "$d":/o -w /tmp mame-trixie \
 /usr/games/mame alinvade -rompath /roms -video none "${s[@]}" -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /o/mame_log.lua -cfg_directory /tmp/c -nvram_directory /tmp/n > "$d/mame.txt" 2>&1
wc -l < "$d/inputs.txt"; tail -2 "$d/mame.txt"
