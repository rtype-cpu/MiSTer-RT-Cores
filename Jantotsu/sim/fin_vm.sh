cd ~/jantotsu; D="docker run --rm --network none --cpus 1 --cpu-shares 128 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w"
rm -rf d; cp -r n d; sed -i 's/jantotsu_board board/jantotsu_board #(.DOT(8)) board/; s/MS(18432)/MS(49152)/' d/core/sim/top.sv
T="$D --entrypoint n/core/sim/obj_final/tb jtsim-flip2 roms/jantotsu.bin"; T8="$D --entrypoint d/core/sim/obj_final/tb jtsim-flip2 roms/jantotsu.bin"
( $T sync 1000 7 > out/fin/sync.res; $T play 2000 0 1 n/play/coin1.sticks out/fin/a1 > out/fin/a1.res; $T play 2000 100 1 n/play/coin1.sticks out/fin/b1 > out/fin/b1.res; $T coins out/fin/coins.res ) &
( $D -e X="-CFLAGS -DDOT=8" --entrypoint sh jtsim-flip2 d/core/sim/final.sh; $D --entrypoint sh jtsim-flip2 n/core/sim/controls.sh > out/fin/controls.res 2>&1; $D --entrypoint sh jtsim-flip2 n/core/sim/timing.sh > out/fin/timing.res 2>&1; $D --entrypoint sh jtsim-flip2 n/core/sim/build.sh /w/roms/jantotsu.bin > out/fin/build.log 2>&1
$D --entrypoint n/core/sim/obj_tb/tb jtsim-flip2 roms/jantotsu.bin 4800 out/fin/m mame=out/music script=play/play1.txt dsw=1047 > /dev/null
$T play 2000 0 2 n/play/coin2.sticks out/fin/a2 > out/fin/a2.res; $T play 2000 100 2 n/play/coin2.sticks out/fin/b2 > out/fin/b2.res
$T8 sync 150 3 > out/fin/sync8.res; $T8 play 700 0 3 n/play/coin2.sticks out/fin/a8 > out/fin/a8.res; $T8 play 700 40 3 n/play/coin2.sticks out/fin/b8 > out/fin/b8.res ) &
wait; echo ALLDONE
