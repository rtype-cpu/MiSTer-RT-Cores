#!/bin/bash
# Runs the games in the board simulation and compares them with MAME's captures.
# usage: compare_run.sh <folder with ROM images> <captures> <output> <attract|play|long|flip|two|coins|dips01...dips15> <frames> [sets...]
H=$(cd "$(dirname "$0")" && pwd); R=$(realpath "$1"); C=$(realpath "$2"); mkdir -p "$3"; O=$(realpath "$3"); K=$4; N=$5; shift 5
S=${*:-$(ls "$C")}
for s in $S; do (
  d=$O/$s/$K; mkdir -p "$d"; read -r mod dips < "$R/$s.txt"; a=()
  l=; f=$K; [[ $f = dips* ]] && f=dips; case $s in freekick*|countrun*) l=_late;; pbillrd*) [ $K = two ] && l=_billiard;; esac
  [ -e "$H/scripts/$f$l.txt" ] && a+=("script=$H/scripts/$f$l.txt")
  dips=$(python3 "$H/scripts/settings.py" $s $K)
  "${TB:-$H/obj/tb}" run "$R/$s.rom" $mod $N "$d/s" $dips irq120=1 near=60:30:4 "${a[@]}" > "$d/run.log" 2>&1
  python3 "$H/compare_run.py" "$C/$s/$K" "$d" > "$d/result.txt" 2>&1
  echo "$s $K: $(tail -1 "$d/result.txt")"
) & while [ $(jobs -r | wc -l) -ge $(nproc) ]; do wait -n; done; done; wait
