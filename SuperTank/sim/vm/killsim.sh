#!/bin/sh
# stops only the simulations of this project
pkill -f "python3 [r]un.py"
for c in $(docker ps -q); do docker inspect --format "{{.Config.Image}} {{range .Mounts}}{{.Source}}{{end}}" $c | grep -qx "jtsim-flip2 $HOME/supertank" && docker kill $c >/dev/null; done; true
