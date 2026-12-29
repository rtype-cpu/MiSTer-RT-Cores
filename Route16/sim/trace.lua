-- MAME autoboot script: what both processors read and write in RAM from frame T on, TL frames (3), for tb trace=T. Needs cap.lua's OUT and SCRIPT
local T, m = tonumber(os.getenv("T")), manager.machine
local L = io.open(os.getenv("OUT") .. "/trace.log", "w"); ram_taps = {}; local on, f = false, 0
local function tap(n) local c = m.devices[":cpu" .. n].spaces["program"]; local id = n == 1 and "A" or "B"
	local function a(k) return function(o, d) if on then L:write(string.format("%s %s%04X %02X %.7f\n", id, k, o, d, m.time:as_double())) end end end
	ram_taps[#ram_taps + 1] = c:install_write_tap(0x2800, 0xbfff, "w", a("w")); ram_taps[#ram_taps + 1] = c:install_read_tap(0x4000, 0x7fff, "r", a("r")) end
tap(1); tap(2)
dofile("/w/core/sim/cap.lua")
emu.register_frame_done(function() f = f + 1; on = f >= T and f < T + tonumber(os.getenv("TL") or "3") end)
