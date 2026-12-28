#!/bin/sh
# docker.sh <command>: runs it in the simulation container, in the superspeedrace folder
exec docker run --rm --cpus 4 --network none -u $(id -u):$(id -g) -e HOME=/tmp -e CCACHE_DISABLE=1 -v $HOME/superspeedrace:/w -w /w/core jtsim-flip2 "$@"
