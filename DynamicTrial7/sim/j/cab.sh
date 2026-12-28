# the cab's own start: two coins and Start from the pad, with a pause of 3 s
. sim/j/lib.sh; export MARCH=haswell
for r in "a" "b longpause=850,3"; do set -- $r; n=$1; shift; ROM=romp.bin core cab_$n 1000 script=/w/play/cab.txt n0=-1 dump=10 $* & done; wait
python3 - <<'P'
S=163840
for n in 'ab':
    d=open(f'out/cab_{n}.mem','rb').read(); p=None
    for i in range(len(d)//S):
        v=(d[i*S+0x37d],d[i*S+0x38d],d[i*S+0x38f])
        if v!=p: print(n,'picture',i*10+10,'coins %d credits %d shown %d'%v)
        p=v
P
