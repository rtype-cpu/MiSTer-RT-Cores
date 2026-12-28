#!/bin/bash
# run.sh <folder with ROM zip> <ROM image> <script> <frames> <output folder>
# One whole run from power-on, core against MAME.
H=$(cd "$(dirname "$0")" && pwd); R=$(realpath "$1"); I=$(realpath "$2"); S=$(realpath "$3"); mkdir -p "$5/core"; O=$(realpath "$5")
FIRST=${FIRST:-10} EVERY=${EVERY:-10} LAST=$4 RAM=1 SCRIPT=$S "$H/mame.sh" "$R" stuntair "$O/mame" > /dev/null 2>&1
"${TB:-$H/obj/tb}" "$I" "$4" "$O/core/r" ram=1 first=${FIRST:-10} every=${EVERY:-10} log="$O/core/r.log" script="$S" > "$O/core/out" 2>&1
{ echo "== $(basename "$O") $4 frames, $(cat "$O/core/out" | tr '\n' ' ')"; "$H/compare_run.py" "$I" "$O/mame" "$O/core/r"; } | tee "$O/result.txt"
