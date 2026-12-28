# random pauses, with coins pressed in one of them
. sim/j/new.sh; core plain 900 script=/w/play/none.txt n0=-1 dump=10 & core rp 900 script=/w/play/none.txt n0=-1 dump=10 pseed=77; wait
python3 tools/samegame.py out/plain.hash out/rp.hash; cmp out/plain.mem out/rp.mem
core ptap 760 script=/w/play/none.txt n0=-1 dump=10 longpause=700,1 ptap=256
python3 -c "
d=open('out/ptap.mem','rb').read(); print('credits', [d[i*163840+0x37d] for i in range(66,76)])"
