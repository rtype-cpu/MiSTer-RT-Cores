#!/bin/bash
# allcap.sh <list of name:frames:every>: MAME runs of all test scripts, 4 at a time, on the build VM (from ~/r2dtank)
cd ~/r2dtank; for x in "$@"; do echo $x; done | xargs -P 4 -I{} bash -c 'IFS=: read n l e x <<< {}; ./m.sh $n LAST=$l EVERY=$e RAM=1 BOARD=1 SCRIPT=scripts/$n.mame.txt >/dev/null 2>&1'
