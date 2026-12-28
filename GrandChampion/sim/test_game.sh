#!/bin/bash
# Does a race end? Three short games on the board's own timing, each must bring the same events in the same order as in MAME.
# Up to cc4f336 a race with a standing car never ended: TIME went from 00 back to 99, because the core didn't count all collisions.
# Memory cells shorten the games: 4214 = TIME, 4180 = the place on the course (CF is the finish), 4120-4129 = the places of ten rivals.
# usage: test_game.sh <rom image> [mame=1]     needs build.sh first; 5 to 15 minutes, three processors
R=$1; shift; H=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d); bad=0
game() { n=$1; f=$2; want=$3; printf "$4" > "$T/$n.s"; mkdir "$T/$n"
  "$H/${OBJ:-obj}/tb" "$R" "$f" "$T/$n" mame=0 dswa=0 dswb=0x55 first=9999999 events=1 "${more[@]}" script="$T/$n.s" > "$T/$n.txt" 2>&1
  got=$(sed -n 's/^event *[0-9.]* //p' "$T/$n.txt" | cut -d, -f1 | paste -sd,)
  if [ "$got" = "$want" ]; then r=good; else r="WRONG, MAME: $want"; fi; printf '%s: %s\n   %s\n' "$n" "$r" "$got"; grep ^event "$T/$n.txt"; [ "$r" = good ]; }
more=("$@"); rivals=$(for a in 0 1 2 3 4 5 6 7 8 9; do printf '849 poke412%s 255\\n' $a; done)
game "no driving"      780 "credits 01,credits 00,race,TIME 00,game over" '12 in6 187\n15 in6 59\n576 poke4214 1\n' & a=$!
game "finish, rank 11" 1400 "credits 01,credits 00,race,game over" "12 in6 187\n15 in6 59\n485 accel 255\n849 poke4180 203\n$rivals" & b=$!
game "finish, rank 1"  2300 "credits 01,credits 00,race,extra race,race" '12 in6 187\n15 in6 59\n485 accel 255\n849 poke4180 203\n' & c=$!
for p in $a $b $c; do wait $p || bad=1; done; rm -rf "$T"; exit $bad