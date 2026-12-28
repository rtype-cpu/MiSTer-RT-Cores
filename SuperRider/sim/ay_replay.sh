#!/bin/bash
# ay_replay.sh <writes.log> <out prefix> <seconds>: the sound of a run from the chips alone, once as before
# the repair of noise period 0 (<out>_old.s16) and once as it is now (<out>_new.s16). Runs inside the container of the bench.
cd "$(dirname "$0")/.." || exit 1
for m in old new; do
  d=$(mktemp -d); verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint -GOLD=$([ $m = old ] && echo 1 || echo 0) --top-module ay_replay -Mdir "$d" -CFLAGS -O2 \
    sim/ay_replay.sv rtl/sound_mix.sv rtl/jt49/*.v "$PWD/sim/ay_replay.cpp" > "$d/log" 2>&1 || { tail -20 "$d/log"; exit 1; }
  "$d/Vay_replay" "$1" "$2_$m.s16" "$3" || exit 1
done
