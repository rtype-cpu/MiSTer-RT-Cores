. sim/j/lib.sh; OBJ=objchk core reset$1 1 resets=10,$1 rlat=$((1000+$1*77)) seed=$1
echo "good: $(grep -c "^start.*picture 45eb803a11c6fca0, memory errors 0" out/reset$1.txt) of $(grep -c ^start out/reset$1.txt) starts"
