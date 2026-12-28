#!/bin/bash
# run_mame.sh <name> <pictures> [script file] [switches hex]: MAME 0.276 in Docker, results in $WORK/mame/<name>
# LUA=mame_play.lua FROM=.. PLAYERS=.. SEED=.. AIM=..: automatic player, writes recorded.txt and score.txt
# $WORK/roms holds attckufo.zip
WORK=${WORK:-$HOME/attckufo/work}; H=$(cd "$(dirname "$0")" && pwd); n=$1; d=$WORK/mame/$n; mkdir -p "$d"; L=${LUA:-mame_log.lua}; cp "$H/$L" "$d/"
e=(-e FRAMES=$2 -e OUTDIR=/o); [ -n "$3" ] && [ "$3" != - ] && { cp "$3" "$d/script.txt"; e+=(-e SCRIPT=/o/script.txt); }; [ -n "$4" ] && e+=(-e DSW=$4); for v in FROM PLAYERS SEED AIM FROM2 AIM2 SEED2; do [ -n "${!v}" ] && e+=(-e $v=${!v}); done
docker run --rm --name attckufo_mame_$n --cpus 1 --network none -u $(id -u):$(id -g) -e HOME=/tmp "${e[@]}" -v "$WORK/roms":/roms:ro -v "$d":/o -w /o mame-trixie sh -c \
 '/usr/games/mame -version > mame_version.txt; exec /usr/games/mame attckufo -rompath /roms -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /o/'$L' -cfg_directory /tmp/c -nvram_directory /tmp/n' > "$d/mame.txt" 2>&1
[ $L = mame_log.lua ] && grep -c '^F' "$d/log.txt"
