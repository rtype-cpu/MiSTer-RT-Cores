# where and when the program reads the coin rates (MAME only): settings changed in the service menu, menu left, coins
. sim/j/lib.sh; (cat play/save.txt; for f in 1700 1740 1780 1820; do echo "$f sys 1"; echo "$((f+6)) sys 0"; echo "$((f+20)) sys 4"; echo "$((f+26)) sys 0"; done) > out/rt.txt
for A in "100376" "100380 100382 100386" "10037c"; do echo "== $A"; rm -f out/nv_rt/dt7/*; TAIL=2000000 LUA=tap.lua sim/mame.sh rt 1900 ROMS=romsp SCRIPT=/m/out/rt.txt POKE=0xe801 TF=0 TT=1900 ADR="$A" RD=1 | awk '{k=$2$3$4$5$6$7$8; if(k!=p)print; p=k}' | grep -vE "pc (8024|55c) v" | head -150; done
