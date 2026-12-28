#!/bin/bash
# night.sh: after the short try: pauses and menu changes, then 5 minutes of each game and a set of MAME comparisons
cd ~/rotaryfighter
rm -rf sim/obj2; S=40 P=3 sim/pzall.sh
sim/dbuild.sh; sim/long.sh & (P=1 sim/suite.sh 'play1\|two-cocktail\|service\|coins\|demo'; echo suite done; cat res/all.txt; P=1 sim/score.sh > score.txt; tail -40 score.txt) & wait; cat real/long-*/log.txt; echo night finished
