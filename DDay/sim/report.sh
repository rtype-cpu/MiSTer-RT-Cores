#!/bin/bash
# report.sh <set_run>...: all the numbers of whole-game runs
cd "$(dirname "$0")/.."                  # folders beside the repository: rcaps run fix fix2
for r in "$@"; do s=${r%%_*}; k=${r#*_}; f=fix; [[ $k = *gap ]] && f=fix2
echo "== $s $k: $(tail -n1 ../run/$r.log | cut -d. -f1) seconds"
python3 sim/compare_run.py ../rcaps/$s/$k ../run/$r ../$f/img/$s.bin
python3 sim/compare_pix.py ../rcaps/$s/$k ../run/$r ../$f/img/$s.bin
python3 sim/compare_sound.py ../rcaps/$s/$k/mame.wav ../run/$r.s16; done
