#!/bin/bash
# run_mame.sh <name> <set> <pictures> <script file or -> [DSW1 hex] [DSW2 hex]: MAME 0.276 in Docker, results in $WORK/mame/<name>
# $WORK/roms holds cocoloco.zip. WAV=1 also saves the sound
WORK=${WORK:-$HOME/cocoloco/work}; H=$(cd "$(dirname "$0")" && pwd); n=$1; d=$WORK/mame/$n; mkdir -p "$d"; cp "$H/mame_log.lua" "$d/"
e=(-e FRAMES=$3 -e OUTDIR=/o -e TRACE=${TRACE:-0} -e DSW1=${5:-f0} -e DSW2=${6:-10}); [ "$4" != - ] && { cp "$4" "$d/script.txt"; e+=(-e SCRIPT=/o/script.txt); }
python3 - $2 ${5:-f0} ${6:-10} > "$d/$2.cfg" <<'P'
import sys   # the program reads the switches in its first 40 cycles, so they come from a settings file
a, b = int(sys.argv[2], 16), int(sys.argv[3], 16); print(f'<mameconfig version="10"><system name="{sys.argv[1]}"><input>')
for t, v, m in [('DSW1', a, [(1, 0), (2, 0), (12, 0)]), ('DSW2', b, ([(1, 1), (2, 2)] if sys.argv[1] == 'cocolocoa' else [(3, 0)]) + [(12, 0), (16, 16), (32, 0), (192, 0)])]:
    for k, d in m: print(f'<port tag=":{t}" type="{"UNKNOWN" if d in (1, 2) else "DIPSWITCH"}" mask="{k}" defvalue="{d}" value="{v & k}" />')
print('</input></system></mameconfig>')
P
s=(-sound none); [ -n "$WAV" ] && s=(-wavwrite /o/mame.wav -samplerate 48000)
docker run --rm --name cocoloco_mame_$n --cpus 1 --network none -u $(id -u):$(id -g) -e HOME=/tmp -e SDL_AUDIODRIVER=dummy "${e[@]}" -v "$WORK/roms":/roms:ro -v "$d":/o -w /o mame-trixie \
 /usr/games/mame $2 -rompath /roms -video none "${s[@]}" -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /o/mame_log.lua -cfg_directory /o -nvram_directory /tmp/n > "$d/mame.txt" 2>&1
grep -c '^F' "$d/log.txt"
