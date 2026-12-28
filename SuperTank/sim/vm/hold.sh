#!/bin/bash
# keep to 3 processors: pause my own build until the DIP runs end
c=""; until [ -n "$c" ]; do c=$(docker ps -q --filter volume=$HOME/supertank/b2); sleep 1; done
docker pause $c; while pgrep -f "run.py 2 dc1" >/dev/null; do sleep 2; done; docker unpause $c
