#!/bin/bash
# Draws pictures from MAME's memory dumps, processors stopped, and compares them.
# usage: test_video.sh <image> <folder of a capture> <output folder>
H=$(cd "$(dirname "$0")" && pwd); mkdir -p "$3"
ls "$2"/f*_ram.bin | xargs -P 4 -I{} sh -c 'n=$(basename {} _ram.bin); mkdir -p "$3/$n"; "$0/obj/tb" "$1" 0 "$3/$n" ram={} mame=1' "$H" "$1" - "$3"
python3 "$H/compare_pix.py" "$2" "$3"
