#!/bin/bash
# One line of night_list.py. usage: night.sh <tb that draws as MAME> <tb as built> <rompath> <outdir> <line number> <list>
set -- "$(realpath $1)" "$(realpath $2)" "$(realpath $3)" "$(realpath $4)" $5 "$(realpath $6)"
cd "$(dirname "$0")"; read s m k n i I <<< "$(sed -n "$5p" "$6")"; [ "$I" = - ] && I=
d=$4/$s/$k; [ -e "$d/done" ] && exit; mkdir -p "$d"; export DIPS=; [[ $s = gekisou ]] || DIPS="IN1:fc00:${i}00"
if [ $k = own ]; then
  rm -f "$d/pics.rgb"; mkfifo "$d/pics.rgb"; python3 -I own_check.py "$d/pics.rgb" "$d" & "$2" roms/$s.bin "$d" $n mod=$m in1=$i all=1 in="$I" > "$d/log" 2>&1; wait
else
  export LAST=$((n + 40)); ./run_all.sh "$3" "$4" $k "$I" $s
  ./run_games.sh "$1" "$4" $k $n "$I" $s:$m:$i
  SPLIT=1 ./run_all.sh "$3" "$4" $k "$I" $s
fi
rm -f "$d"/{p,pics.rgb,snd.raw}; touch "$d/done"
