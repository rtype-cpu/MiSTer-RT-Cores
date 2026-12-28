# in a job, in ~/dt7
cd ~/dt7; mkdir -p out res; D="docker run --rm --network none -u $(id -u):$(id -g) -v $HOME/dt7:/w -w /w/out jtsim-flip2 python3"
export TMO=60000 ROM=${ROM:-romp.bin} OBJ=${OBJ:-objp255}
core(){ n=$1; shift; echo "== core $n $*"; sim/run.sh $n "$@" > /dev/null; grep -v mixed out/$n.txt; }
poke(){ python3 -c "d=open('out/$1.mem','rb').read(163840*6); print('0x%02x%02x'%(d[163840*5+0x484],d[163840*5+0x485]))"; }   # the core's random start value, picture 60
mame(){ n=$1; f=$2; shift 2; mkdir -p out/nv_$n/dt7; rm -f out/nv_$n/dt7/*; [ -n "$NV" ] && cp $NV out/nv_$n/dt7/eeprom; sim/mame.sh $n $f "$@" | grep -E "DONE|ERR"; }
