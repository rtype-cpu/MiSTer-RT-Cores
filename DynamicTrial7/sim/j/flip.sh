# Flip Screen: the same game, every picture turned by exactly half a turn
. sim/j/lib.sh; export ROM=rom.bin; core demo 2400 script=/w/play/none.txt n0=-1 dump=10 pics=1 & core fdemo 2400 script=/w/play/flip.txt n0=-1 dump=10 pics=1; wait
docker run --rm -i --network none -u $(id -u):$(id -g) -v $HOME/dt7:/w -w /w/out jtsim-flip2 python3 - <<P
import numpy as np
a=np.memmap('demo.pic','<u2','r').reshape(-1,240,320); b=np.memmap('fdemo.pic','<u2','r').reshape(-1,240,320); e=[i+1 for i in range(len(a)) if (a[i]==b[i][::-1,::-1]).all()]
print('Flip Screen: %d of %d pictures exact half turns; others'%(len(e),len(a)),[i+1 for i in range(len(a)) if i+1 not in set(e)][:80])
P
python3 tools/samegame.py out/demo.hash out/fdemo.hash
$D /w/tools/memj.py demo fdemo
