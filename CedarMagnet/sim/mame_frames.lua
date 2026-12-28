-- MAME autoboot script: saves the picture of every frame and port writes.
--   FRAMES=n OUT=prefix [SCRIPT=file] [SUBS=1] [RAM=frame]
-- script lines: "frame key value", keys p1 p2 (pressed bits) coin1 coin2 test
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {p1 = ":P1_IN", p2 = ":P2_IN", coin1 = ":COIN1", coin2 = ":COIN2", test = ":TEST"}
local function set(name, value)
	if name == "test" then value = value * 128 end
	for _, f in pairs(ports[tags[name]].fields) do f:set_value((value & f.mask) ~= 0 and 1 or 0) end
end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local dev = manager.machine.devices
local function tap(tag, kind)
	return dev[tag].spaces["io"]:install_write_tap(0, 255, kind, function(o, d, m)
		log:write(string.format("%d %s %02x %02x\n", manager.machine.time:as_ticks(40000000), kind, o & 0xff, d)) end)
end
TAPS = {tap(":maincpu", "main"), tap(":cedtop:soundcpu", "snd")}
if os.getenv("SUBS") then
	table.insert(TAPS, tap(":cedsprite:spritecpu", "spr")); table.insert(TAPS, tap(":cedplane0:planecpu", "p0")); table.insert(TAPS, tap(":cedplane1:planecpu", "p1"))
end
-- WIN=1: what the main processor writes into the memory of the other boards
if os.getenv("WIN") then
	local p20 = 0
	table.insert(TAPS, dev[":maincpu"].spaces["io"]:install_write_tap(0x20, 0x20, "p20", function(o, d, m) p20 = d end))
	table.insert(TAPS, dev[":maincpu"].spaces["program"]:install_write_tap(0xc000, 0xffff, "win", function(o, d, m)
		if p20 & 0x60 == 0x40 then log:write(string.format("%d win %04x %02x\n", manager.machine.time:as_ticks(40000000), o, d)) end end))
end
local raw, idx = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
local ramf = tonumber(os.getenv("RAM") or "-1")
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = not os.getenv("NOPIC") and screen:pixels() or last or ""
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %d\n", manager.machine.time:as_ticks(40000000), fr))
	if fr == ramf then
		local f = io.open(out .. ".ram", "wb"); local s = manager.machine.memory.shares
		for _, n in ipairs({":ram0", ":cedsprite:ram", ":cedplane0:ram", ":cedplane1:ram", ":cedtop:ram"}) do
			local m = s[n]; local t = {}; for i = 0, m.size - 1 do t[#t+1] = string.char(m:read_u8(i)) end; f:write(table.concat(t)) end
		local g = manager.machine.memory.regions[":flop:disk"]; local t = {}; for i = 0, 0xeffff do t[#t+1] = string.char(g:read_u8(i)) end; f:write(table.concat(t)); f:close()
	end
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do set(s[1], s[2]) end
	if fr >= frames then raw:close(); idx:close(); log:close(); manager.machine:exit() end
end)
