#!/bin/bash
cd ~/rotaryfighter; until [ $(grep -c pictures turn.txt) -ge 12 ]; do sleep 3; done
OBJ=obj3 sim/dbuild.sh; sim/dips.sh
