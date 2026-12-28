-- MAME pictures every SNAP seconds, inputs from SCRIPT (run with NOLOOPS=1)
dofile("/w/dbg/loops.lua")
local nx=tonumber(os.getenv("T0") or 0) local st=tonumber(os.getenv("SNAP") or 1)
emu.register_frame_done(function() local t=manager.machine.time:as_double() if t>=nx then nx=nx+st manager.machine.video:snapshot() end end)
