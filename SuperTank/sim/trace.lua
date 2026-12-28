local m=manager.machine; local n=0
local a,b=tonumber(os.getenv("FROM")),tonumber(os.getenv("TO"))
m.debugger.execution_state="run"
sub=emu.add_machine_frame_notifier(function() n=n+1
 if n==a then m.debugger:command('trace /work/sim/out/m.trc,maincpu,noloop,{tracelog "%04X %04X %04X %04X %d ",pc,w@pc,wp,st,totalcycles}') end
 if n==b then m.debugger:command('trace off,maincpu') m:exit() end end)
