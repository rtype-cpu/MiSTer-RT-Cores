# coins from the pad with the sound chips in
. sim/j/new.sh; sed -i 's/^\. sim\/j\/lib.sh;//; s/for r in rom romp/for r in romp/' sim/j/coins.sh; set -- b; . sim/j/coins.sh
