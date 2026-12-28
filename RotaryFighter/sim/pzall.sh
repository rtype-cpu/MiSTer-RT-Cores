#!/bin/bash
# pzall.sh: every game without pauses, with 100 random pauses, and with 1000 random menu changes and 100 pauses
cd ~/rotaryfighter; mkdir -p res/pz; docker run --rm --cpus 1 -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/mkpz.sh jtsim-flip2 || exit 1
L=(); for g in ${GAMES:-2 0 1}; do L+=("$g a 0 0" "$g b 100 0" "$g c 100 1000"); done; printf "%s\n" "${L[@]}" | xargs -P${P:-3} -L1 sh -c 'docker run --rm --cpus 1 -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/objp/pz jtsim-flip2 rom/img$0.bin $0 res/pz/$0$1.txt '${S:-40}' $2 $3 > res/pz/$0$1.log 2>&1'
for g in ${GAMES:-2 0 1}; do for x in b c; do echo "== game $g, $x"; cat res/pz/$g$x.log; echo "  pictures $(wc -l < res/pz/${g}a.txt), equal writes and sound: $(paste -d' ' res/pz/${g}a.txt res/pz/$g$x.txt | awk '{n++; if($2==$5)w++; if($3==$6)s++}END{print w" / "s" of "n}')"; done; done; echo finished
