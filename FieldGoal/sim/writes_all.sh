cd ~/fgoal; one() { set -- $1; ./runcore.sh $1 $2 $3 $5 $6 every=1000000 log=out/$1/w.log >/dev/null; echo "$1 $(python3 core/sim/writes.py out/$1/m.log out/$1/w.log)"; }; export -f one
D="docker run --rm --label job=fgoal --network none --cpus 1 -v $PWD:/w -w /w --entrypoint core/sim/obj_fast/tb jtsim-flip2 roms/fgoal.bin"
$D 40 out/slow/half.pcm script=play/p1.txt auto=1 half=40 > out/slow/half.txt &
grep . list | xargs -P 3 -d '\n' -I{} bash -c 'one "{}"' | sort; wait; cat out/slow/half.txt
