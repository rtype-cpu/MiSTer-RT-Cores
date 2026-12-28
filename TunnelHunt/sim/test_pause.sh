#!/bin/sh
# test_pause.sh rom.bin [picture ...]: in Pause the picture has to stand still. Splits a play run at each picture named (sim/scripts/play.txt, the
# noisy explosion is at 771 to 841) and lets 62 paused pictures pass, turned both ways. At 560 and 825 also
# for the original cabinet, and with Pause in the middle of a picture.
cd "$(dirname "$0")" || exit 1
rom=$1; shift; [ $# = 0 ] && set -- 560 640 700 772 780 795 810 825 840 860
mkdir -p pause; rm -f pause/*; cp scripts/play.txt pause/s.txt
for f; do case $f in 560|825) ways="0 1 2 4 5 6";; *) ways="1 2";; esac; for d in $ways; do echo "$f fork $d"; last=$f; done; done >> pause/s.txt
${TB:-objf/tb} "$rom" $((last + 2)) pause/run nowait=1 turn_v=1 random=1 every=100000 script=pause/s.txt && python3 test_pause.py pause/run.*.*.vid
