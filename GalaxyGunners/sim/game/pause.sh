#!/bin/bash
# pause.sh: 30 s of a two player game without and with random pauses (new and old source), then the longer 57.4 Hz run
cd /w/sim/game; export HASH=1 SNAP=1000
(HASH=1 ./obj/tb pbase 1790 five > ../../out/pbase.txt; env -u HASH LONG=1 SNAP=60 ./obj/tb long57 6900 five > ../../out/long57.txt) &
(PAUSE=7 ./obj/tb pnew 1790 five > ../../out/pnew.txt; ./objold/tb pbaseold 1790 five > ../../out/pbaseold.txt; PAUSE=7 ./objold/tb pold 1790 five > ../../out/pold.txt) &
wait
