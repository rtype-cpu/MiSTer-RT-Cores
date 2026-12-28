#!/bin/bash
# mamerun.sh: picked MAME comparisons and all score limits
cd ~/rotaryfighter; sim/dbuild.sh || exit 1; P=3 sim/suite.sh 'play1\|two-cocktail\|service\|coins\|demo'; cat res/all.txt; P=3 sim/score.sh
