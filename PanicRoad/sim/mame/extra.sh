#!/bin/bash
# extra.sh : pause, memory chip and block RAM checks. Reference and test must give the same files.
cd ~/panicr; export QUICK=1; mkdir -p out/x; U="$(id -u):$(id -g)"; D="docker run --rm --label panicr --network none -u $U -e HOME=/tmp -v $PWD:/w -w /w/core/sim --cpus 1"
if [ "$1" = build ]; then for k in ${2:-fast fast_p board board_p}; do sim/run.sh build $k & [ $k = fast_p ] && wait; done; wait; exit; fi
t() { n=$1; k=$2; f=$3; s=$4; shift 4; $D --entrypoint /w/core/sim/obj_$k/tb jtsim-flip2 /w/roms/panicr.bin $f /w/out/x/$n script=/w/play/$s "$@" > out/x/$n.txt 2>&1; }; export -f t; export D
same() { for e in log ram raw idx s16; do cmp out/x/$1.$e out/x/$2.$e > /dev/null 2>&1 && echo -n " $e same" || echo -n " $e DIFFERENT ($(cmp out/x/$1.$e out/x/$2.$e 2>&1 | head -1 | cut -c1-90))"; done; echo; }
printf '%s\n' "ref fast 1000 one.txt" "pa1 fast 1000 one.txt rpause=100 seed=1" "pa2 fast 1000 duo.txt rpause=100 seed=2" "ref2 fast 1000 duo.txt" "poi fast_p 1000 one.txt" "coc fast 1000 duoc.txt dsw2=0x3e" "cocp fast_p 1000 duoc.txt dsw2=0x3e rpause=60 seed=3" "bref board 420 one.txt" "blat board 420 one.txt rlat=1 seed=5" "bpoi board_p 420 one.txt" "bdem board 420 none.txt" "brst board 900 none.txt rrst=60 seed=7 rlat=1 load=1" | grep -E "${1:-.}" | xargs -P ${P:-4} -L 1 bash -c 't "$@"' _
{ cat out/x/*.txt; echo; for p in "ref pa1" "ref2 pa2" "ref poi" "coc cocp" "bref blat" "bref bpoi"; do echo -n "$p:"; same $p; done; } > out/x/result
