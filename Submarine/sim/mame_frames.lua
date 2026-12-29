-- MAME autoboot script: saves the picture of every frame and the writes of the program.
--   FRAMES=n OUT=prefix [SCRIPT=file] [DSW0=n DSW1=n] mame sub -autoboot_delay 0 -autoboot_script sim/mame_frames.lua
-- OUT.raw: each picture that differs from the one before (256 x 224, 32 bit, before rotation)
-- OUT.idx: one line per frame with the number of its picture
-- OUT.log: "time in 18.432 MHz ticks, kind, address, value" of the watched writes
-- OUT.ram: per frame c000-c7ff, d000-d03f, d800-d85f
-- script lines: "frame port value", port is sys, in0, dsw0 or dsw1, value as the program reads it;
--   port "score" writes a decimal score for player 1 into the work RAM
--   and lets the program add 10 points, because it looks for an extra submarine only then
--   port "lives" writes the number of submarines
-- OUT.log also has "ships n score" when the number of submarines (b029) changes, and with READS=1
--   OUT.reads: every program address that reads the DIP switches or their copies (b002, b003), with a count
local frames, out = tonumber(os.getenv("FRAMES")), os.getenv("OUT")
local ports = manager.machine.ioport.ports
local tags = {sys = ":SYSTEM", in0 = ":IN0", dsw0 = ":DSW0", dsw1 = ":DSW1"}
local dips = {}   -- a port with several "Unknown" switches gives only the last of them by name, so the whole byte is replaced at the read
local function set(name, value)
	if name:sub(1, 3) == "dsw" then dips[name] = value; return end
	for _, f in pairs(ports[tags[name]].fields) do
		f:set_value((value & f.mask) ~= (f.defvalue & f.mask) and 1 or 0)
	end
end
for _, n in ipairs{"dsw0", "dsw1"} do
	local v = os.getenv(n:upper()); if v then set(n, tonumber(v)) end
end
local script = {}
if os.getenv("SCRIPT") then
	for line in io.lines(os.getenv("SCRIPT")) do
		local fr, n, v = line:match("^(%d+)%s+(%w+)%s+(%w+)")
		if fr then fr = tonumber(fr); script[fr] = script[fr] or {}; table.insert(script[fr], {n, tonumber(v)}) end
	end
end
local log = io.open(out .. ".log", "w")
local main = manager.machine.devices[":maincpu"].spaces
local snd = manager.machine.devices[":soundcpu"].spaces
local function tap(space, lo, hi, kind)
	return space:install_write_tap(lo, hi, kind, function(o, d, m)
		log:write(string.format("%d %s %04x %02x\n", manager.machine.time:as_ticks(18432000), kind, o & 0xffff, d)) end)
end
TAPS = {tap(main.program, 0xe000, 0xefff, "reg"), tap(main.io, 0x00, 0x00, "cmd"),
	tap(snd.io, 0x00, 0x00, "rsp"), tap(snd.io, 0x40, 0x41, "ay1"), tap(snd.io, 0x80, 0x81, "ay2"), tap(snd.program, 0x6000, 0x6000, "nmi")}
for i, n in ipairs{"dsw0", "dsw1"} do
	local a = 0xf000 + (i - 1) * 32
	TAPS[6 + i] = main.program:install_read_tap(a, a, n, function(o, d, m) return dips[n] or d end)
end
local reads = {}
if os.getenv("READS") then
	local function rd(lo, hi, name)
		return main.program:install_read_tap(lo, hi, name, function(o, d, m)
			local k = string.format("%04x read at %04x", o, manager.machine.devices[":maincpu"].state["PC"].value); reads[k] = (reads[k] or 0) + 1 end)
	end
	TAPS[9] = rd(0xf000, 0xf000, "d0"); TAPS[10] = rd(0xf020, 0xf020, "d1"); TAPS[11] = rd(0xb002, 0xb003, "dc")
end
local ships = -1
local raw, idx, ram = io.open(out .. ".raw", "wb"), io.open(out .. ".idx", "w"), io.open(out .. ".ram", "wb")
local fr, pics, last = 0, 0, nil
local screen = manager.machine.screens:at(1)
emu.register_frame_done(function()
	if fr >= frames then return end
	local p = screen:pixels()
	if p ~= last then raw:write(p); last = p; pics = pics + 1 end
	idx:write(pics - 1, "\n")
	log:write(string.format("%d frame %04x 00\n", manager.machine.time:as_ticks(18432000), fr))
	local m = main.program
	ram:write(m:read_range(0xc000, 0xc7ff, 8), m:read_range(0xd000, 0xd03f, 8), m:read_range(0xd800, 0xd85f, 8))
	if m:read_u8(0xb029) ~= ships then
		ships = m:read_u8(0xb029); local s = ""; for i = 0, 5 do s = s .. (m:read_u8(0xb720 + i) & 15) end
		log:write(string.format("%d ships %d %s\n", manager.machine.time:as_ticks(18432000), ships, s))
	end
	fr = fr + 1
	for _, s in ipairs(script[fr] or {}) do
		if s[1] == "score" then local v = s[2]; for i = 5, 0, -1 do m:write_u8(0xb720 + i, v % 10); v = v // 10 end; local q = 0xb393; while m:read_u8(q) ~= 0 do q = q + 3 end; m:write_u8(q, 1); m:write_u8(q + 1, 1); m:write_u8(q + 2, 0); m:write_u8(0xb376, m:read_u8(0xb376) + 1)
		elseif s[1] == "lives" then m:write_u8(0xb029, s[2])
		else set(s[1], s[2]) end
	end
	if fr >= frames then raw:close(); idx:close(); ram:close(); log:close(); if next(reads) then local f = io.open(out .. ".reads", "w"); for k, n in pairs(reads) do f:write(k, " ", n, "\n") end; f:close() end; manager.machine:exit() end
end)
