#!/bin/bash
# H/V Position and Pause changed at random moments, both games.
# usage: random_moments.sh <folder with images> <output folder>
H=$(cd "$(dirname "$0")" && pwd); I=$(realpath "$1"); mkdir -p "$2"; cd "$2" || exit 1
for s in jollyjgr fspiderb; do g=0; [ $s = fspiderb ] && g=1
  cat "$H/scripts/base_$s.txt" "$H/scripts/long_$s.txt" > $s.txt
  echo $g $s 800 position first=30 every=60 shake=1000 au=0
  echo $g $s 1800 without first=30 every=30 near=60
  echo $g $s 1800 pauses first=30 every=30 near=60 pauses=100
done | xargs -P "$(nproc)" -L1 bash -c 'g=$1 s=$2 n=$3 k=$4; shift 4
  "$0"/obj/tb '"$I"'/$s.bin $g $n ${s}_$k "$@" script=$s.txt log=${s}_$k.log > ${s}_$k.out' "$H"
for s in jollyjgr fspiderb; do
  echo "== $s, position"; cat ${s}_position.out; echo "== $s, pauses"; cat ${s}_pauses.out
  python3 "$H/compare_pauses.py" ${s}_without ${s}_pauses
done
