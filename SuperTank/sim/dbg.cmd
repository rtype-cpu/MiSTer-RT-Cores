gtime #11300
trace /work/sim/out/m.trc,maincpu,noloop,{tracelog "%04X %04X %04X %04X %d ",pc,wd@pc,wp,st,totalcycles}
gtime #900
trace off
quit
