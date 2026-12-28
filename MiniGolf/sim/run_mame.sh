#!/bin/bash
# run_mame.sh <name> <frames> <script|-> [switches hex, 40 if not given]
# Result in $WORK/runs/<name>. MAMEBIN: another MAME program (inside $WORK) instead of the 0.276 of the image
n=$1; WORK=${WORK:-$HOME/mgolf}; d=$WORK/runs/$n; rm -rf "$d"; mkdir -p "$d"
cp "$(dirname "$0")/mame_log.lua" "$d/"; e=(-e FRAMES=$2 -e OUTDIR=/w/runs/$n)
[ "$3" != - ] && { cp "$3" "$d/script.txt"; e+=(-e SCRIPT=/w/runs/$n/script.txt); }
s=$((16#${4:-40})); printf '%02x\n' $s > "$d/dsw"
cat > "$d/mgolf.cfg" <<X
<mameconfig version="10"><system name="mgolf"><input>
<port tag=":40" type="DIPSWITCH" mask="48" defvalue="0" value="$((s & 48))" />
<port tag=":40" type="DIPSWITCH" mask="192" defvalue="64" value="$((s & 192))" />
</input></system></mameconfig>
X
docker run --rm --name mgolf_mame_$n --cpus 1 --network none -u $(id -u):$(id -g) -e HOME=/tmp -e SDL_VIDEODRIVER=dummy -e SDL_AUDIODRIVER=dummy "${e[@]}" -v "$WORK":/w -w /w/runs/$n ${IMAGE:-mame-trixie} \
 ${MAMEBIN:-/usr/games/mame} mgolf -rompath /w/roms -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script mame_log.lua -cfg_directory /w/runs/$n -nvram_directory /tmp/n > "$d/mame.txt" 2>&1
grep -c '^F' "$d/log.txt"
