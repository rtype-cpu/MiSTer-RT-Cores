#!/bin/bash
# on the build VM: pause.sh <seconds of game> <seed>: the same game with and without random pauses; what the 68000 writes, and when, must be the same
cd ~/predators; R="docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w/core/sim predators-sim obj11/tb /w/rom/pred.rom"
mkdir -p out/pause out/nopause; [ -f out/boot11/state.bin ] || $R /w/out/boot11 171 shots=0 saveat=170
[ -f out/nopause/done$1 ] || { $R /w/out/nopause 99999 log=1 shots=0 secs=$1 load=/w/out/boot11/state.bin script=/w/tools/scripts/long.txt; touch out/nopause/done$1; }
$R /w/out/pause 99999 log=1 shots=0 secs=$1 pauses=$2 load=/w/out/boot11/state.bin script=/w/tools/scripts/long.txt
python3 - <<P
A,B=([l.split() for l in open(f"out/{d}/log.txt")] for d in ("pause","nopause"))
n=min(len(A),len(B)); d=next((i for i in range(n) if A[i][1:]!=B[i][1:]),None); e=next((i for i in range(n) if A[i]!=B[i]),None)
print(len(A),len(B),"events, last",A[-1][0],"first different event",d,"first different time",e)
for i in (d,e):
    if i: print(A[i-1:i+2],B[i-1:i+2])
if e is not None: print("largest time difference",max(abs(float(A[i][0])-float(B[i][0])) for i in range(d or n)))
P
